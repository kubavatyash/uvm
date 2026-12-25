//------------------------------------------------------------------------------
// File: tb/apb_agent/apb_agent_config.svh
// Description: APB4 Agent Configuration Object (UVM Cookbook pattern)
//------------------------------------------------------------------------------
`ifndef APB_AGENT_CONFIG_SVH
`define APB_AGENT_CONFIG_SVH

class apb_agent_config extends uvm_object;
  `uvm_object_utils(apb_agent_config)

  virtual apb_if vif;

  uvm_active_passive_enum active       = UVM_ACTIVE;
  bit                     has_coverage = 1'b1;
  bit [7:0]               start_addr   = 8'h00;
  bit [7:0]               end_addr     = 8'h1C;

  function new(string name = "apb_agent_config");
    super.new(name);
  endfunction

endclass

`endif
