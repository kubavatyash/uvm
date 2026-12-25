//------------------------------------------------------------------------------
// File: tb/ahb_agent/ahb_if.sv
// Description: AMBA AHB Interface with Clocking Blocks, Modports,
//              Waveform-Review Decode Signals, and 12 IEEE 1800 SVA Assertions
//              (AMBA 3 AHB-Lite IHI 0033A / AMBA 5 AHB IHI 0033C core subset)
//------------------------------------------------------------------------------
`timescale 1ns/1ps

interface ahb_if #(
  parameter int ADDR_WIDTH = 32,
  parameter int DATA_WIDTH = 32
) (
  input logic hclk,
  input logic hresetn
);
  // AHB bus signals
  logic                  hsel;
  logic [ADDR_WIDTH-1:0] haddr;
  logic [1:0]            htrans;
  logic                  hwrite;
  logic [2:0]            hsize;
  logic [2:0]            hburst;
  logic [3:0]            hprot;
  logic                  hmastlock;
  logic [DATA_WIDTH-1:0] hwdata;
  logic                  hready;
  logic                  hreadyout;
  logic                  hresp;
  logic [DATA_WIDTH-1:0] hrdata;

  // Auxiliary decoded protocol state signals for easy waveform review
  //   ahb_addr_phase: 0=IDLE, 1=BUSY, 2=NONSEQ, 3=SEQ
  //   ahb_data_state: 0=DATA_IDLE, 1=DATA_WAIT, 2=DATA_OKAY, 3=DATA_ERR_C1, 4=DATA_ERR_C2
  logic [1:0] ahb_addr_phase;
  logic [2:0] ahb_data_state;

  // Internal pipeline trackers for SVA assertions
  logic       dp_valid;
  logic       dp_write;
  logic [1:0] prev_htrans;

  always_ff @(posedge hclk or negedge hresetn) begin
    if (!hresetn) begin
      dp_valid    <= 1'b0;
      dp_write    <= 1'b0;
      prev_htrans <= 2'b00;
    end else if (hready) begin
      dp_valid    <= hsel && htrans[1];
      dp_write    <= hsel && htrans[1] && hwrite;
      prev_htrans <= hsel ? htrans : 2'b00;
    end
  end

  always_comb begin
    if (!hresetn || !hsel) begin
      ahb_addr_phase = 2'd0; // IDLE
    end else begin
      ahb_addr_phase = htrans;
    end

    if (!hresetn || !dp_valid) begin
      ahb_data_state = 3'd0; // DATA_IDLE
    end else if (hresp && !hready) begin
      ahb_data_state = 3'd3; // DATA_ERR_C1
    end else if (hresp && hready) begin
      ahb_data_state = 3'd4; // DATA_ERR_C2
    end else if (!hready) begin
      ahb_data_state = 3'd1; // DATA_WAIT
    end else begin
      ahb_data_state = 3'd2; // DATA_OKAY
    end
  end

  // Manager driver clocking block (UVM Cookbook recommendation)
  clocking drv_cb @(posedge hclk);
    default input #1step output #1ns;
    output hsel, haddr, htrans, hwrite, hsize, hburst, hprot, hmastlock, hwdata;
    input  hrdata, hready, hreadyout, hresp;
  endclocking

  // Passive monitor clocking block
  clocking mon_cb @(posedge hclk);
    default input #1step;
    input hsel, haddr, htrans, hwrite, hsize, hburst, hprot, hmastlock, hwdata;
    input hrdata, hready, hreadyout, hresp;
  endclocking

  modport master_mp  (clocking drv_cb, input hclk, input hresetn);
  modport monitor_mp (clocking mon_cb, input hclk, input hresetn);
  modport dut_mp (
    input  hclk, hresetn, hsel, haddr, htrans, hwrite, hsize, hburst,
           hprot, hmastlock, hwdata, hready,
    output hrdata, hreadyout, hresp
  );

  //----------------------------------------------------------------------------
  // AMBA AHB Protocol SVA Assertions
  //----------------------------------------------------------------------------
  // 1. Address/control signals must remain stable during wait states (OKAY)
  property p_hold_ctrl_on_wait;
    @(posedge hclk) disable iff (!hresetn)
    (hsel && htrans[1] && !hready && !hresp) |=>
      (hsel && htrans == $past(htrans) && haddr == $past(haddr) &&
       hwrite == $past(hwrite) && hsize == $past(hsize) &&
       hburst == $past(hburst) && hprot == $past(hprot) &&
       hmastlock == $past(hmastlock));
  endproperty
  a_hold_ctrl_on_wait: assert property (p_hold_ctrl_on_wait)
    else $error("[AHB4_SVA] Address/control changed while HREADY=0 and HRESP=OKAY");

  // 2. Write data must remain stable during write wait states (OKAY)
  property p_hold_hwdata_on_wait;
    @(posedge hclk) disable iff (!hresetn)
    (dp_valid && dp_write && !hready && !hresp) |=>
      (hwdata == $past(hwdata));
  endproperty
  a_hold_hwdata_on_wait: assert property (p_hold_hwdata_on_wait)
    else $error("[AHB4_SVA] HWDATA changed while HREADY=0 and HRESP=OKAY");

  // 3. First cycle of ERROR response must drive HREADY low
  property p_err_starts_low_hready;
    @(posedge hclk) disable iff (!hresetn)
    $rose(hresp) |-> !hready;
  endproperty
  a_err_starts_low_hready: assert property (p_err_starts_low_hready)
    else $error("[AHB4_SVA] HRESP=ERROR did not begin with HREADY=0 (cycle 1)");

  // 4. ERROR cycle 1 (HRESP=1, HREADY=0) must transition to cycle 2 (HRESP=1, HREADY=1)
  property p_err_two_cycle;
    @(posedge hclk) disable iff (!hresetn)
    (hresp && !hready) |=> (hresp && hready);
  endproperty
  a_err_two_cycle: assert property (p_err_two_cycle)
    else $error("[AHB4_SVA] 2-cycle ERROR response did not complete with HRESP=1, HREADY=1");

  // 5. SEQ cannot immediately follow IDLE
  property p_no_seq_after_idle;
    @(posedge hclk) disable iff (!hresetn)
    (prev_htrans == 2'b00 && hsel) |-> (htrans != 2'b11);
  endproperty
  a_no_seq_after_idle: assert property (p_no_seq_after_idle)
    else $error("[AHB4_SVA] HTRANS=SEQ immediately followed IDLE");

  // 6. BUSY cannot immediately follow IDLE
  property p_no_busy_after_idle;
    @(posedge hclk) disable iff (!hresetn)
    (prev_htrans == 2'b00 && hsel) |-> (htrans != 2'b01);
  endproperty
  a_no_busy_after_idle: assert property (p_no_busy_after_idle)
    else $error("[AHB4_SVA] HTRANS=BUSY immediately followed IDLE");

  // 7. SINGLE burst cannot emit SEQ
  property p_single_no_seq;
    @(posedge hclk) disable iff (!hresetn)
    (hsel && hburst == 3'b000) |-> (htrans != 2'b11);
  endproperty
  a_single_no_seq: assert property (p_single_no_seq)
    else $error("[AHB4_SVA] HTRANS=SEQ issued with HBURST=SINGLE");

  // 8. SINGLE burst cannot emit BUSY
  property p_single_no_busy;
    @(posedge hclk) disable iff (!hresetn)
    (hsel && hburst == 3'b000) |-> (htrans != 2'b01);
  endproperty
  a_single_no_busy: assert property (p_single_no_busy)
    else $error("[AHB4_SVA] HTRANS=BUSY issued with HBURST=SINGLE");

  // 9. No X/Z on primary control and response signals
  property p_no_x_ctrl;
    @(posedge hclk) disable iff (!hresetn)
    !$isunknown({hsel, htrans, hwrite, hready, hreadyout, hresp});
  endproperty
  a_no_x_ctrl: assert property (p_no_x_ctrl)
    else $error("[AHB4_SVA] Unknown value on HSEL/HTRANS/HWRITE/HREADY/HREADYOUT/HRESP");

  // 10. No X/Z on address-phase qualifiers during active transfer
  property p_no_x_addr;
    @(posedge hclk) disable iff (!hresetn)
    (hsel && htrans[1]) |-> !$isunknown({haddr, hsize, hburst, hprot, hmastlock});
  endproperty
  a_no_x_addr: assert property (p_no_x_addr)
    else $error("[AHB4_SVA] Unknown value on HADDR/HSIZE/HBURST/HPROT/HMASTLOCK");

  // 11. No X/Z on HWDATA during active write data phase
  property p_no_x_hwdata;
    @(posedge hclk) disable iff (!hresetn)
    (dp_valid && dp_write) |-> !$isunknown(hwdata);
  endproperty
  a_no_x_hwdata: assert property (p_no_x_hwdata)
    else $error("[AHB4_SVA] Unknown value on HWDATA during write data phase");

  // 12. No X/Z on HRDATA during valid read completion
  property p_no_x_hrdata;
    @(posedge hclk) disable iff (!hresetn)
    (dp_valid && !dp_write && hready && !hresp) |-> !$isunknown(hrdata);
  endproperty
  a_no_x_hrdata: assert property (p_no_x_hrdata)
    else $error("[AHB4_SVA] Unknown value on HRDATA during valid read completion");

endinterface
