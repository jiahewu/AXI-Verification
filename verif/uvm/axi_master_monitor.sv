class axi_master_monitor extends uvm_monitor;
  `uvm_component_utils(axi_master_monitor)
  virtual axi_if.MST_MON vif;
  uvm_analysis_port #(axi_obs_transaction) ap;
  int mid;
  bit pending_aw;
  logic [31:0] p_addr;
  logic [2:0] p_awid;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual axi_if.MST_MON)::get(this, "", "vif", vif))
      `uvm_fatal(get_type_name(), "No vif for master monitor")
    if (!uvm_config_db#(int)::get(this, "", "master_id", mid))
      mid = 0;
  endfunction

  task run_phase(uvm_phase phase);
    fork
      watch_writes();
      watch_ar();
      watch_b();
      watch_r();
    join_none
  endtask

  task watch_ar();
    forever @(posedge vif.aclk) begin
      if (vif.arvalid && vif.arready) begin
        axi_obs_transaction o = axi_obs_transaction::type_id::create("m_ar");
        o.kind      = OBS_M_AR;
        o.master_id = mid;
        o.addr      = vif.araddr;
        o.id        = vif.arid;
        ap.write(o);
      end
    end
  endtask

  task watch_writes();
    forever @(posedge vif.aclk) begin
      if (vif.awvalid && vif.awready) begin
        p_addr    = vif.awaddr;
        p_awid    = vif.awid;
        pending_aw = 1'b1;
      end
      if (vif.wvalid && vif.wready && pending_aw && (vif.wid == p_awid)) begin
        axi_obs_transaction o = axi_obs_transaction::type_id::create("m_w");
        o.kind      = OBS_M_WRITE_PHASE;
        o.master_id = mid;
        o.addr      = p_addr;
        o.data      = vif.wdata;
        o.id        = p_awid;
        ap.write(o);
        pending_aw = 1'b0;
      end
    end
  endtask

  task watch_b();
    forever @(posedge vif.aclk) begin
      if (vif.bvalid && vif.bready) begin
        axi_obs_transaction o = axi_obs_transaction::type_id::create("m_b");
        o.kind      = OBS_M_B;
        o.master_id = mid;
        o.id        = vif.bid;
        o.bresp     = vif.bresp;
        ap.write(o);
      end
    end
  endtask

  task watch_r();
    forever @(posedge vif.aclk) begin
      if (vif.rvalid && vif.rready) begin
        axi_obs_transaction o = axi_obs_transaction::type_id::create("m_r");
        o.kind      = OBS_M_R;
        o.master_id = mid;
        o.id        = vif.rid;
        o.data      = vif.rdata;
        ap.write(o);
      end
    end
  endtask
endclass
