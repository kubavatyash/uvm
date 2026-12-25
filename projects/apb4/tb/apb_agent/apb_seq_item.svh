//------------------------------------------------------------------------------
// File: tb/apb_agent/apb_seq_item.svh
// Description: APB4 Sequence Item (UVM Cookbook style)
//------------------------------------------------------------------------------
`ifndef APB_SEQ_ITEM_SVH
`define APB_SEQ_ITEM_SVH

class apb_seq_item extends uvm_sequence_item;

`ifdef SVPP_COMPAT
  bit        pwrite;
  bit [7:0]  paddr;
  bit [31:0] pwdata;
  bit [3:0]  pstrb;
  bit [2:0]  pprot;
  int unsigned idle_cycles;
`else
  rand bit        pwrite;
  rand bit [7:0]  paddr;
  rand bit [31:0] pwdata;
  rand bit [3:0]  pstrb;
  rand bit [2:0]  pprot;
  rand int unsigned idle_cycles;

  constraint c_default_align {
    paddr[1:0] == 2'b00;
    paddr <= 8'h1C;
  }
  constraint c_pstrb_read {
    if (!pwrite) pstrb == 4'h0;
    else         pstrb != 4'h0;
  }
  constraint c_idle_range {
    idle_cycles inside {[0:3]};
  }
  constraint c_pprot_default {
    pprot inside {3'b000, 3'b001};
  }
  constraint c_pwdata_read_zero {
    if (!pwrite) pwdata == 32'h0000_0000;
  }
`endif

  // Response / observed fields
  bit [31:0] prdata;
  bit        pslverr;
  int        wait_cycles;
  bit        keep_psel_next; // Optional hint for back-to-back burst transfers
  time       txn_start_time;
  time       txn_end_time;

  `uvm_object_utils_begin(apb_seq_item)
    `uvm_field_int(pwrite,      UVM_ALL_ON)
    `uvm_field_int(paddr,       UVM_ALL_ON)
    `uvm_field_int(pwdata,      UVM_ALL_ON)
    `uvm_field_int(pstrb,       UVM_ALL_ON)
    `uvm_field_int(pprot,       UVM_ALL_ON)
    `uvm_field_int(prdata,      UVM_ALL_ON)
    `uvm_field_int(pslverr,     UVM_ALL_ON)
    `uvm_field_int(wait_cycles, UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "apb_seq_item");
    super.new(name);
    pwrite         = 1'b0;
    paddr          = 8'h00;
    pwdata         = 32'h0000_0000;
    pstrb          = 4'h0;
    pprot          = 3'b000;
    idle_cycles    = 1;
    prdata         = 32'h0000_0000;
    pslverr        = 1'b0;
    wait_cycles    = 0;
    keep_psel_next = 1'b0;
    txn_start_time = 0;
    txn_end_time   = 0;
  endfunction

  virtual function void do_copy(uvm_object rhs);
    apb_seq_item rhs_;
    if (!$cast(rhs_, rhs)) begin
      `uvm_fatal("CAST", "apb_seq_item::do_copy cast failed")
    end
    super.do_copy(rhs);
    this.pwrite         = rhs_.pwrite;
    this.paddr          = rhs_.paddr;
    this.pwdata         = rhs_.pwdata;
    this.pstrb          = rhs_.pstrb;
    this.pprot          = rhs_.pprot;
    this.idle_cycles    = rhs_.idle_cycles;
    this.prdata         = rhs_.prdata;
    this.pslverr        = rhs_.pslverr;
    this.wait_cycles    = rhs_.wait_cycles;
    this.keep_psel_next = rhs_.keep_psel_next;
    this.txn_start_time = rhs_.txn_start_time;
    this.txn_end_time   = rhs_.txn_end_time;
  endfunction

  virtual function string convert2string();
    return $sformatf("%s addr=0x%02h wdata=0x%08h strb=0x%01h prot=%03b -> rdata=0x%08h slverr=%0b waits=%0d",
      pwrite ? "WR" : "RD", paddr, pwdata, pstrb, pprot, prdata, pslverr, wait_cycles);
  endfunction

endclass

`endif
