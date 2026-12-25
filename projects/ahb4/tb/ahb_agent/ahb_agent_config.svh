//------------------------------------------------------------------------------
// File: tb/ahb_agent/ahb_agent_config.svh
// Description: AHB4 Agent Configuration Object (UVM Cookbook pattern)
//------------------------------------------------------------------------------
`ifndef AHB_AGENT_CONFIG_SVH
`define AHB_AGENT_CONFIG_SVH

class ahb_agent_config extends uvm_object;
  `uvm_object_utils(ahb_agent_config)

  virtual ahb_if vif;

  uvm_active_passive_enum active       = UVM_ACTIVE;
  bit                     has_coverage = 1'b1;
  bit [31:0]              start_addr   = 32'h0000_0000;
  bit [31:0]              end_addr     = 32'h0000_00FF;

  function new(string name = "ahb_agent_config");
    super.new(name);
  endfunction

endclass

`endif
