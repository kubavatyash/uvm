//------------------------------------------------------------------------------
// File: tb/env/ahb_env_config.svh
// Description: AHB4 Environment Configuration Object (UVM Cookbook pattern)
//------------------------------------------------------------------------------
`ifndef AHB_ENV_CONFIG_SVH
`define AHB_ENV_CONFIG_SVH

class ahb_env_config extends uvm_object;
  `uvm_object_utils(ahb_env_config)

  ahb_agent_config m_ahb_agent_cfg;
  bit              has_scoreboard = 1'b1;

  function new(string name = "ahb_env_config");
    super.new(name);
  endfunction

endclass

`endif
