//------------------------------------------------------------------------------
// File: tb/ahb_agent/ahb_agent_pkg.sv
// Description: AHB4 Agent Package (UVM Cookbook packaging convention)
//------------------------------------------------------------------------------
`ifndef AHB_AGENT_PKG_SV
`define AHB_AGENT_PKG_SV

`ifdef SVPP_COMPAT
  `include "uvm_svpp_macros.svh"
`else
  `include "uvm_macros.svh"
`endif

package ahb_agent_pkg;
  import uvm_pkg::*;

  localparam string AHB_AGENT_CFG_KEY = "ahb_agent_config";
  localparam string AHB_VIF_KEY       = "ahb_vif";

  // HTRANS encodings (AMBA AHB)
  localparam logic [1:0] HTRANS_IDLE   = 2'b00;
  localparam logic [1:0] HTRANS_BUSY   = 2'b01;
  localparam logic [1:0] HTRANS_NONSEQ = 2'b10;
  localparam logic [1:0] HTRANS_SEQ    = 2'b11;

  // HSIZE encodings
  localparam logic [2:0] HSIZE_BYTE = 3'b000;
  localparam logic [2:0] HSIZE_HALF = 3'b001;
  localparam logic [2:0] HSIZE_WORD = 3'b010;

  // HBURST encodings
  localparam logic [2:0] HBURST_SINGLE = 3'b000;
  localparam logic [2:0] HBURST_INCR   = 3'b001;
  localparam logic [2:0] HBURST_WRAP4  = 3'b010;
  localparam logic [2:0] HBURST_INCR4  = 3'b011;
  localparam logic [2:0] HBURST_WRAP8  = 3'b100;
  localparam logic [2:0] HBURST_INCR8  = 3'b101;
  localparam logic [2:0] HBURST_WRAP16 = 3'b110;
  localparam logic [2:0] HBURST_INCR16 = 3'b111;

  function automatic int unsigned ahb_burst_len(input logic [2:0] burst);
    case (burst)
      HBURST_SINGLE: return 1;
      HBURST_WRAP4:  return 4;
      HBURST_INCR4:  return 4;
      HBURST_WRAP8:  return 8;
      HBURST_INCR8:  return 8;
      HBURST_WRAP16: return 16;
      HBURST_INCR16: return 16;
      default:       return 1; // INCR (caller overrides num_beats)
    endcase
  endfunction : ahb_burst_len

  function automatic logic [31:0] ahb_calc_next_addr(
    input logic [31:0] cur_addr,
    input logic [2:0]  hsize,
    input logic [2:0]  hburst
  );
    logic [31:0] step;
    logic [31:0] wrap_bytes;
    logic [31:0] wrap_mask;
    step = 32'd1 << hsize;
    case (hburst)
      HBURST_WRAP4:  wrap_bytes = step << 2;
      HBURST_WRAP8:  wrap_bytes = step << 3;
      HBURST_WRAP16: wrap_bytes = step << 4;
      default:       wrap_bytes = 32'd0;
    endcase
    if (wrap_bytes != 32'd0) begin
      wrap_mask = wrap_bytes - 32'd1;
      return (cur_addr & ~wrap_mask) | ((cur_addr + step) & wrap_mask);
    end else begin
      return cur_addr + step;
    end
  endfunction : ahb_calc_next_addr

  `include "ahb_seq_item.svh"
  `include "ahb_agent_config.svh"
  `include "ahb_sequencer.svh"
  `include "ahb_driver.svh"
  `include "ahb_monitor.svh"
  `include "ahb_coverage_monitor.svh"
  `include "ahb_agent.svh"

endpackage

`endif
