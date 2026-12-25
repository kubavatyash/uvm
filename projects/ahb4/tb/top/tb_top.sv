//------------------------------------------------------------------------------
// File: tb/top/tb_top.sv
// Description: Combined wrapper instantiating UVM Cookbook dual tops
//              (hdl_top and hvl_top) under a single simulation root.
//------------------------------------------------------------------------------
`timescale 1ns/1ps

module tb_top;
  hdl_top u_hdl();
  hvl_top u_hvl();
endmodule
