//------------------------------------------------------------------------------
// File: tb/apb_agent/apb_if.sv
// Description: AMBA APB4 Interface with Clocking Blocks, Modports,
//              and IEEE 1800 SVA Protocol Assertions (IHI 0024C)
//------------------------------------------------------------------------------
`timescale 1ns/1ps

interface apb_if #(
  parameter int ADDR_WIDTH = 8,
  parameter int DATA_WIDTH = 32
) (
  input logic pclk,
  input logic presetn
);
  // APB4 bus signals
  logic                    psel;
  logic                    penable;
  logic                    pwrite;
  logic [ADDR_WIDTH-1:0]   paddr;
  logic [DATA_WIDTH-1:0]   pwdata;
  logic [DATA_WIDTH/8-1:0] pstrb;
  logic [2:0]              pprot;
  logic [DATA_WIDTH-1:0]   prdata;
  logic                    pready;
  logic                    pslverr;

  // Auxiliary decoded protocol state signal for easy waveform review
  //   0 = IDLE, 1 = SETUP, 2 = ACCESS_WAIT, 3 = ACCESS_DONE, 4 = ACCESS_ERR
  logic [2:0]              apb_phase;

  always_comb begin
    if (!presetn || !psel) begin
      apb_phase = 3'd0; // IDLE
    end else if (!penable) begin
      apb_phase = 3'd1; // SETUP
    end else if (!pready) begin
      apb_phase = 3'd2; // ACCESS_WAIT
    end else if (pslverr) begin
      apb_phase = 3'd4; // ACCESS_ERR
    end else begin
      apb_phase = 3'd3; // ACCESS_DONE
    end
  end

  // Master driver clocking block (UVM Cookbook recommendation)
  clocking drv_cb @(posedge pclk);
    default input #1step output #1ns;
    output psel, penable, pwrite, paddr, pwdata, pstrb, pprot;
    input  prdata, pready, pslverr;
  endclocking

  // Passive monitor clocking block
  clocking mon_cb @(posedge pclk);
    default input #1step;
    input psel, penable, pwrite, paddr, pwdata, pstrb, pprot, prdata, pready, pslverr;
  endclocking

  modport master_mp (clocking drv_cb, input pclk, input presetn);
  modport monitor_mp (clocking mon_cb, input pclk, input presetn);
  modport dut_mp (
    input  pclk, presetn, psel, penable, pwrite, paddr, pwdata, pstrb, pprot,
    output prdata, pready, pslverr
  );

  //----------------------------------------------------------------------------
  // AMBA APB4 Protocol SVA Assertions
  //----------------------------------------------------------------------------
  // 1. PENABLE may only be asserted when PSEL is asserted
  property p_penable_implies_psel;
    @(posedge pclk) disable iff (!presetn)
    penable |-> psel;
  endproperty
  a_penable_implies_psel: assert property (p_penable_implies_psel)
    else $error("[APB4_SVA] PENABLE asserted without PSEL");

  // 2. SETUP phase must always transition to ACCESS phase on next cycle
  property p_setup_to_access;
    @(posedge pclk) disable iff (!presetn)
    (psel && !penable) |=> (psel && penable);
  endproperty
  a_setup_to_access: assert property (p_setup_to_access)
    else $error("[APB4_SVA] SETUP did not transition to ACCESS on next clock");

  // 3. Control signals must remain stable throughout wait states
  property p_access_hold_ctrl;
    @(posedge pclk) disable iff (!presetn)
    (psel && penable && !pready) |=>
      (psel && penable && $stable(paddr) && $stable(pwrite) && $stable(pprot));
  endproperty
  a_access_hold_ctrl: assert property (p_access_hold_ctrl)
    else $error("[APB4_SVA] APB4 control signals changed during wait state");

  // 4. Write data and byte strobes must remain stable throughout wait states
  property p_access_hold_wdata;
    @(posedge pclk) disable iff (!presetn)
    (psel && penable && pwrite && !pready) |=>
      ($stable(pwdata) && $stable(pstrb));
  endproperty
  a_access_hold_wdata: assert property (p_access_hold_wdata)
    else $error("[APB4_SVA] PWDATA/PSTRB changed during wait state");

  // 5. PSTRB must be all zero during read transfers (APB4 §3.1.2)
  property p_pstrb_zero_on_read;
    @(posedge pclk) disable iff (!presetn)
    (psel && !pwrite) |-> (pstrb == '0);
  endproperty
  a_pstrb_zero_on_read: assert property (p_pstrb_zero_on_read)
    else $error("[APB4_SVA] PSTRB non-zero during read transfer");

  // 6. PSLVERR may only assert when transfer completes (PSEL & PENABLE & PREADY)
  property p_pslverr_valid;
    @(posedge pclk) disable iff (!presetn)
    pslverr |-> (psel && penable && pready);
  endproperty
  a_pslverr_valid: assert property (p_pslverr_valid)
    else $error("[APB4_SVA] PSLVERR asserted outside completed ACCESS cycle");

  // 7. No X/Z on primary control signals when out of reset
  property p_no_x_ctrl;
    @(posedge pclk) disable iff (!presetn)
    !$isunknown({psel, penable, pwrite});
  endproperty
  a_no_x_ctrl: assert property (p_no_x_ctrl)
    else $error("[APB4_SVA] Unknown value detected on PSEL/PENABLE/PWRITE");

  // 8. No X/Z on address, prot, strobe during active transfer
  property p_no_x_addr;
    @(posedge pclk) disable iff (!presetn)
    psel |-> !$isunknown({paddr, pprot, pstrb});
  endproperty
  a_no_x_addr: assert property (p_no_x_addr)
    else $error("[APB4_SVA] Unknown value detected on PADDR/PPROT/PSTRB during PSEL");

  // 9. No X/Z on valid read data upon successful completion
  property p_no_x_prdata;
    @(posedge pclk) disable iff (!presetn)
    (psel && penable && pready && !pwrite && !pslverr) |-> !$isunknown(prdata);
  endproperty
  a_no_x_prdata: assert property (p_no_x_prdata)
    else $error("[APB4_SVA] Unknown value detected on PRDATA during valid read");

endinterface
