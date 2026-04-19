// Sequence item: single-beat read or write
class axi_transaction extends uvm_sequence_item;
  rand bit        is_write;
  rand logic [31:0] addr;
  rand logic [127:0] data;
  rand logic [2:0] id;
  rand int unsigned pre_delay;
  rand int unsigned post_delay;
  // Back-to-back channel ops before all B/R (driver); 1 = legacy single beat.
  rand int unsigned n_ops = 1;

  constraint c_delay { pre_delay <= 20; post_delay <= 20; }
  constraint c_addr_region { addr[5:4] inside {[0:3]}; }
  constraint c_n_ops { n_ops inside {[1:2]}; }

  `uvm_object_utils_begin(axi_transaction)
    `uvm_field_int(is_write, UVM_ALL_ON)
    `uvm_field_int(addr, UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(data, UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(id, UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(pre_delay, UVM_ALL_ON)
    `uvm_field_int(post_delay, UVM_ALL_ON)
    `uvm_field_int(n_ops, UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "axi_transaction");
    super.new(name);
  endfunction

  function int unsigned expected_slave_idx();
    return addr[5:4];
  endfunction
endclass
