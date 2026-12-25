//------------------------------------------------------------------------------
// File: tb/env/apb_env.svh
// Description: UVM Cookbook APB4 Environment
//------------------------------------------------------------------------------
`ifndef APB_ENV_SVH
`define APB_ENV_SVH

class apb_env extends uvm_env;
  `uvm_component_utils(apb_env)

  apb_env_config m_cfg;
  apb_agent      m_apb_agent;
  apb_scoreboard m_scoreboard;

  function new(string name = "apb_env", uvm_component parent = null);
    super.new(name, parent);
    m_cfg = null;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(apb_env_config)::get(this, "", APB_ENV_CFG_KEY, m_cfg)) begin
      `uvm_fatal("NOCFG", "Failed to get apb_env_config in apb_env")
    end
    uvm_config_db #(apb_agent_config)::set(this, "m_apb_agent*", APB_AGENT_CFG_KEY, m_cfg.m_apb_agent_cfg);
    m_apb_agent = apb_agent::type_id::create("m_apb_agent", this);
    if (m_cfg.has_scoreboard) begin
      m_scoreboard = apb_scoreboard::type_id::create("m_scoreboard", this);
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (m_cfg.has_scoreboard) begin
      m_apb_agent.ap.connect(m_scoreboard.analysis_export);
    end
  endfunction

endclass

`endif
