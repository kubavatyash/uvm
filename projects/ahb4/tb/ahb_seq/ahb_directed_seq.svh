//------------------------------------------------------------------------------
// File: tb/ahb_seq/ahb_directed_seq.svh
// Description: Directed AHB4 verification sequence covering reset readback,
//              BYTE/HALFWORD/WORD transfers, locked access, zero-gap pipelined
//              RAW hazards, INCR/INCR4/8/16, WRAP4/8/16, BUSY mid-burst cycles,
//              1/2/3 wait states, HPROT[1] privilege, 2-cycle ERROR responses,
//              and mid-burst ERROR abort recovery.
//------------------------------------------------------------------------------
`ifndef AHB_DIRECTED_SEQ_SVH
`define AHB_DIRECTED_SEQ_SVH

class ahb_directed_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_directed_seq)

  function new(string name = "ahb_directed_seq");
    super.new(name);
  endfunction

  virtual task body();
    bit [31:0] rdata;
    bit        err;

    `uvm_info("AHB_SEQ", "=== [1/8] Reset-value readback ===", UVM_LOW)
    do_read(32'h0000_0000, rdata, err, HSIZE_WORD, 4'b0011, 1'b0, 1); // CTRL
    do_read(32'h0000_0004, rdata, err, HSIZE_WORD, 4'b0011, 1'b0, 1); // STATUS
    do_read(32'h0000_0010, rdata, err, HSIZE_WORD, 4'b0011, 1'b0, 1); // SCRATCH

    `uvm_info("AHB_SEQ", "=== [2/8] WORD, HALFWORD, BYTE lane accesses & HMASTLOCK ===", UVM_LOW)
    do_write(32'h0000_0008, 32'hDEAD_BEEF, HSIZE_WORD, 4'b0011, 1'b0, 1);
    do_write(32'h0000_000C, 32'hCAFE_BABE, HSIZE_WORD, 4'b0011, 1'b0, 1);
    do_write(32'h0000_0008, 32'h0000_00AA, HSIZE_BYTE, 4'b0011, 1'b0, 1); // lane 0 -> DEAD_BEAA
    do_write(32'h0000_0009, 32'h0000_5500, HSIZE_BYTE, 4'b0011, 1'b0, 1); // lane 1 -> DEAD_55AA
    do_write(32'h0000_000A, 32'h00CC_0000, HSIZE_BYTE, 4'b0011, 1'b0, 1); // lane 2 -> DECC_55AA
    do_write(32'h0000_000B, 32'h7700_0000, HSIZE_BYTE, 4'b0011, 1'b0, 1); // lane 3 -> 77CC_55AA
    do_read(32'h0000_0008, rdata, err, HSIZE_WORD, 4'b0011, 1'b0, 1);
    do_write(32'h0000_0008, 32'h0000_1234, HSIZE_HALF, 4'b0011, 1'b0, 1); // low  -> 77CC_1234
    do_write(32'h0000_000A, 32'hABCD_0000, HSIZE_HALF, 4'b0011, 1'b0, 1); // high -> ABCD_1234
    do_read(32'h0000_0008, rdata, err, HSIZE_HALF, 4'b0011, 1'b0, 1);
    do_read(32'h0000_000C, rdata, err, HSIZE_BYTE, 4'b0011, 1'b0, 1);
    // Locked read-modify-write sequence (HMASTLOCK=1)
    do_read(32'h0000_0018, rdata, err, HSIZE_WORD, 4'b0011, 1'b1, 1);
    do_write(32'h0000_0018, 32'h10C4_ED01, HSIZE_WORD, 4'b0011, 1'b1, 0);

    `uvm_info("AHB_SEQ", "=== [3/8] Zero-gap pipelined back-to-back RAW & STATUS forwarding ===", UVM_LOW)
    do_write(32'h0000_0018, 32'hA5A5_1234, HSIZE_WORD, 4'b0011, 1'b0, 1, 1'b1);
    do_read(32'h0000_0018, rdata, err,     HSIZE_WORD, 4'b0011, 1'b0, 0, 1'b0);
    do_write(32'h0000_001C, 32'h5A5A_5678, HSIZE_WORD, 4'b0011, 1'b0, 0, 1'b1);
    do_write(32'h0000_001C, 32'hF0F0_2468, HSIZE_WORD, 4'b0011, 1'b0, 0, 1'b1);
    do_read(32'h0000_0004, rdata, err,     HSIZE_WORD, 4'b0011, 1'b0, 0, 1'b0); // STATUS forward

    `uvm_info("AHB_SEQ", "=== [4/8] Incrementing bursts (INCR4, INCR8, INCR16, INCR) ===", UVM_LOW)
    do_burst_write(32'h0000_0020, HBURST_INCR4,  HSIZE_WORD, 4,  32'h1000_0000);
    do_burst_read (32'h0000_0020, HBURST_INCR4,  HSIZE_WORD, 4);
    do_burst_write(32'h0000_0040, HBURST_INCR8,  HSIZE_WORD, 8,  32'h2000_0000);
    do_burst_read (32'h0000_0040, HBURST_INCR8,  HSIZE_WORD, 8);
    do_burst_write(32'h0000_0080, HBURST_INCR16, HSIZE_WORD, 16, 32'h3000_0000);
    do_burst_read (32'h0000_0080, HBURST_INCR16, HSIZE_WORD, 16);
    do_burst_write(32'h0000_00C0, HBURST_INCR,   HSIZE_WORD, 3,  32'h4000_0000);
    do_burst_read (32'h0000_00C0, HBURST_INCR,   HSIZE_WORD, 3);

    `uvm_info("AHB_SEQ", "=== [5/8] Wrapping bursts (WRAP4, WRAP8, WRAP16) ===", UVM_LOW)
    do_burst_write(32'h0000_0028, HBURST_WRAP4,  HSIZE_WORD, 4,  32'hA000_0010); // 28,2C,20,24
    do_burst_read (32'h0000_0020, HBURST_INCR4,  HSIZE_WORD, 4);
    do_burst_write(32'h0000_0058, HBURST_WRAP8,  HSIZE_WORD, 8,  32'hB000_0020); // 58..5C,40..54
    do_burst_read (32'h0000_0058, HBURST_WRAP8,  HSIZE_WORD, 8);
    do_burst_write(32'h0000_00B0, HBURST_WRAP16, HSIZE_WORD, 16, 32'hC000_0030); // B0..BC,80..AC
    do_burst_read (32'h0000_00B0, HBURST_WRAP16, HSIZE_WORD, 16);
    // Sub-word halfword WRAP4 on 8-byte boundary (D6 -> D0 -> D2 -> D4)
    do_burst_write(32'h0000_00D6, HBURST_WRAP4,  HSIZE_HALF, 4,  32'h55AA_1122);
    do_burst_read (32'h0000_00D0, HBURST_INCR,   HSIZE_WORD, 2);

    `uvm_info("AHB_SEQ", "=== [6/8] Mid-burst HTRANS=BUSY cycle insertion ===", UVM_LOW)
    do_burst_write(32'h0000_00E0, HBURST_INCR4, HSIZE_WORD, 4, 32'hD000_0001, 4'b0011, 1'b0, 1, 1, 2);
    do_burst_read (32'h0000_00E0, HBURST_INCR4, HSIZE_WORD, 4, 4'b0011, 1'b0, 1, 1);

    `uvm_info("AHB_SEQ", "=== [7/8] Wait-state (HREADYOUT=0) stretching (1, 2, 3 wait cycles) ===", UVM_LOW)
    do_write(32'h0000_0000, 32'h0000_0005, HSIZE_WORD, 4'b0011, 1'b0, 1); // wait_cfg = 1
    do_burst_write(32'h0000_0020, HBURST_INCR4, HSIZE_WORD, 4, 32'hE100_0000);
    do_burst_read (32'h0000_0020, HBURST_INCR4, HSIZE_WORD, 4);

    do_write(32'h0000_0000, 32'h0000_0009, HSIZE_WORD, 4'b0011, 1'b0, 1); // wait_cfg = 2
    do_write(32'h0000_0018, 32'h5566_7788, HSIZE_WORD, 4'b0011, 1'b0, 1);
    do_read (32'h0000_0018, rdata, err,    HSIZE_WORD, 4'b0011, 1'b0, 1);

    do_write(32'h0000_0000, 32'h0000_000D, HSIZE_WORD, 4'b0011, 1'b0, 1); // wait_cfg = 3
    do_read (32'h0000_0010, rdata, err,    HSIZE_WORD, 4'b0011, 1'b0, 1);

    do_write(32'h0000_0000, 32'h0000_0001, HSIZE_WORD, 4'b0011, 1'b0, 1); // restore wait_cfg = 0

    `uvm_info("AHB_SEQ", "=== [8/8] HPROT[1] privilege & 2-cycle HRESP=ERROR negative checks ===", UVM_LOW)
    do_write(32'h0000_0014, 32'hBAD0_0000, HSIZE_WORD, 4'b0001, 1'b0, 1); // user WR SEC_KEY -> ERR
    do_read (32'h0000_0014, rdata, err,    HSIZE_WORD, 4'b0001, 1'b0, 1); // user RD SEC_KEY -> ERR
    do_write(32'h0000_0014, 32'h5EC0_CAFE, HSIZE_WORD, 4'b0011, 1'b0, 1); // priv WR SEC_KEY -> OK
    do_read (32'h0000_0014, rdata, err,    HSIZE_WORD, 4'b0011, 1'b0, 1); // priv RD SEC_KEY -> OK
    do_write(32'h0000_0004, 32'hFFFF_FFFF, HSIZE_WORD, 4'b0011, 1'b0, 1); // WR RO STATUS    -> ERR
    do_write(32'h0000_0009, 32'h1234_5678, HSIZE_WORD, 4'b0011, 1'b0, 1); // unaligned WORD  -> ERR
    do_read (32'h0000_0011, rdata, err,    HSIZE_HALF, 4'b0011, 1'b0, 1); // unaligned HALF  -> ERR
    do_read (32'h0000_0020, rdata, err,    3'b011,     4'b0011, 1'b0, 1); // unsupported sz  -> ERR
    do_write(32'h0000_0100, 32'h9999_8888, HSIZE_WORD, 4'b0011, 1'b0, 1); // OOB WR          -> ERR
    do_read (32'h0000_0200, rdata, err,    HSIZE_WORD, 4'b0011, 1'b0, 1); // OOB RD          -> ERR
    // Mid-burst error abort: beat 0 @ 0xFC OK, beat 1 @ 0x100 OOB -> 2-cycle ERROR aborts burst
    do_burst_write(32'h0000_00FC, HBURST_INCR4, HSIZE_WORD, 4, 32'hAB07_0000);
    do_read (32'h0000_0004, rdata, err,    HSIZE_WORD, 4'b0011, 1'b0, 1); // final STATUS check
  endtask

endclass

`endif
