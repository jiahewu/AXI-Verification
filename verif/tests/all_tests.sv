package tb_tests_pkg;
  `include "uvm_macros.svh"
  import uvm_pkg::*;
  import axi_pkg::*;

class base_test extends uvm_test;
  `uvm_component_utils(base_test)
  axi_interconnect_env env;
  virtual axi_tb_rst_if v_rst;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    env = axi_interconnect_env::type_id::create("env", this);
    set_vifs();
    void'(uvm_config_db#(virtual axi_tb_rst_if)::get(this, "", "rst_vif", v_rst));
  endfunction

  function void set_vifs();
    for (int i = 0; i < 4; i++) begin
      uvm_config_db#(virtual axi_if.MST)::set(this, $sformatf("env.m_agents[%0d].drv", i), "vif", axi_tb_vif_holder::mst[i]);
      uvm_config_db#(virtual axi_if.MST_MON)::set(this, $sformatf("env.m_agents[%0d].mon", i), "vif", axi_tb_vif_holder::mst[i]);
      uvm_config_db#(int)::set(this, $sformatf("env.m_agents[%0d].drv", i), "master_id", i);
      uvm_config_db#(int)::set(this, $sformatf("env.m_agents[%0d].mon", i), "master_id", i);

      uvm_config_db#(virtual axi_if.SLV)::set(this, $sformatf("env.s_agents[%0d].drv", i), "vif", axi_tb_vif_holder::slv[i]);
      uvm_config_db#(virtual axi_if.SLV_MON)::set(this, $sformatf("env.s_agents[%0d].mon", i), "vif", axi_tb_vif_holder::slv[i]);
      uvm_config_db#(int)::set(this, $sformatf("env.s_agents[%0d].drv", i), "slave_idx", i);
      uvm_config_db#(int)::set(this, $sformatf("env.s_agents[%0d].mon", i), "slave_idx", i);
    end
  endfunction

  function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    uvm_top.print_topology();
  endfunction
endclass

class test_smoke extends base_test;
  `uvm_component_utils(test_smoke)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    axi_wr_seq wr;
    axi_rd_seq rd;
    phase.raise_objection(this);
    for (int r = 0; r < 4; r++) begin
      wr = axi_wr_seq::type_id::create($sformatf("wr%0d", r));
      wr.addr = 32'h0000_0100 | (r << 4);
      wr.data = 128'hC0DE_0000 + r;
      wr.id   = r[2:0];
      wr.start(env.m_agents[0].sqr);

      rd = axi_rd_seq::type_id::create($sformatf("rd%0d", r));
      rd.addr = 32'h0000_0100 | (r << 4);
      rd.id   = r[2:0];
      rd.start(env.m_agents[0].sqr);
    end
    #200;
    phase.drop_objection(this);
  endtask
endclass

class test_multi_master extends base_test;
  `uvm_component_utils(test_multi_master)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    for (int i = 0; i < 4; i++) begin
      automatic int k = i;
      fork
        begin
          axi_wr_seq wr;
          axi_rd_seq rd;
          wr = axi_wr_seq::type_id::create($sformatf("wr_m%0d", k));
          wr.addr = 32'h0000_0200 | (k << 4);
          wr.data = 128'hACE0_0000 + k;
          wr.id   = k[2:0];
          wr.start(env.m_agents[k].sqr);

          rd = axi_rd_seq::type_id::create($sformatf("rd_m%0d", k));
          rd.addr = 32'h0000_0200 | (k << 4);
          rd.id   = k[2:0];
          rd.start(env.m_agents[k].sqr);
        end
      join_none
    end
    wait fork;
    #300;
    phase.drop_objection(this);
  endtask
endclass

class test_random_stress extends base_test;
  `uvm_component_utils(test_random_stress)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    for (int i = 0; i < 4; i++) begin
      automatic int k = i;
      fork
        begin
          axi_rand_stress_seq seq;
          seq = axi_rand_stress_seq::type_id::create($sformatf("stress%0d", k));
          seq.n_txn = 25;
          seq.start(env.m_agents[k].sqr);
        end
      join_none
    end
    wait fork;
    #500;
    phase.drop_objection(this);
  endtask
endclass

// Multi-beat items per master (n_ops=2) to exercise pending B/R and slave write ordering.
class test_in_order_stress extends base_test;
  `uvm_component_utils(test_in_order_stress)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    for (int i = 0; i < 4; i++) begin
      automatic int k = i;
      fork
        begin
          axi_wr_seq wr;
          axi_rd_seq rd;
          wr = axi_wr_seq::type_id::create($sformatf("wr_io%0d", k));
          wr.addr  = 32'h0000_0300 | (k << 4);
          wr.data  = 128'hF00D_0000 + k;
          wr.id    = k[2:0];
          wr.n_ops = 2;
          wr.start(env.m_agents[k].sqr);

          rd = axi_rd_seq::type_id::create($sformatf("rd_io%0d", k));
          rd.addr  = 32'h0000_0300 | (k << 4);
          rd.id    = k[2:0];
          rd.n_ops = 2;
          rd.start(env.m_agents[k].sqr);
        end
      join_none
    end
    wait fork;
    #500;
    phase.drop_objection(this);
  endtask
endclass

// Full mid × region matrix (16 cells) for cg_slave_wr_route closure.
class test_all_regions_deterministic extends base_test;
  `uvm_component_utils(test_all_regions_deterministic)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    for (int mid = 0; mid < 4; mid++) begin
      automatic int m = mid;
      fork
        begin
          for (int rg = 0; rg < 4; rg++) begin
            axi_matrix_wr_rd_seq mseq;
            mseq = axi_matrix_wr_rd_seq::type_id::create($sformatf("mat_m%0d_r%0d", m, rg));
            mseq.region    = rg;
            mseq.base_addr = 32'h0000_0800 + (m * 32'h400);
            mseq.data_pat  = 128'hA5A5_0000 + (m * 16) + rg;
            mseq.start(env.m_agents[m].sqr);
          end
        end
      join_none
    end
    wait fork;
    #600;
    phase.drop_objection(this);
  endtask
endclass

// Repeated same ID on one master (single-beat items).
class test_same_id_multi_txn extends base_test;
  `uvm_component_utils(test_same_id_multi_txn)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    axi_same_id_burst_seq seq;
    phase.raise_objection(this);
    seq = axi_same_id_burst_seq::type_id::create("same_id");
    seq.n_items   = 12;
    seq.fixed_id  = 3'h5;
    seq.addr_base = 32'h0000_0A00;
    seq.start(env.m_agents[0].sqr);
    #400;
    phase.drop_objection(this);
  endtask
endclass

class test_long_run extends base_test;
  `uvm_component_utils(test_long_run)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    for (int i = 0; i < 4; i++) begin
      automatic int k = i;
      fork
        begin
          axi_long_stress_seq seq;
          seq = axi_long_stress_seq::type_id::create($sformatf("long%0d", k));
          seq.n_txn = 250;
          seq.start(env.m_agents[k].sqr);
        end
      join_none
    end
    wait fork;
    #800;
    phase.drop_objection(this);
  endtask
endclass

// Overlapping writes to same address from two masters; distinct data/id for SB matching.
class test_same_addr_race extends base_test;
  `uvm_component_utils(test_same_addr_race)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    fork
      begin
        axi_same_line_wr_seq w0;
        w0 = axi_same_line_wr_seq::type_id::create("w0");
        w0.addr = 32'h0000_0C00;
        w0.data = 128'h1111_0000;
        w0.id   = 3'h0;
        w0.start(env.m_agents[0].sqr);
      end
      begin
        axi_same_line_wr_seq w1;
        w1 = axi_same_line_wr_seq::type_id::create("w1");
        w1.addr = 32'h0000_0C00;
        w1.data = 128'h2222_0000;
        w1.id   = 3'h1;
        w1.start(env.m_agents[1].sqr);
      end
    join
    #400;
    phase.drop_objection(this);
  endtask
endclass

class test_slow_b_r extends base_test;
  `uvm_component_utils(test_slow_b_r)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    for (int i = 0; i < 4; i++) begin
      uvm_config_db#(int unsigned)::set(this, $sformatf("env.m_agents[%0d].drv", i), "bready_stall_max", 4);
      uvm_config_db#(int unsigned)::set(this, $sformatf("env.m_agents[%0d].drv", i), "rready_stall_max", 4);
    end
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    for (int i = 0; i < 4; i++) begin
      automatic int k = i;
      fork
        begin
          axi_rand_stress_seq seq;
          seq = axi_rand_stress_seq::type_id::create($sformatf("slow%0d", k));
          seq.n_txn = 20;
          seq.start(env.m_agents[k].sqr);
        end
      join_none
    end
    wait fork;
    #500;
    phase.drop_objection(this);
  endtask
endclass

class test_slave_backpressure extends base_test;
  `uvm_component_utils(test_slave_backpressure)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    for (int i = 0; i < 4; i++) begin
      uvm_config_db#(bit)::set(this, $sformatf("env.s_agents[%0d].drv", i), "slv_backpressure_en", 1'b1);
      uvm_config_db#(int)::set(this, $sformatf("env.s_agents[%0d].drv", i), "slv_ready_hold_pct", 65);
    end
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    for (int i = 0; i < 4; i++) begin
      automatic int k = i;
      fork
        begin
          axi_rand_stress_seq seq;
          seq = axi_rand_stress_seq::type_id::create($sformatf("bp%0d", k));
          seq.n_txn = 30;
          seq.start(env.m_agents[k].sqr);
        end
      join_none
    end
    wait fork;
    #600;
    phase.drop_objection(this);
  endtask
endclass

// Pulse ARESETn between transactions; flush scoreboard; post-reset WR/RD (drivers tolerate reset during B/R).
class test_reset_mid_txn extends base_test;
  `uvm_component_utils(test_reset_mid_txn)

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    axi_wr_seq wr;
    axi_rd_seq rd;
    phase.raise_objection(this);
    if (v_rst == null)
      `uvm_fatal(get_type_name(), "rst_vif not set from tb_top for test_reset_mid_txn")
    @(posedge v_rst.aclk);
    wr = axi_wr_seq::type_id::create("pre_wr");
    wr.addr = 32'h0000_0E00;
    wr.data = 128'hDEAD_BEEF;
    wr.id   = 3'h3;
    wr.start(env.m_agents[0].sqr);
    #80;
    v_rst.rst_n = 1'b0;
    repeat (12) @(posedge v_rst.aclk);
    env.sb.flush_after_reset();
    v_rst.rst_n = 1'b1;
    repeat (10) @(posedge v_rst.aclk);
    rd = axi_rd_seq::type_id::create("post_rd");
    rd.addr = 32'h0000_0F00;
    rd.id   = 3'h1;
    rd.start(env.m_agents[0].sqr);
    wr = axi_wr_seq::type_id::create("post_wr");
    wr.addr = 32'h0000_0F00;
    wr.data = 128'hCAFE_0001;
    wr.id   = 3'h1;
    wr.start(env.m_agents[0].sqr);
    #300;
    phase.drop_objection(this);
  endtask
endclass

endpackage
