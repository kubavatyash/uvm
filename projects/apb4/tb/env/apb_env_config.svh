//------------------------------------------------------------------------------
// File: tb/env/apb_env_config.svh
// Description: APB4 Environment Configuration Object (UVM Cookbook pattern)
//------------------------------------------------------------------------------
`ifndef APB_ENV_CONFIG_SVH
`define APB_ENV_CONFIG_SVH

class apb_env_config extends uvm_object;
  `uvm_object_utils(apb_env_config)

  apb_agent_config m_apb_agent_cfg;
  bit              has_scoreboard = 1'b1;

  function new(string name = "apb_env_config");
    super.new(name);
  endfunction

endclass

`endif
