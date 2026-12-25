//------------------------------------------------------------------------------
// File: tb/apb_agent/apb_agent_pkg.sv
// Description: APB4 Agent Package (UVM Cookbook packaging convention)
//------------------------------------------------------------------------------
`ifndef APB_AGENT_PKG_SV
`define APB_AGENT_PKG_SV

`ifdef SVPP_COMPAT
  `include "uvm_svpp_macros.svh"
`else
  `include "uvm_macros.svh"
`endif

package apb_agent_pkg;
  import uvm_pkg::*;

  localparam string APB_AGENT_CFG_KEY = "apb_agent_config";
  localparam string APB_VIF_KEY       = "apb_vif";

  `include "apb_seq_item.svh"
  `include "apb_agent_config.svh"
  `include "apb_sequencer.svh"
  `include "apb_driver.svh"
  `include "apb_monitor.svh"
  `include "apb_coverage_monitor.svh"
  `include "apb_agent.svh"

endpackage

`endif
