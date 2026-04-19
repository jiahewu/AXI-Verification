// Paths relative to AXI_Interconnect repository root (cd there before vlog -f)
// Also pass +incdir+$UVM_HOME/src on the vlog command line (see questa_run.do).

+incdir+verif/uvm

des/Arbitration_Logic.v
des/gen_fifo.v
des/PE_FIFO1.v
des/PE_FIFO2.v
des/routing_logic.v
des/router.v
des/network.v
des/slave_interface_task.v
des/master_interface_task.v
des/axi_interconnect.v

verif/uvm/axi_if.sv
verif/uvm/axi_pkg.sv

verif/tb/axi_tb_rst_if.sv

verif/tests/all_tests.sv
verif/tb/axi_interconnect_xcheck.sv
verif/tb/tb_top.sv
