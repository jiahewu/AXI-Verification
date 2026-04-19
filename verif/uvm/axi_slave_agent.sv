class axi_slave_agent extends uvm_agent;
  `uvm_component_utils(axi_slave_agent)
  axi_slave_driver   drv;
  axi_slave_monitor  mon;
  uvm_analysis_port #(axi_obs_transaction) ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    mon = axi_slave_monitor::type_id::create("mon", this);
    ap  = mon.ap;
    if (is_active) begin
      drv = axi_slave_driver::type_id::create("drv", this);
    end
  endfunction
endclass
