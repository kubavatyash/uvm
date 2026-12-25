//------------------------------------------------------------------------------
// File: tb/top/hvl_top.sv
// Description: UVM Cookbook Dual-Top HVL side (starts run_test)
//------------------------------------------------------------------------------
`timescale 1ns/1ps

module hvl_top;
  import uvm_pkg::*;

  initial begin
    // Ensure hdl_top registers ahb_vif at t=0 before build_phase runs
    #1ns;
    // Start UVM test (override with +UVM_TESTNAME=<test>)
    run_test("ahb_full_test");
  end

endmodule
