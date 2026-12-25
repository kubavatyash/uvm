//------------------------------------------------------------------------------
// File: tb/test/ahb_base_test.svh
// Description: Base UVM Test (builds env/agent configs per UVM Cookbook)
//------------------------------------------------------------------------------
`ifndef AHB_BASE_TEST_SVH
`define AHB_BASE_TEST_SVH

class ahb_base_test extends uvm_test;
  `uvm_component_utils(ahb_base_test)

  ahb_env          m_env;
  ahb_env_config   m_env_cfg;
  ahb_agent_config m_ahb_cfg;

  function new(string name = "ahb_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    m_env_cfg = ahb_env_config::type_id::create("m_env_cfg");
    m_ahb_cfg = ahb_agent_config::type_id::create("m_ahb_cfg");

    if (!uvm_config_db #(virtual ahb_if)::get(this, "", AHB_VIF_KEY, m_ahb_cfg.vif)) begin
      `uvm_fatal("NOVIF", "Failed to get virtual interface 'ahb_vif' from uvm_config_db")
    end

    m_ahb_cfg.active          = UVM_ACTIVE;
    m_ahb_cfg.has_coverage    = 1'b1;
    m_env_cfg.m_ahb_agent_cfg = m_ahb_cfg;
    m_env_cfg.has_scoreboard  = 1'b1;

    uvm_config_db #(ahb_env_config)::set(this, "m_env*", AHB_ENV_CFG_KEY, m_env_cfg);
    m_env = ahb_env::type_id::create("m_env", this);
  endfunction

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    print_topology();
  endfunction

endclass

`endif
