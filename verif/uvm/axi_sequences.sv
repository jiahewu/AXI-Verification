class axi_wr_seq extends uvm_sequence #(axi_transaction);
  `uvm_object_utils(axi_wr_seq)
  rand logic [31:0]   addr;
  rand logic [127:0]  data;
  rand logic [2:0]    id;
  int unsigned n_ops = 1;

  function new(string name = "axi_wr_seq");
    super.new(name);
  endfunction

  task body();
    axi_transaction tr = axi_transaction::type_id::create("tr");
    start_item(tr);
    tr.is_write   = 1'b1;
    tr.addr       = addr;
    tr.data       = data;
    tr.id         = id;
    tr.n_ops      = n_ops;
    tr.pre_delay  = 0;
    tr.post_delay = 0;
    finish_item(tr);
  endtask
endclass

class axi_rd_seq extends uvm_sequence #(axi_transaction);
  `uvm_object_utils(axi_rd_seq)
  rand logic [31:0] addr;
  rand logic [2:0]  id;
  int unsigned n_ops = 1;

  function new(string name = "axi_rd_seq");
    super.new(name);
  endfunction

  task body();
    axi_transaction tr = axi_transaction::type_id::create("tr");
    start_item(tr);
    tr.is_write   = 1'b0;
    tr.addr       = addr;
    tr.id         = id;
    tr.n_ops      = n_ops;
    tr.pre_delay  = 0;
    tr.post_delay = 0;
    finish_item(tr);
  endtask
endclass

class axi_rand_stress_seq extends uvm_sequence #(axi_transaction);
  `uvm_object_utils(axi_rand_stress_seq)
  int n_txn = 50;
  int mid   = 0;

  function new(string name = "axi_rand_stress_seq");
    super.new(name);
  endfunction

  task body();
    axi_transaction tr;
    repeat (n_txn) begin
      tr = axi_transaction::type_id::create("tr");
      start_item(tr);
      if (!tr.randomize() with {
        addr[5:4] inside {[0:3]};
        id inside {[0:7]};
        pre_delay  inside {[0:5]};
        post_delay inside {[0:5]};
      })
        `uvm_fatal(get_type_name(), "randomize failed")
      finish_item(tr);
    end
  endtask
endclass

// One directed WR+RD for a (master uses its sequencer) region in addr[5:4].
class axi_matrix_wr_rd_seq extends uvm_sequence #(axi_transaction);
  `uvm_object_utils(axi_matrix_wr_rd_seq)
  int unsigned region;  // 0..3 -> addr[5:4]
  logic [31:0] base_addr;
  logic [127:0] data_pat;

  function new(string name = "axi_matrix_wr_rd_seq");
    super.new(name);
  endfunction

  task body();
    axi_transaction tw, trd;
    logic [31:0] use_addr;
    use_addr = base_addr | (region << 4);
    tw = axi_transaction::type_id::create("tw");
    start_item(tw);
    tw.is_write  = 1'b1;
    tw.addr      = use_addr;
    tw.data      = data_pat;
    tw.id        = region[2:0];
    tw.n_ops     = 1;
    tw.pre_delay = 0;
    tw.post_delay = 0;
    finish_item(tw);
    trd = axi_transaction::type_id::create("trd");
    start_item(trd);
    trd.is_write  = 1'b0;
    trd.addr      = use_addr;
    trd.id        = region[2:0];
    trd.n_ops     = 1;
    trd.pre_delay = 0;
    trd.post_delay = 0;
    finish_item(trd);
  endtask
endclass

// Same AWID/ARID across multiple single-beat items (n_ops=1).
class axi_same_id_burst_seq extends uvm_sequence #(axi_transaction);
  `uvm_object_utils(axi_same_id_burst_seq)
  int n_items = 8;
  logic [2:0] fixed_id = 3'h2;
  logic [31:0] addr_base = 32'h0000_0500;

  function new(string name = "axi_same_id_burst_seq");
    super.new(name);
  endfunction

  task body();
    axi_transaction tr;
    for (int k = 0; k < n_items; k++) begin
      tr = axi_transaction::type_id::create("tr");
      start_item(tr);
      tr.is_write   = ($urandom_range(0, 1) != 0);
      tr.addr       = addr_base + (k * 32'h40);
      tr.id         = fixed_id;
      tr.n_ops      = 1;
      tr.pre_delay  = $urandom_range(0, 2);
      tr.post_delay = $urandom_range(0, 2);
      if (tr.is_write)
        tr.data = 128'hBEEF_0000 + k;
      finish_item(tr);
    end
  endtask
endclass

// Long random stress; optional tighter delay bounds for runtime.
class axi_long_stress_seq extends uvm_sequence #(axi_transaction);
  `uvm_object_utils(axi_long_stress_seq)
  int n_txn = 300;
  int pre_dmax = 5;
  int post_dmax = 5;

  function new(string name = "axi_long_stress_seq");
    super.new(name);
  endfunction

  task body();
    axi_transaction tr;
    repeat (n_txn) begin
      tr = axi_transaction::type_id::create("tr");
      start_item(tr);
      if (!tr.randomize() with {
        addr[5:4] inside {[0:3]};
        id inside {[0:7]};
        pre_delay  inside {[0:pre_dmax]};
        post_delay inside {[0:post_dmax]};
      })
        `uvm_fatal(get_type_name(), "randomize failed")
      finish_item(tr);
    end
  endtask
endclass

// Same decode line (addr[5:4]); caller sets per-master addr/data/id (distinct data per master).
class axi_same_line_wr_seq extends uvm_sequence #(axi_transaction);
  `uvm_object_utils(axi_same_line_wr_seq)
  logic [31:0] addr;
  logic [127:0] data;
  logic [2:0] id;

  function new(string name = "axi_same_line_wr_seq");
    super.new(name);
  endfunction

  task body();
    axi_transaction tr = axi_transaction::type_id::create("tr");
    start_item(tr);
    tr.is_write   = 1'b1;
    tr.addr       = addr;
    tr.data       = data;
    tr.id         = id;
    tr.n_ops      = 1;
    tr.pre_delay  = 0;
    tr.post_delay = 0;
    finish_item(tr);
  endtask
endclass
