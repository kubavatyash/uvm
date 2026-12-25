//------------------------------------------------------------------------------
// File: tb/apb_seq/apb_base_seq.svh
// Description: Base APB4 sequence with reusable read/write helper tasks
//------------------------------------------------------------------------------
`ifndef APB_BASE_SEQ_SVH
`define APB_BASE_SEQ_SVH

class apb_base_seq extends uvm_sequence #(apb_seq_item);
  `uvm_object_utils(apb_base_seq)

  function new(string name = "apb_base_seq");
    super.new(name);
  endfunction

  virtual task do_write(
    bit [7:0]    addr,
    bit [31:0]   data,
    bit [3:0]    strb = 4'hF,
    bit [2:0]    prot = 3'b000,
    int unsigned idle = 1,
    bit          keep_psel = 1'b0
  );
    apb_seq_item tr;
    tr = apb_seq_item::type_id::create("wr_req");
    start_item(tr);
    tr.pwrite         = 1'b1;
    tr.paddr          = addr;
    tr.pwdata         = data;
    tr.pstrb          = strb;
    tr.pprot          = prot;
    tr.idle_cycles    = idle;
    tr.keep_psel_next = keep_psel;
    finish_item(tr);
  endtask

  virtual task do_read(
    input  bit [7:0]    addr,
    output bit [31:0]   rdata,
    output bit          slverr,
    input  bit [2:0]    prot = 3'b000,
    input  int unsigned idle = 1,
    input  bit          keep_psel = 1'b0
  );
    apb_seq_item tr;
    tr = apb_seq_item::type_id::create("rd_req");
    start_item(tr);
    tr.pwrite         = 1'b0;
    tr.paddr          = addr;
    tr.pwdata         = 32'h0000_0000;
    tr.pstrb          = 4'h0;
    tr.pprot          = prot;
    tr.idle_cycles    = idle;
    tr.keep_psel_next = keep_psel;
    finish_item(tr);
    rdata  = tr.prdata;
    slverr = tr.pslverr;
  endtask

endclass

`endif
