//------------------------------------------------------------------------------
// File: tb/apb_seq/apb_directed_seq.svh
// Description: Directed APB4 verification sequence covering reset values,
//              full writes, PSTRB byte-lane writes, wait states (0/1/2/3),
//              back-to-back transfers, PPROT privileges, and PSLVERR responses.
//------------------------------------------------------------------------------
`ifndef APB_DIRECTED_SEQ_SVH
`define APB_DIRECTED_SEQ_SVH

class apb_directed_seq extends apb_base_seq;
  `uvm_object_utils(apb_directed_seq)

  function new(string name = "apb_directed_seq");
    super.new(name);
  endfunction

  virtual task body();
    bit [31:0] rdata;
    bit        err;

    `uvm_info("APB_SEQ", "=== [1/6] Reset-value readback ===", UVM_LOW)
    do_read(8'h00, rdata, err, 3'b000, 1); // CTRL
    do_read(8'h04, rdata, err, 3'b000, 1); // STATUS
    do_read(8'h10, rdata, err, 3'b000, 1); // SCRATCH

    `uvm_info("APB_SEQ", "=== [2/6] Full-word write & readback ===", UVM_LOW)
    do_write(8'h08, 32'hDEAD_BEEF, 4'hF, 3'b000, 1); // DATA0
    do_write(8'h0C, 32'hCAFE_BABE, 4'hF, 3'b000, 1); // DATA1
    do_read(8'h08, rdata, err, 3'b000, 1);
    do_read(8'h0C, rdata, err, 3'b000, 1);

    `uvm_info("APB_SEQ", "=== [3/6] Byte-strobe (PSTRB) partial writes ===", UVM_LOW)
    do_write(8'h08, 32'h0000_00AA, 4'b0001, 3'b000, 1); // -> DEAD_BEAA
    do_write(8'h08, 32'h0055_0000, 4'b0100, 3'b000, 1); // -> DE55_BEAA
    do_write(8'h08, 32'hABCD_0000, 4'b1100, 3'b000, 1); // -> ABCD_BEAA
    do_read(8'h08, rdata, err, 3'b000, 1);

    `uvm_info("APB_SEQ", "=== [4/6] Wait-state (PREADY) stretching (1, 2, 3 wait cycles) ===", UVM_LOW)
    do_write(8'h00, 32'h0000_0005, 4'hF, 3'b000, 1); // wait_cfg = 1
    do_write(8'h18, 32'h1122_3344, 4'hF, 3'b000, 1); // CFG_A (1W)
    do_read(8'h18, rdata, err, 3'b000, 1);           // CFG_A (1W)

    do_write(8'h00, 32'h0000_0009, 4'hF, 3'b000, 1); // wait_cfg = 2
    do_write(8'h1C, 32'h5566_7788, 4'hF, 3'b000, 1); // CFG_B (2W)
    do_read(8'h1C, rdata, err, 3'b000, 1);           // CFG_B (2W)

    do_write(8'h00, 32'h0000_000D, 4'hF, 3'b000, 1); // wait_cfg = 3
    do_read(8'h10, rdata, err, 3'b000, 1);           // SCRATCH (3W)

    do_write(8'h00, 32'h0000_0001, 4'hF, 3'b000, 1); // restore wait_cfg = 0

    `uvm_info("APB_SEQ", "=== [5/6] Back-to-back transfers (zero IDLE cycles) ===", UVM_LOW)
    do_write(8'h18, 32'hA0A0_0101, 4'hF, 3'b000, 1, 1'b1);
    do_write(8'h1C, 32'hB0B0_0202, 4'hF, 3'b000, 0, 1'b1);
    do_read(8'h18, rdata, err, 3'b000, 0, 1'b1);
    do_read(8'h1C, rdata, err, 3'b000, 0, 1'b0);

    `uvm_info("APB_SEQ", "=== [6/6] PPROT privilege & PSLVERR negative checks ===", UVM_LOW)
    do_write(8'h14, 32'hBAD0_0000, 4'hF, 3'b000, 1); // unpriv WR SEC_KEY -> PSLVERR
    do_read(8'h14, rdata, err, 3'b000, 1);           // unpriv RD SEC_KEY -> PSLVERR
    do_write(8'h14, 32'h5EC0_CAFE, 4'hF, 3'b001, 1); // priv WR SEC_KEY   -> OK
    do_read(8'h14, rdata, err, 3'b001, 1);           // priv RD SEC_KEY   -> OK
    do_write(8'h04, 32'hFFFF_FFFF, 4'hF, 3'b000, 1); // WR RO STATUS      -> PSLVERR
    do_write(8'h09, 32'h1234_5678, 4'hF, 3'b000, 1); // unaligned WR      -> PSLVERR
    do_read(8'h12, rdata, err, 3'b000, 1);           // unaligned RD      -> PSLVERR
    do_write(8'h40, 32'h9999_8888, 4'hF, 3'b000, 1); // out-of-range WR   -> PSLVERR
    do_read(8'hFC, rdata, err, 3'b000, 1);           // out-of-range RD   -> PSLVERR
    do_read(8'h04, rdata, err, 3'b000, 1);           // final STATUS check
  endtask

endclass

`endif
