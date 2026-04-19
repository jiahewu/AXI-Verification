class axi_interconnect_env extends uvm_env;
  `uvm_component_utils(axi_interconnect_env)

  axi_master_agent m_agents[4];
  axi_slave_agent  s_agents[4];
  axi_scoreboard   sb;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    foreach (m_agents[i]) begin
      m_agents[i] = axi_master_agent::type_id::create($sformatf("m_agents[%0d]", i), this);
      m_agents[i].is_active = UVM_ACTIVE;
    end
    foreach (s_agents[i]) begin
      s_agents[i] = axi_slave_agent::type_id::create($sformatf("s_agents[%0d]", i), this);
      s_agents[i].is_active = UVM_ACTIVE;
    end
    sb = axi_scoreboard::type_id::create("sb", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    m_agents[0].ap.connect(sb.imp_m0);
    m_agents[1].ap.connect(sb.imp_m1);
    m_agents[2].ap.connect(sb.imp_m2);
    m_agents[3].ap.connect(sb.imp_m3);
    s_agents[0].ap.connect(sb.imp_s0);
    s_agents[1].ap.connect(sb.imp_s1);
    s_agents[2].ap.connect(sb.imp_s2);
    s_agents[3].ap.connect(sb.imp_s3);
  endfunction
endclass
