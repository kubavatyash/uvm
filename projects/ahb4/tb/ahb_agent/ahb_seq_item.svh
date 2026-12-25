//------------------------------------------------------------------------------
// File: tb/ahb_agent/ahb_seq_item.svh
// Description: AHB4 Sequence Item (supports single & up to 16-beat bursts)
//              Driver accepts burst items; monitor publishes 1-beat items.
//------------------------------------------------------------------------------
`ifndef AHB_SEQ_ITEM_SVH
`define AHB_SEQ_ITEM_SVH

class ahb_seq_item extends uvm_sequence_item;

`ifdef SVPP_COMPAT
  bit          hwrite;
  bit [31:0]   haddr;
  bit [2:0]    hsize;
  bit [2:0]    hburst;
  bit [3:0]    hprot;
  bit          hmastlock;
  int unsigned num_beats;
  int unsigned idle_cycles;
  bit [31:0]   hwdata[16];
  int unsigned busy_after_beat[16];
`else
  rand bit          hwrite;
  rand bit [31:0]   haddr;
  rand bit [2:0]    hsize;
  rand bit [2:0]    hburst;
  rand bit [3:0]    hprot;
  rand bit          hmastlock;
  rand int unsigned num_beats;
  rand int unsigned idle_cycles;
  rand bit [31:0]   hwdata[16];
  rand int unsigned busy_after_beat[16];

  constraint c_hsize_valid {
    hsize inside {HSIZE_BYTE, HSIZE_HALF, HSIZE_WORD};
  }
  constraint c_addr_range {
    haddr inside {[32'h0000_0000:32'h0000_00FC]};
  }
  constraint c_addr_align {
    (hsize == HSIZE_HALF) -> (haddr[0] == 1'b0);
    (hsize == HSIZE_WORD) -> (haddr[1:0] == 2'b00);
  }
  constraint c_burst_beats {
    (hburst == HBURST_SINGLE)                    -> (num_beats == 1);
    (hburst == HBURST_INCR)                      -> (num_beats inside {[1:4]});
    (hburst inside {HBURST_WRAP4, HBURST_INCR4}) -> (num_beats == 4);
    (hburst inside {HBURST_WRAP8, HBURST_INCR8}) -> (num_beats == 8);
    (hburst inside {HBURST_WRAP16, HBURST_INCR16}) -> (num_beats == 16);
  }
  constraint c_hprot_default {
    hprot inside {4'b0001, 4'b0011, 4'b0111, 4'b1111};
  }
  constraint c_lock_default {
    hmastlock inside {1'b0, 1'b1};
  }
  constraint c_idle_range {
    idle_cycles inside {[0:2]};
  }
  constraint c_busy_range {
    foreach (busy_after_beat[i]) {
      busy_after_beat[i] inside {[0:2]};
    }
  }
  constraint c_hwdata_read_zero {
    if (!hwrite) {
      foreach (hwdata[i]) {
        hwdata[i] == 32'h0000_0000;
      }
    }
  }
`endif

  // Per-beat / observed fields
  bit [1:0]    htrans;              // Used by monitor for each observed beat
  bit [31:0]   addr_out[16];        // Actual per-beat addresses driven
  bit [31:0]   hrdata[16];          // Read data sampled per beat
  bit          hresp[16];           // Response sampled per beat (0=OKAY, 1=ERROR)
  int          wait_cycles[16];     // Wait cycles observed per beat
  int unsigned busy_before;         // Monitor-tracked BUSY cycles before this beat
  int unsigned beats_completed;     // Beats accepted/completed before return
  bit          aborted;             // Set if mid-burst HRESP=ERROR aborted remaining beats
  bit          keep_bus_next;       // Optional hint for zero-gap pipelined NONSEQ chaining
  time         txn_start_time;
  time         txn_end_time;

  `uvm_object_utils_begin(ahb_seq_item)
    `uvm_field_int(hwrite,    UVM_ALL_ON)
    `uvm_field_int(haddr,     UVM_ALL_ON)
    `uvm_field_int(htrans,    UVM_ALL_ON)
    `uvm_field_int(hsize,     UVM_ALL_ON)
    `uvm_field_int(hburst,    UVM_ALL_ON)
    `uvm_field_int(hprot,     UVM_ALL_ON)
    `uvm_field_int(hmastlock, UVM_ALL_ON)
    `uvm_field_int(num_beats, UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "ahb_seq_item");
    super.new(name);
    hwrite          = 1'b0;
    haddr           = 32'h0000_0000;
    htrans          = HTRANS_NONSEQ;
    hsize           = HSIZE_WORD;
    hburst          = HBURST_SINGLE;
    hprot           = 4'b0011; // Data, Privileged
    hmastlock       = 1'b0;
    num_beats       = 1;
    idle_cycles     = 1;
    busy_before     = 0;
    beats_completed = 0;
    aborted         = 1'b0;
    keep_bus_next   = 1'b0;
    txn_start_time  = 0;
    txn_end_time    = 0;
    for (int i = 0; i < 16; i++) begin
      hwdata[i]          = 32'h0000_0000;
      busy_after_beat[i] = 0;
      addr_out[i]        = 32'h0000_0000;
      hrdata[i]          = 32'h0000_0000;
      hresp[i]           = 1'b0;
      wait_cycles[i]     = 0;
    end
  endfunction

  virtual function void do_copy(uvm_object rhs);
    ahb_seq_item rhs_;
    if (!$cast(rhs_, rhs)) begin
      `uvm_fatal("CAST", "ahb_seq_item::do_copy cast failed")
    end
    super.do_copy(rhs);
    this.hwrite          = rhs_.hwrite;
    this.haddr           = rhs_.haddr;
    this.htrans          = rhs_.htrans;
    this.hsize           = rhs_.hsize;
    this.hburst          = rhs_.hburst;
    this.hprot           = rhs_.hprot;
    this.hmastlock       = rhs_.hmastlock;
    this.num_beats       = rhs_.num_beats;
    this.idle_cycles     = rhs_.idle_cycles;
    this.busy_before     = rhs_.busy_before;
    this.beats_completed = rhs_.beats_completed;
    this.aborted         = rhs_.aborted;
    this.keep_bus_next   = rhs_.keep_bus_next;
    this.txn_start_time  = rhs_.txn_start_time;
    this.txn_end_time    = rhs_.txn_end_time;
    for (int i = 0; i < 16; i++) begin
      this.hwdata[i]          = rhs_.hwdata[i];
      this.busy_after_beat[i] = rhs_.busy_after_beat[i];
      this.addr_out[i]        = rhs_.addr_out[i];
      this.hrdata[i]          = rhs_.hrdata[i];
      this.hresp[i]           = rhs_.hresp[i];
      this.wait_cycles[i]     = rhs_.wait_cycles[i];
    end
  endfunction

  virtual function string convert2string();
    string tr_s;
    case (htrans)
      HTRANS_IDLE:   tr_s = "IDLE";
      HTRANS_BUSY:   tr_s = "BUSY";
      HTRANS_NONSEQ: tr_s = "NSEQ";
      HTRANS_SEQ:    tr_s = "SEQ ";
      default:       tr_s = "????";
    endcase
    return $sformatf("%s %s addr=0x%08h sz=%0d brst=%0d prot=%04b lock=%0b wdata=0x%08h -> rdata=0x%08h resp=%s waits=%0d busy_pre=%0d",
      hwrite ? "WR" : "RD", tr_s, haddr, hsize, hburst, hprot, hmastlock,
      hwdata[0], hrdata[0], hresp[0] ? "ERR" : "OK ", wait_cycles[0], busy_before);
  endfunction

endclass

`endif
