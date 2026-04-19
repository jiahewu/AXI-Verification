package axi_pkg;
  `include "uvm_macros.svh"
  import uvm_pkg::*;

  // Populated from tb_top initial (packages cannot use $root).
  class axi_tb_vif_holder;
    static virtual axi_if mst[4];
    static virtual axi_if slv[4];
  endclass
  `include "axi_transaction.sv"
  `include "axi_obs_transaction.sv"
  `include "axi_master_sequencer.sv"
  `include "axi_master_driver.sv"
  `include "axi_master_monitor.sv"
  `include "axi_master_agent.sv"
  `include "axi_slave_driver.sv"
  `include "axi_slave_monitor.sv"
  `include "axi_slave_agent.sv"
  `include "axi_scoreboard.sv"
  `include "axi_interconnect_env.sv"
  `include "axi_sequences.sv"
endpackage
