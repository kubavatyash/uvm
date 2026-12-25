//------------------------------------------------------------------------------
// File: tb/top/hdl_top.sv
// Description: UVM Cookbook Dual-Top HDL side (clock, reset, interface, DUT)
//------------------------------------------------------------------------------
`timescale 1ns/1ps

module hdl_top;
  logic hclk;
  logic hresetn;

  // 100 MHz AHB clock (10 ns period)
  initial hclk = 1'b0;
  always #5 hclk = ~hclk;

  // Active-low reset held for 2.5 clock cycles
  initial begin
    hresetn = 1'b0;
    #25;
    hresetn = 1'b1;
  end

  // AHB4 Interface (with clocking blocks, decode signals & 12 SVA assertions)
  ahb_if #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) ahb_if_inst (
    .hclk    (hclk),
    .hresetn (hresetn)
  );

  // Single-subordinate interconnect: HREADY feeds directly back from HREADYOUT
  assign ahb_if_inst.hready = ahb_if_inst.hreadyout;

  // UVM Cookbook pattern: hdl_top registers the virtual interface so hvl_top
  // has zero cross-module references into HDL hierarchy.
  initial begin
    uvm_pkg::uvm_config_db #(virtual ahb_if)::set(null, "uvm_test_top", ahb_agent_pkg::AHB_VIF_KEY, ahb_if_inst);
  end

  // AHB4 Subordinate DUT
  ahb4_slave_dut #(
    .ADDR_WIDTH(32),
    .DATA_WIDTH(32)
  ) dut (
    .hclk      (hclk),
    .hresetn   (hresetn),
    .hsel      (ahb_if_inst.hsel),
    .haddr     (ahb_if_inst.haddr),
    .htrans    (ahb_if_inst.htrans),
    .hwrite    (ahb_if_inst.hwrite),
    .hsize     (ahb_if_inst.hsize),
    .hburst    (ahb_if_inst.hburst),
    .hprot     (ahb_if_inst.hprot),
    .hmastlock (ahb_if_inst.hmastlock),
    .hwdata    (ahb_if_inst.hwdata),
    .hready    (ahb_if_inst.hready),
    .hrdata    (ahb_if_inst.hrdata),
    .hreadyout (ahb_if_inst.hreadyout),
    .hresp     (ahb_if_inst.hresp)
  );

`ifdef DUMP_VCD
  initial begin
    $dumpfile("sim/ahb4_tb.vcd");
    $dumpvars(0, hdl_top);
  end
`endif

endmodule
