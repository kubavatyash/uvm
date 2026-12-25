//------------------------------------------------------------------------------
// File: tb/top/hdl_top.sv
// Description: UVM Cookbook Dual-Top HDL side (clock, reset, interface, DUT)
//------------------------------------------------------------------------------
`timescale 1ns/1ps

module hdl_top;
  logic pclk;
  logic presetn;

  // 100 MHz APB clock (10 ns period)
  initial pclk = 1'b0;
  always #5 pclk = ~pclk;

  // Active-low synchronous/asynchronous reset held for 2.5 clock cycles
  initial begin
    presetn = 1'b0;
    #25;
    presetn = 1'b1;
  end

  // APB4 Interface (with clocking blocks & SVA protocol assertions)
  apb_if #(
    .ADDR_WIDTH(8),
    .DATA_WIDTH(32)
  ) apb_if_inst (
    .pclk    (pclk),
    .presetn (presetn)
  );

  // UVM Cookbook pattern: hdl_top registers the virtual interface so hvl_top
  // has zero cross-module references into HDL hierarchy.
  initial begin
    uvm_pkg::uvm_config_db #(virtual apb_if)::set(null, "uvm_test_top", apb_agent_pkg::APB_VIF_KEY, apb_if_inst);
  end

  // APB4 Subordinate DUT
  apb4_slave_dut #(
    .ADDR_WIDTH(8),
    .DATA_WIDTH(32)
  ) dut (
    .pclk    (pclk),
    .presetn (presetn),
    .psel    (apb_if_inst.psel),
    .penable (apb_if_inst.penable),
    .pwrite  (apb_if_inst.pwrite),
    .paddr   (apb_if_inst.paddr),
    .pwdata  (apb_if_inst.pwdata),
    .pstrb   (apb_if_inst.pstrb),
    .pprot   (apb_if_inst.pprot),
    .prdata  (apb_if_inst.prdata),
    .pready  (apb_if_inst.pready),
    .pslverr (apb_if_inst.pslverr)
  );

`ifdef DUMP_VCD
  initial begin
    $dumpfile("sim/apb4_tb.vcd");
    $dumpvars(0, hdl_top);
  end
`endif

endmodule
