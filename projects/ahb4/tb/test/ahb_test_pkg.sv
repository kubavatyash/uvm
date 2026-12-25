//------------------------------------------------------------------------------
// File: tb/test/ahb_test_pkg.sv
// Description: AHB4 Test Package
//------------------------------------------------------------------------------
`ifndef AHB_TEST_PKG_SV
`define AHB_TEST_PKG_SV

`ifdef SVPP_COMPAT
  `include "uvm_svpp_macros.svh"
`else
  `include "uvm_macros.svh"
`endif

package ahb_test_pkg;
  import uvm_pkg::*;
  import ahb_agent_pkg::*;
  import ahb_seq_pkg::*;
  import ahb_env_pkg::*;

  `include "ahb_base_test.svh"
  `include "ahb_directed_test.svh"
  `include "ahb_random_test.svh"
  `include "ahb_full_test.svh"

endpackage

`endif
