//------------------------------------------------------------------------------
// File: tb/apb_seq/apb_seq_pkg.sv
// Description: APB4 Sequence Package
//------------------------------------------------------------------------------
`ifndef APB_SEQ_PKG_SV
`define APB_SEQ_PKG_SV

`ifdef SVPP_COMPAT
  `include "uvm_svpp_macros.svh"
`else
  `include "uvm_macros.svh"
`endif

package apb_seq_pkg;
  import uvm_pkg::*;
  import apb_agent_pkg::*;

  `include "apb_base_seq.svh"
  `include "apb_directed_seq.svh"
  `include "apb_random_seq.svh"

endpackage

`endif
