//------------------------------------------------------------------------------
// File: tb/test/apb_base_test.svh
// Description: Base UVM Test (builds env/agent configs per UVM Cookbook)
//------------------------------------------------------------------------------
`ifndef APB_BASE_TEST_SVH
`define APB_BASE_TEST_SVH

class apb_base_test extends uvm_test;
  `uvm_component_utils(apb_base_test)

  apb_env          m_env;
  apb_env_config   m_env_cfg;
  apb_agent_config m_apb_cfg;

  function new(string name = "apb_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    m_env_cfg = apb_env_config::type_id::create("m_env_cfg");
    m_apb_cfg = apb_agent_config::type_id::create("m_apb_cfg");

    if (!uvm_config_db #(virtual apb_if)::get(this, "", APB_VIF_KEY, m_apb_cfg.vif)) begin
      `uvm_fatal("NOVIF", "Failed to get virtual interface 'apb_vif' from uvm_config_db")
    end

    m_apb_cfg.active       = UVM_ACTIVE;
    m_apb_cfg.has_coverage = 1'b1;
    m_env_cfg.m_apb_agent_cfg = m_apb_cfg;
    m_env_cfg.has_scoreboard  = 1'b1;

    uvm_config_db #(apb_env_config)::set(this, "m_env*", APB_ENV_CFG_KEY, m_env_cfg);
    m_env = apb_env::type_id::create("m_env", this);
  endfunction

  virtual function void end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    print_topology();
  endfunction

endclass

`endif
