// =============================================================================
// axi_slave_driver — memory-backed reactive AXI slave BFM (virtual axi_if.SLV)
// =============================================================================
// Models a simple slave for the interconnect testbench: sparse associative
// memory, no write/read reordering, and effectively one outstanding B and one
// outstanding R at a time on the driven channels.
//
// Write path:
//   - awready/wready are updated each posedge (optionally randomized low to
//     inject slave back-pressure when slv_backpressure_en is set).
//   - A write is committed only when AW and W both handshake in the same
//     cycle: mem[awaddr] <= wdata and awid is pushed to b_fifo for a later B.
//   - drive_b presents bvalid/bid/bresp when the FIFO is non-empty; after the
//     master completes B, the entry is popped. Matches masters that assert
//     AW+W together (e.g. axi_master_driver).
//
// Read path:
//   - On AR handshake, {araddr, arid} is queued in ar_fifo.
//   - When idle on R and the queue is non-empty, asserts rvalid with rid and
//     rdata: if mem.exists(addr) use stored data, else rdata = 128'h0.
//
// Parallelism: wr_addr_data, drive_b, and read_channels run forever in parallel
// (fork/join_none). Assignments to vif on the slave side use blocking '=' in
// clocked procedural assignments (posedge aclk), which is intentional for this BFM.
// =============================================================================

class axi_slave_driver extends uvm_component;
  `uvm_component_utils(axi_slave_driver)

  virtual axi_if.SLV vif;

  // Slave index from uvm_config_db ("slave_idx"); useful for multi-slave maps.
  // Not referenced in the behavioral logic below.
  int sid;

  // When 1: each cycle, awready/wready/arready are 1 with probability
  // slv_ready_hold_pct / 100 (same random draw applied to AW and W pair).
  bit slv_backpressure_en;
  int slv_ready_hold_pct;

  // Written locations only; read of missing key returns 128'h0 in read_channels.
  logic [127:0] mem [logic [31:0]];

  // Pending write-response IDs: one B transaction per same-cycle AW+W commit.
  logic [2:0] b_fifo [$];

  typedef struct packed { logic [31:0] a; logic [2:0] i; } ar_ent_t;

  // Read command queue: FIFO order, no reordering on R.
  ar_ent_t ar_fifo [$];

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual axi_if.SLV)::get(this, "", "vif", vif))
      `uvm_fatal(get_type_name(), "No vif for slave driver")
    if (!uvm_config_db#(int)::get(this, "", "slave_idx", sid))
      sid = 0;
    slv_backpressure_en = 1'b0;
    slv_ready_hold_pct  = 80;
    void'(uvm_config_db#(bit)::get(this, "", "slv_backpressure_en", slv_backpressure_en));
    void'(uvm_config_db#(int)::get(this, "", "slv_ready_hold_pct", slv_ready_hold_pct));
  endfunction

  task run_phase(uvm_phase phase);
    wait (vif.aresetn === 1'b1);
    // Slave always completes B/R handshakes when master asserts bvalid/rvalid
    // (this BFM does not stall the master's response channels from the slave
    // side; master-side stalls live in axi_master_driver).
    vif.bready = 1'b1;
    vif.rready = 1'b1;
    fork
      wr_addr_data();
      drive_b();
      read_channels();
    join_none
  endtask

  // Per-clock update of AW/W ready and commit of simultaneous handshakes.
  task wr_addr_data();
    forever @(posedge vif.aclk) begin
      if (!vif.aresetn) begin
        // During reset, hold readies high to avoid locking the bus (simple TB choice).
        vif.awready = 1'b1;
        vif.wready  = 1'b1;
        continue;
      end
      if (slv_backpressure_en) begin
        automatic int r = $urandom_range(0, 99);
        vif.awready = (r < slv_ready_hold_pct);
        vif.wready  = (r < slv_ready_hold_pct);
      end
      else begin
        vif.awready = 1'b1;
        vif.wready  = 1'b1;
      end
      // Single-cycle rule: both channels must handshake together to commit.
      if (vif.awvalid && vif.awready && vif.wvalid && vif.wready) begin
        mem[vif.awaddr] = vif.wdata;
        b_fifo.push_back(vif.awid);
      end
    end
  endtask

  // Write response FSM: if bvalid&&bready, end beat; else if FIFO not empty, start beat.
  task drive_b();
    forever @(posedge vif.aclk) begin
      if (!vif.aresetn) begin
        vif.bvalid = 1'b0;
        b_fifo.delete();
        continue;
      end
      if (vif.bvalid && vif.bready) begin
        vif.bvalid = 1'b0;
        void'(b_fifo.pop_front());
      end
      else if (!vif.bvalid && b_fifo.size() > 0) begin
        vif.bvalid = 1'b1;
        vif.bid    = b_fifo[0];
        vif.bresp  = 2'b00;  // OKAY — no error injection in this model
      end
    end
  endtask

  // AR sampling + R generation in one loop: enqueue on AR handshake; drive one R
  // from queue head when not already driving; pop on R handshake completion.
  task read_channels();
    forever @(posedge vif.aclk) begin
      if (!vif.aresetn) begin
        vif.arready = 1'b1;
        vif.rvalid  = 1'b0;
        ar_fifo.delete();
        continue;
      end
      if (slv_backpressure_en) begin
        automatic int r2 = $urandom_range(0, 99);
        vif.arready = (r2 < slv_ready_hold_pct);
      end
      else
        vif.arready = 1'b1;

      if (vif.arvalid && vif.arready)
        ar_fifo.push_back('{vif.araddr, vif.arid});

      if (vif.rvalid && vif.rready) begin
        vif.rvalid = 1'b0;
        void'(ar_fifo.pop_front());
      end
      else if (!vif.rvalid && ar_fifo.size() > 0) begin
        automatic ar_ent_t e = ar_fifo[0];
        vif.rvalid = 1'b1;
        vif.rid    = e.i;
        if (mem.exists(e.a))
          vif.rdata = mem[e.a];
        else
          vif.rdata = 128'h0;
      end
    end
  endtask
endclass
