//------------------------------------------------------------------------------
// File: tb/env/ahb_env_pkg.sv
// Description: AHB4 Environment Package
//------------------------------------------------------------------------------
`ifndef AHB_ENV_PKG_SV
`define AHB_ENV_PKG_SV

`ifdef SVPP_COMPAT
  `include "uvm_svpp_macros.svh"
`else
  `include "uvm_macros.svh"
`endif

package ahb_env_pkg;
  import uvm_pkg::*;
  import ahb_agent_pkg::*;

  localparam string AHB_ENV_CFG_KEY = "ahb_env_config";

  `include "ahb_env_config.svh"
  `include "ahb_scoreboard.svh"
  `include "ahb_env.svh"

endpackage

`endif
