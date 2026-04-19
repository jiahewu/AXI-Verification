// Monitor → scoreboard / coverage observation
typedef enum {
  OBS_NONE,
  OBS_M_WRITE_PHASE,  // AW and W handshakes completed for one write
  OBS_M_AR,           // AR handshake at master port
  OBS_M_B,
  OBS_M_R,
  OBS_S_WRITE,
  OBS_S_READ          // AR handshake observed at slave port
} axi_obs_kind_e;

class axi_obs_transaction extends uvm_sequence_item;
  axi_obs_kind_e kind;
  int master_id;
  int slave_idx;
  logic [31:0] addr;
  logic [127:0] data;
  logic [2:0] id;
  logic [1:0] bresp;

  `uvm_object_utils_begin(axi_obs_transaction)
    `uvm_field_enum(axi_obs_kind_e, kind, UVM_ALL_ON)
    `uvm_field_int(master_id, UVM_ALL_ON)
    `uvm_field_int(slave_idx, UVM_ALL_ON)
    `uvm_field_int(addr, UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(data, UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(id, UVM_ALL_ON | UVM_HEX)
    `uvm_field_int(bresp, UVM_ALL_ON | UVM_HEX)
  `uvm_object_utils_end

  function new(string name = "axi_obs_transaction");
    super.new(name);
  endfunction
endclass
