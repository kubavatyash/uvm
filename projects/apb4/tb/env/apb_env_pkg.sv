//------------------------------------------------------------------------------
// File: tb/env/apb_env_pkg.sv
// Description: APB4 Environment Package
//------------------------------------------------------------------------------
`ifndef APB_ENV_PKG_SV
`define APB_ENV_PKG_SV

`ifdef SVPP_COMPAT
  `include "uvm_svpp_macros.svh"
`else
  `include "uvm_macros.svh"
`endif

package apb_env_pkg;
  import uvm_pkg::*;
  import apb_agent_pkg::*;

  localparam string APB_ENV_CFG_KEY = "apb_env_config";

  `include "apb_env_config.svh"
  `include "apb_scoreboard.svh"
  `include "apb_env.svh"

endpackage

`endif
