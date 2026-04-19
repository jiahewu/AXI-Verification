// =============================================================================
// axi_master_driver — UVM driver for the AXI master port (virtual axi_if.MST)
// =============================================================================
// Pulls axi_transaction items from the sequencer and drives AW/W/AR on the
// master side, then collects B/R responses. Intended to pair with axi_slave_driver
// and the interconnect DUT.
//
// Write flow (per transaction):
//   1) Issue up to n_ops write beats (clamped 1..4). Each beat asserts AW and W
//      valid together in the same cycle so a same-cycle AW+W handshake is possible
//      (matches the TB slave's commit rule).
//   2) After all AW/W complete, accept exactly nw B responses (one per beat),
//      optionally delaying bready with random stall_cycles.
//
// Read flow:
//   1) Issue up to nr AR beats (same n_ops cap).
//   2) Accept nr R beats with optional rready stalls.
//
// Reset: if aresetn drops mid-transaction, valids are lowered; the task returns
// after reset re-asserts (caller then continues the forever drive_loop).
// =============================================================================

class axi_master_driver extends uvm_driver #(axi_transaction);
  `uvm_component_utils(axi_master_driver)

  // Master-side virtual interface (address/write/read request + response channels).
  virtual axi_if.MST vif;

  // Optional logical master id from config (reserved for hierarchy / debug).
  int mid;

  // Random delay range (in aclk cycles) before asserting bready for each B beat.
  // Default 0..0 => immediate acceptance unless overridden via uvm_config_db.
  int unsigned bready_stall_min;
  int unsigned bready_stall_max;

  // Same for rready vs each R beat.
  int unsigned rready_stall_min;
  int unsigned rready_stall_max;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual axi_if.MST)::get(this, "", "vif", vif))
      `uvm_fatal(get_type_name(), "No vif for master driver")
    if (!uvm_config_db#(int)::get(this, "", "master_id", mid))
      mid = 0;
    // Response-channel stall knobs; tests can set min/max to stress slave/DUT.
    bready_stall_min = 0;
    bready_stall_max = 0;
    rready_stall_min = 0;
    rready_stall_max = 0;
    void'(uvm_config_db#(int unsigned)::get(this, "", "bready_stall_min", bready_stall_min));
    void'(uvm_config_db#(int unsigned)::get(this, "", "bready_stall_max", bready_stall_max));
    void'(uvm_config_db#(int unsigned)::get(this, "", "rready_stall_min", rready_stall_min));
    void'(uvm_config_db#(int unsigned)::get(this, "", "rready_stall_max", rready_stall_max));
  endfunction

  task run_phase(uvm_phase phase);
    drive_loop();
  endtask

  // Main sequencer loop: one transaction at a time, with optional pre/post idle.
  task drive_loop();
    axi_transaction tr;
    forever begin
      // Do not start a transaction until out of reset (indefinite wait OK).
      while (vif.aresetn !== 1'b1)
        @(posedge vif.aclk);
      seq_item_port.get_next_item(tr);
      repeat (tr.pre_delay) @(posedge vif.aclk);
      if (tr.is_write)
        do_write(tr);
      else
        do_read(tr);
      repeat (tr.post_delay) @(posedge vif.aclk);
      seq_item_port.item_done();
    end
  endtask

  // Returns a uniform random cycle count in [lo, hi] (inclusive). If hi < lo,
  // behaves as [lo, lo]. Used only to idle before asserting *ready on B/R.
  function int unsigned stall_cycles(int unsigned lo, int unsigned hi);
    int unsigned a, b;
    a = lo;
    b = hi;
    if (b < a)
      b = a;
    return $urandom_range(a, b);
  endfunction

  // Drive nw single-beat writes: AW+W per beat, then nw B handshakes.
  task do_write(axi_transaction tr);
    int unsigned nw;
    nw = (tr.n_ops < 1) ? 1 : tr.n_ops;
    if (nw > 4)
      nw = 4;

    // --- Phase 1: address + write data channels (one loop iteration per beat) ---
    for (int i = 0; i < nw; i++) begin
      if (vif.aresetn !== 1'b1) begin
        vif.awvalid <= 1'b0;
        vif.wvalid <= 1'b0;
        wait (vif.aresetn === 1'b1);
        return;
      end
      begin
        logic [2:0]  use_id;
        logic [31:0] use_addr;
        logic [127:0] use_data;
        // Distinct AXI ID per beat; addresses spaced by 16 bytes per beat.
        use_id   = 3'(unsigned'(tr.id) + unsigned'(i));
        use_addr = tr.addr + (i << 4);
        use_data = tr.data + i;
        vif.awid    <= use_id;
        vif.awaddr  <= use_addr;
        vif.awvalid <= 1'b1;
        vif.wid     <= use_id;
        vif.wdata   <= use_data;
        vif.wvalid  <= 1'b1;
      end
      // Wait for AW handshake, W handshake, or reset — whichever happens first.
      // After a handshake, that channel's valid is dropped next posedge.
      // disable fork kills the other branch so we do not wait unnecessarily.
      fork
        begin wait (vif.awvalid && vif.awready); @(posedge vif.aclk); vif.awvalid <= 1'b0; end
        begin wait (vif.wvalid && vif.wready); @(posedge vif.aclk); vif.wvalid <= 1'b0; end
        begin wait (vif.aresetn !== 1'b1); end
      join_any
      disable fork;
      if (vif.aresetn !== 1'b1) begin
        vif.awvalid <= 1'b0;
        vif.wvalid <= 1'b0;
        wait (vif.aresetn === 1'b1);
        return;
      end
    end

    // --- Phase 2: write response channel — one B per issued write beat ---
    vif.bready <= 1'b0;
    repeat (nw) begin
      int unsigned sc;
      sc = stall_cycles(bready_stall_min, bready_stall_max);
      repeat (sc) @(posedge vif.aclk);
      vif.bready <= 1'b1;
      fork
        begin wait (vif.bvalid && vif.bready); end
        begin wait (vif.aresetn !== 1'b1); end
      join_any
      disable fork;
      if (vif.aresetn !== 1'b1) begin
        vif.bready <= 1'b0;
        vif.awvalid <= 1'b0;
        vif.wvalid <= 1'b0;
        wait (vif.aresetn === 1'b1);
        return;
      end
      @(posedge vif.aclk);
    end
    vif.bready <= 1'b0;
  endtask

  // Drive nr AR beats, then collect nr R beats (same stall pattern as writes).
  task do_read(axi_transaction tr);
    int unsigned nr;
    nr = (tr.n_ops < 1) ? 1 : tr.n_ops;
    if (nr > 4)
      nr = 4;

    for (int i = 0; i < nr; i++) begin
      if (vif.aresetn !== 1'b1) begin
        vif.arvalid <= 1'b0;
        wait (vif.aresetn === 1'b1);
        return;
      end
      begin
        logic [2:0]  use_id;
        logic [31:0] use_addr;
        use_id   = 3'(unsigned'(tr.id) + unsigned'(i));
        use_addr = tr.addr + (i << 4);
        vif.arid    <= use_id;
        vif.araddr  <= use_addr;
        vif.arvalid <= 1'b1;
      end
      fork
        begin wait (vif.arvalid && vif.arready); @(posedge vif.aclk); vif.arvalid <= 1'b0; end
        begin wait (vif.aresetn !== 1'b1); end
      join_any
      disable fork;
      if (vif.aresetn !== 1'b1) begin
        vif.arvalid <= 1'b0;
        wait (vif.aresetn === 1'b1);
        return;
      end
    end

    vif.rready <= 1'b0;
    repeat (nr) begin
      int unsigned sc;
      sc = stall_cycles(rready_stall_min, rready_stall_max);
      repeat (sc) @(posedge vif.aclk);
      vif.rready <= 1'b1;
      fork
        begin wait (vif.rvalid && vif.rready); end
        begin wait (vif.aresetn !== 1'b1); end
      join_any
      disable fork;
      if (vif.aresetn !== 1'b1) begin
        vif.rready <= 1'b0;
        vif.arvalid <= 1'b0;
        wait (vif.aresetn === 1'b1);
        return;
      end
      @(posedge vif.aclk);
    end
    vif.rready <= 1'b0;
  endtask
endclass
