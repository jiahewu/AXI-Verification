class axi_slave_monitor extends uvm_monitor;
  `uvm_component_utils(axi_slave_monitor)
  virtual axi_if.SLV_MON vif;
  uvm_analysis_port #(axi_obs_transaction) ap;
  int sid;
  bit pending_aw;
  logic [31:0] p_addr;
  logic [2:0] p_awid;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual axi_if.SLV_MON)::get(this, "", "vif", vif))
      `uvm_fatal(get_type_name(), "No vif for slave monitor")
    if (!uvm_config_db#(int)::get(this, "", "slave_idx", sid))
      sid = 0;
  endfunction

  task run_phase(uvm_phase phase);
    fork
      watch_writes();
      watch_ar();
    join_none
  endtask

  task watch_writes();
    forever @(posedge vif.aclk) begin
      if (vif.awvalid && vif.awready) begin
        p_addr     = vif.awaddr;
        p_awid     = vif.awid;
        pending_aw = 1'b1;
      end
      if (vif.wvalid && vif.wready && pending_aw && (vif.wid == p_awid)) begin
        axi_obs_transaction o = axi_obs_transaction::type_id::create("s_w");
        o.kind      = OBS_S_WRITE;
        o.slave_idx = sid;
        o.addr      = p_addr;
        o.data      = vif.wdata;
        o.id        = p_awid;
        ap.write(o);
        pending_aw = 1'b0;
      end
    end
  endtask

  task watch_ar();
    forever @(posedge vif.aclk) begin
      if (vif.arvalid && vif.arready) begin
        axi_obs_transaction o = axi_obs_transaction::type_id::create("s_ar");
        o.kind      = OBS_S_READ;
        o.slave_idx = sid;
        o.addr      = vif.araddr;
        o.id        = vif.arid;
        ap.write(o);
      end
    end
  endtask
endclass
