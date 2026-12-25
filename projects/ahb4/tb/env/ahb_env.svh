//------------------------------------------------------------------------------
// File: tb/env/ahb_env.svh
// Description: UVM Cookbook AHB4 Environment
//------------------------------------------------------------------------------
`ifndef AHB_ENV_SVH
`define AHB_ENV_SVH

class ahb_env extends uvm_env;
  `uvm_component_utils(ahb_env)

  ahb_env_config m_cfg;
  ahb_agent      m_ahb_agent;
  ahb_scoreboard m_scoreboard;

  function new(string name = "ahb_env", uvm_component parent = null);
    super.new(name, parent);
    m_cfg = null;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(ahb_env_config)::get(this, "", AHB_ENV_CFG_KEY, m_cfg)) begin
      `uvm_fatal("NOCFG", "Failed to get ahb_env_config in ahb_env")
    end
    uvm_config_db #(ahb_agent_config)::set(this, "m_ahb_agent*", AHB_AGENT_CFG_KEY, m_cfg.m_ahb_agent_cfg);
    m_ahb_agent = ahb_agent::type_id::create("m_ahb_agent", this);
    if (m_cfg.has_scoreboard) begin
      m_scoreboard = ahb_scoreboard::type_id::create("m_scoreboard", this);
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (m_cfg.has_scoreboard) begin
      m_ahb_agent.ap.connect(m_scoreboard.analysis_export);
    end
  endfunction

endclass

`endif
