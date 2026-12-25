//------------------------------------------------------------------------------
// File: tb/ahb_seq/ahb_base_seq.svh
// Description: Base AHB4 sequence with reusable single and burst helpers
//------------------------------------------------------------------------------
`ifndef AHB_BASE_SEQ_SVH
`define AHB_BASE_SEQ_SVH

class ahb_base_seq extends uvm_sequence #(ahb_seq_item);
  `uvm_object_utils(ahb_base_seq)

  function new(string name = "ahb_base_seq");
    super.new(name);
  endfunction

  virtual task do_write(
    input bit [31:0]   addr,
    input bit [31:0]   data,
    input bit [2:0]    size = HSIZE_WORD,
    input bit [3:0]    prot = 4'b0011,
    input bit          lock = 1'b0,
    input int unsigned idle = 1,
    input bit          keep_bus = 1'b0
  );
    ahb_seq_item tr;
    tr = ahb_seq_item::type_id::create("wr_single");
    start_item(tr);
    tr.hwrite        = 1'b1;
    tr.haddr         = addr;
    tr.hsize         = size;
    tr.hburst        = HBURST_SINGLE;
    tr.hprot         = prot;
    tr.hmastlock     = lock;
    tr.num_beats     = 1;
    tr.hwdata[0]     = data;
    tr.idle_cycles   = idle;
    tr.keep_bus_next = keep_bus;
    finish_item(tr);
  endtask

  virtual task do_read(
    input  bit [31:0]   addr,
    output bit [31:0]   rdata,
    output bit          err,
    input  bit [2:0]    size = HSIZE_WORD,
    input  bit [3:0]    prot = 4'b0011,
    input  bit          lock = 1'b0,
    input  int unsigned idle = 1,
    input  bit          keep_bus = 1'b0
  );
    ahb_seq_item tr;
    tr = ahb_seq_item::type_id::create("rd_single");
    start_item(tr);
    tr.hwrite        = 1'b0;
    tr.haddr         = addr;
    tr.hsize         = size;
    tr.hburst        = HBURST_SINGLE;
    tr.hprot         = prot;
    tr.hmastlock     = lock;
    tr.num_beats     = 1;
    tr.idle_cycles   = idle;
    tr.keep_bus_next = keep_bus;
    finish_item(tr);
    rdata = tr.hrdata[0];
    err   = tr.hresp[0];
  endtask

  virtual task do_burst_write(
    input bit [31:0]   start_addr,
    input bit [2:0]    burst,
    input bit [2:0]    size,
    input int unsigned beats,
    input bit [31:0]   seed_data,
    input bit [3:0]    prot = 4'b0011,
    input bit          lock = 1'b0,
    input int unsigned idle = 1,
    input int unsigned busy_b0 = 0,
    input int unsigned busy_b2 = 0
  );
    ahb_seq_item tr;
    tr = ahb_seq_item::type_id::create("wr_burst");
    start_item(tr);
    tr.hwrite      = 1'b1;
    tr.haddr       = start_addr;
    tr.hsize       = size;
    tr.hburst      = burst;
    tr.hprot       = prot;
    tr.hmastlock   = lock;
    tr.num_beats   = beats;
    tr.idle_cycles = idle;
    for (int unsigned i = 0; i < beats && i < 16; i++) begin
      tr.hwdata[i]          = seed_data + (i * 32'h0101_0011);
      tr.busy_after_beat[i] = 0;
    end
    if (beats > 1) tr.busy_after_beat[0] = busy_b0;
    if (beats > 3) tr.busy_after_beat[2] = busy_b2;
    finish_item(tr);
  endtask

  virtual task do_burst_read(
    input bit [31:0]   start_addr,
    input bit [2:0]    burst,
    input bit [2:0]    size,
    input int unsigned beats,
    input bit [3:0]    prot = 4'b0011,
    input bit          lock = 1'b0,
    input int unsigned idle = 1,
    input int unsigned busy_b1 = 0
  );
    ahb_seq_item tr;
    tr = ahb_seq_item::type_id::create("rd_burst");
    start_item(tr);
    tr.hwrite      = 1'b0;
    tr.haddr       = start_addr;
    tr.hsize       = size;
    tr.hburst      = burst;
    tr.hprot       = prot;
    tr.hmastlock   = lock;
    tr.num_beats   = beats;
    tr.idle_cycles = idle;
    for (int unsigned i = 0; i < 16; i++) begin
      tr.busy_after_beat[i] = 0;
    end
    if (beats > 2) tr.busy_after_beat[1] = busy_b1;
    finish_item(tr);
  endtask

endclass

`endif
