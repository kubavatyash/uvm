//------------------------------------------------------------------------------
// File: tb/test/apb_test_pkg.sv
// Description: APB4 Test Package
//------------------------------------------------------------------------------
`ifndef APB_TEST_PKG_SV
`define APB_TEST_PKG_SV

`ifdef SVPP_COMPAT
  `include "uvm_svpp_macros.svh"
`else
  `include "uvm_macros.svh"
`endif

package apb_test_pkg;
  import uvm_pkg::*;
  import apb_agent_pkg::*;
  import apb_seq_pkg::*;
  import apb_env_pkg::*;

  `include "apb_base_test.svh"
  `include "apb_directed_test.svh"
  `include "apb_random_test.svh"
  `include "apb_full_test.svh"

endpackage

`endif
