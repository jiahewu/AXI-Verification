// End-to-end checker: correlates master-port vs slave-port observations from monitors.
// Contract (DESIGN_SPEC §1.1 / VERIFICATION_PLAN §1.1): in-order per master — no port-level
//   AXI out-of-order. Writes: per-master pending queues; slave write must match head for
//   exactly one master (deeper match = OOO). B responses must match pend_b FIFO order.
// Reads: per-master AR→R FIFO; out-of-order R is a violation. OBS_S_READ checks decode only.
`uvm_analysis_imp_decl(_m0)
`uvm_analysis_imp_decl(_m1)
`uvm_analysis_imp_decl(_m2)
`uvm_analysis_imp_decl(_m3)
`uvm_analysis_imp_decl(_s0)
`uvm_analysis_imp_decl(_s1)
`uvm_analysis_imp_decl(_s2)
`uvm_analysis_imp_decl(_s3)

// Master write seen at MST but not yet matched to a slave OBS_S_WRITE (FIFO per master).
typedef struct {
  int            master_id;
  logic [31:0]   addr;
  logic [127:0]  data;
  logic [2:0]    id;
  int unsigned   exp_slave;  // addr[5:4]: expected slave index from decode
} axi_sb_pend_wr_t;

// Pending read at master: one AR per entry, consumed in order when R arrives.
typedef struct {
  logic [31:0] addr;
  logic [2:0]  id;
} axi_sb_pend_rd_t;

class axi_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(axi_scoreboard)

  uvm_analysis_imp_m0 #(axi_obs_transaction, axi_scoreboard) imp_m0;
  uvm_analysis_imp_m1 #(axi_obs_transaction, axi_scoreboard) imp_m1;
  uvm_analysis_imp_m2 #(axi_obs_transaction, axi_scoreboard) imp_m2;
  uvm_analysis_imp_m3 #(axi_obs_transaction, axi_scoreboard) imp_m3;
  uvm_analysis_imp_s0 #(axi_obs_transaction, axi_scoreboard) imp_s0;
  uvm_analysis_imp_s1 #(axi_obs_transaction, axi_scoreboard) imp_s1;
  uvm_analysis_imp_s2 #(axi_obs_transaction, axi_scoreboard) imp_s2;
  uvm_analysis_imp_s3 #(axi_obs_transaction, axi_scoreboard) imp_s3;

  axi_sb_pend_wr_t pend_wr[4][$];
  logic [2:0]      pend_b[4][$];  // Expected BID order per master (one per OBS_M_WRITE_PHASE)
  axi_sb_pend_rd_t pend_rd[4][$];
  logic [127:0] mem_model[logic [31:0]];

  int unsigned n_m_wr, n_m_rd, n_s_wr;
  axi_obs_kind_e cg_kind;
  int            cg_mid;
  int            cg_sid;
  logic [1:0]    cg_reg;

  // cg_slave_wr_route: true originating master × slave port (slave monitor has no master_id).
  int            cg_route_mid;
  int            cg_route_sid;
  covergroup cg_slave_wr_route;
    option.per_instance = 1;
    cp_route_m: coverpoint cg_route_mid { bins m[] = {[0:3]}; }
    cp_route_s: coverpoint cg_route_sid { bins s[] = {[0:3]}; }
    cx_ms: cross cp_route_m, cp_route_s;
  endgroup

  // Outstanding queue depth after push (VERIFICATION_PLAN §4.2).
  int            cg_o_mid;
  int            cg_o_kind; // 0=pend_wr, 1=pend_b, 2=pend_rd
  int            cg_o_depth;
  covergroup cg_outstanding;
    option.per_instance = 1;
    cp_ok: coverpoint cg_o_kind { bins wr = {0}; bins pb = {1}; bins prd = {2}; }
    cp_om: coverpoint cg_o_mid { bins m[] = {[0:3]}; }
    cp_od: coverpoint cg_o_depth {
      bins d1 = {1};
      bins d2 = {2};
      bins d34 = {[3:4]};
      bins d5p = {[5:63]};
    }
    cx_o: cross cp_ok, cp_om, cp_od;
  endgroup

  // Another master had same addr in-flight (not duplicate data/id at head).
  int unsigned   cg_overlap_hit;
  covergroup cg_same_addr_overlap;
    option.per_instance = 1;
    cp_hit: coverpoint cg_overlap_hit { bins no = {0}; bins yes = {1}; }
  endgroup

  covergroup cg_axi;
    option.per_instance = 1;
    cp_kind: coverpoint cg_kind {
      bins b_m_wr = {OBS_M_WRITE_PHASE};
      bins b_m_ar = {OBS_M_AR};
      bins b_m_b  = {OBS_M_B};
      bins b_m_r  = {OBS_M_R};
      bins b_s_wr = {OBS_S_WRITE};
      bins b_s_ar = {OBS_S_READ};
    }
    cp_mid: coverpoint cg_mid { bins m[] = {[0:3]}; }
    cp_sid: coverpoint cg_sid { bins s[] = {[0:3]}; }
    cp_reg: coverpoint cg_reg { bins r[] = {[0:3]}; }
  endgroup

  function void sample_cov(axi_obs_transaction t);
    cg_kind = t.kind;
    cg_mid  = t.master_id;
    cg_sid  = t.slave_idx;
    cg_reg  = t.addr[5:4];
    cg_axi.sample();
    case (t.kind)
      OBS_M_WRITE_PHASE: n_m_wr++;
      OBS_M_AR:          n_m_rd++;
      OBS_S_WRITE:       n_s_wr++;
      default: ;
    endcase
  endfunction

  function void sample_outstanding(int mid, int knd, int depth);
    cg_o_mid   = mid;
    cg_o_kind  = knd;
    cg_o_depth = depth;
    cg_outstanding.sample();
  endfunction

  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg_axi = new;
    cg_slave_wr_route = new;
    cg_outstanding = new;
    cg_same_addr_overlap = new;
    imp_m0 = new("imp_m0", this);
    imp_m1 = new("imp_m1", this);
    imp_m2 = new("imp_m2", this);
    imp_m3 = new("imp_m3", this);
    imp_s0 = new("imp_s0", this);
    imp_s1 = new("imp_s1", this);
    imp_s2 = new("imp_s2", this);
    imp_s3 = new("imp_s3", this);
  endfunction

  virtual function void write_m0(axi_obs_transaction t); handle_mst(0, t); endfunction
  virtual function void write_m1(axi_obs_transaction t); handle_mst(1, t); endfunction
  virtual function void write_m2(axi_obs_transaction t); handle_mst(2, t); endfunction
  virtual function void write_m3(axi_obs_transaction t); handle_mst(3, t); endfunction
  virtual function void write_s0(axi_obs_transaction t); handle_slv(0, t); endfunction
  virtual function void write_s1(axi_obs_transaction t); handle_slv(1, t); endfunction
  virtual function void write_s2(axi_obs_transaction t); handle_slv(2, t); endfunction
  virtual function void write_s3(axi_obs_transaction t); handle_slv(3, t); endfunction

  static function bit sb_wr_matches_obs(axi_sb_pend_wr_t e, int sid, axi_obs_transaction t);
    return (e.exp_slave == sid && e.addr == t.addr && e.data == t.data && e.id == t.id);
  endfunction

  function void handle_mst(int mid, axi_obs_transaction t);
    case (t.kind)
      OBS_M_WRITE_PHASE: begin
        axi_sb_pend_wr_t p;
        p.master_id = mid;
        p.addr      = t.addr;
        p.data      = t.data;
        p.id        = t.id;
        p.exp_slave = t.addr[5:4];
        pend_wr[mid].push_back(p);
        pend_b[mid].push_back(t.id);
        sample_outstanding(mid, 0, pend_wr[mid].size());
        sample_outstanding(mid, 1, pend_b[mid].size());
      end
      OBS_M_AR: begin
        axi_sb_pend_rd_t r;
        r.addr = t.addr;
        r.id   = t.id;
        pend_rd[mid].push_back(r);
        sample_outstanding(mid, 2, pend_rd[mid].size());
      end
      OBS_M_B: begin
        if (pend_b[mid].size() == 0)
          `uvm_error(get_type_name(), $sformatf("M%0d extra B id=%0d bresp=%0d", mid, t.id, t.bresp))
        else if (pend_b[mid][0] != t.id)
          `uvm_error(get_type_name(), $sformatf("M%0d B order/id mismatch exp=%0d got=%0d", mid, pend_b[mid][0], t.id))
        else begin
          void'(pend_b[mid].pop_front());
          if (t.bresp != 2'b00)
            `uvm_error(get_type_name(), $sformatf("M%0d nonzero BRESP=%0d", mid, t.bresp))
        end
      end
      OBS_M_R: begin
        if (pend_rd[mid].size() == 0) begin
          `uvm_error(get_type_name(), $sformatf("M%0d unexpected R id=%0d", mid, t.id))
          return;
        end
        begin
          axi_sb_pend_rd_t e = pend_rd[mid][0];
          if (e.id != t.id)
            `uvm_error(get_type_name(), $sformatf("M%0d R id mismatch exp=%0d got=%0d", mid, e.id, t.id))
          if (mem_model.exists(e.addr)) begin
            if (mem_model[e.addr] !== t.data)
              `uvm_error(get_type_name(), $sformatf("M%0d RDATA mismatch addr=%h exp=%h got=%h", mid, e.addr, mem_model[e.addr], t.data))
          end
          pend_rd[mid].delete(0);
        end
      end
      default: ;
    endcase
    sample_cov(t);
  endfunction

  function void handle_slv(int sid, axi_obs_transaction t);
    case (t.kind)
      OBS_S_WRITE: begin
        int n_head_match;
        int head_mid;
        bit saw_ooo;
        if (t.addr[5:4] != sid)
          `uvm_error(get_type_name(), $sformatf("S%0d addr region mismatch addr[5:4]=%0d", sid, t.addr[5:4]))
        n_head_match = 0;
        head_mid = -1;
        saw_ooo = 1'b0;
        for (int mid = 0; mid < 4; mid++) begin
          if (pend_wr[mid].size() == 0)
            continue;
          if (sb_wr_matches_obs(pend_wr[mid][0], sid, t)) begin
            n_head_match++;
            head_mid = mid;
          end
          for (int j = 1; j < pend_wr[mid].size(); j++) begin
            if (sb_wr_matches_obs(pend_wr[mid][j], sid, t))
              saw_ooo = 1'b1;
          end
        end
        if (saw_ooo)
          `uvm_error(get_type_name(), $sformatf("S%0d write out-of-order vs master queue(s) addr=%h id=%0d", sid, t.addr, t.id))
        if (n_head_match == 1) begin
          bit same_line_ol;
          same_line_ol = 1'b0;
          for (int om = 0; om < 4; om++) begin
            if (om == head_mid)
              continue;
            for (int jx = 0; jx < pend_wr[om].size(); jx++) begin
              if (pend_wr[om][jx].addr == t.addr)
                same_line_ol = 1'b1;
            end
          end
          cg_route_mid = head_mid;
          cg_route_sid = sid;
          cg_slave_wr_route.sample();
          cg_overlap_hit = same_line_ol ? 1 : 0;
          cg_same_addr_overlap.sample();
          mem_model[pend_wr[head_mid][0].addr] = pend_wr[head_mid][0].data;
          pend_wr[head_mid].delete(0);
        end
        else if (n_head_match == 0)
          `uvm_error(get_type_name(), $sformatf("S%0d write not matched at any master head addr=%h id=%0d", sid, t.addr, t.id))
        else
          `uvm_error(get_type_name(), $sformatf("S%0d ambiguous write match (multiple master heads) addr=%h id=%0d", sid, t.addr, t.id))
      end
      OBS_S_READ: begin
        if (t.addr[5:4] != sid)
          `uvm_error(get_type_name(), $sformatf("S%0d read addr routed wrong region addr[5:4]=%0d", sid, t.addr[5:4]))
      end
      default: ;
    endcase
    sample_cov(t);
  endfunction

  function void check_phase(uvm_phase phase);
    int psum;
    super.check_phase(phase);
    psum = 0;
    foreach (pend_wr[i])
      psum += pend_wr[i].size();
    if (psum != 0)
      `uvm_error(get_type_name(), $sformatf("%0d writes never reached slave (pending in master queues)", psum))
    foreach (pend_b[i]) begin
      if (pend_b[i].size() != 0)
        `uvm_error(get_type_name(), $sformatf("M%0d %0d outstanding B (no matching OBS_M_B)", i, pend_b[i].size()))
    end
    foreach (pend_rd[i]) begin
      if (pend_rd[i].size() != 0)
        `uvm_error(get_type_name(), $sformatf("M%0d %0d unfinished reads", i, pend_rd[i].size()))
    end
    `uvm_info(get_type_name(), $sformatf("cov counters: m_wr=%0d m_ar=%0d s_wr=%0d | covergroups: cg_axi cg_slave_wr_route cg_outstanding cg_same_addr_overlap", n_m_wr, n_m_rd, n_s_wr), UVM_LOW)
  endfunction

  // Mid-sim reset: TB should call after DUT reset to drop pending predicts (cold mem).
  function void flush_after_reset();
    foreach (pend_wr[i])
      pend_wr[i].delete();
    foreach (pend_b[i])
      pend_b[i].delete();
    foreach (pend_rd[i])
      pend_rd[i].delete();
    mem_model.delete;
  endfunction

  virtual task reset_phase(uvm_phase phase);
    super.reset_phase(phase);
    flush_after_reset();
  endtask
endclass
