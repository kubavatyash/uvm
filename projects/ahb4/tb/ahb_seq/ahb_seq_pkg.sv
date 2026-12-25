//------------------------------------------------------------------------------
// File: tb/ahb_seq/ahb_seq_pkg.sv
// Description: AHB4 Sequence Package
//------------------------------------------------------------------------------
`ifndef AHB_SEQ_PKG_SV
`define AHB_SEQ_PKG_SV

`ifdef SVPP_COMPAT
  `include "uvm_svpp_macros.svh"
`else
  `include "uvm_macros.svh"
`endif

package ahb_seq_pkg;
  import uvm_pkg::*;
  import ahb_agent_pkg::*;

  `include "ahb_base_seq.svh"
  `include "ahb_directed_seq.svh"
  `include "ahb_random_seq.svh"

endpackage

`endif
