//------------------------------------------------------------------------------
// File: tb/ahb_seq/ahb_random_seq.svh
// Description: Constrained-random AHB4 traffic sequence
//------------------------------------------------------------------------------
`ifndef AHB_RANDOM_SEQ_SVH
`define AHB_RANDOM_SEQ_SVH

class ahb_random_seq extends ahb_base_seq;
  `uvm_object_utils(ahb_random_seq)

  int unsigned num_txns = 12;

  function new(string name = "ahb_random_seq");
    super.new(name);
  endfunction

  virtual task body();
    ahb_seq_item tr;
    `uvm_info("AHB_SEQ", $sformatf("=== Random AHB4 sequence (%0d transactions) ===", num_txns), UVM_LOW)
    for (int unsigned i = 0; i < num_txns; i++) begin
      tr = ahb_seq_item::type_id::create($sformatf("rand_req_%0d", i));
      start_item(tr);
`ifdef SVPP_COMPAT
      // Deterministic PRNG-driven constrained stimulus ($urandom_range)
      tr.hwrite      = ($urandom_range(0, 1) == 1);
      tr.hsize       = $urandom_range(0, 2); // BYTE / HALF / WORD
      if ($urandom_range(0, 2) == 0) begin
        // Occasional INCR4/WRAP4 burst in SRAM (0x20..0xCF, word-aligned)
        tr.hburst    = ($urandom_range(0, 1) == 0) ? HBURST_INCR4 : HBURST_WRAP4;
        tr.hsize     = HSIZE_WORD;
        tr.num_beats = 4;
        tr.haddr     = 32'h0000_0020 + ($urandom_range(0, 40) << 2);
      end else begin
        // Single transfer across CSRs & SRAM
        logic [31:0] raw_addr;
        tr.hburst    = HBURST_SINGLE;
        tr.num_beats = 1;
        raw_addr     = $urandom_range(0, 63) << 2;
        if (tr.hsize == HSIZE_BYTE)      tr.haddr = raw_addr | $urandom_range(0, 3);
        else if (tr.hsize == HSIZE_HALF) tr.haddr = raw_addr | ($urandom_range(0, 1) << 1);
        else                             tr.haddr = raw_addr;
      end
      // Keep wait_cfg bounded (0..2) if writing CTRL
      if (tr.haddr[7:2] == 6'h00 && tr.hwrite) begin
        tr.hwdata[0] = {28'h0, $urandom_range(0, 2), 2'b01};
      end else begin
        for (int unsigned b = 0; b < tr.num_beats; b++) begin
          tr.hwdata[b] = $urandom;
        end
      end
      tr.hprot       = ($urandom_range(0, 1) == 1) ? 4'b0011 : 4'b0001;
      tr.hmastlock   = ($urandom_range(0, 3) == 0);
      tr.idle_cycles = $urandom_range(0, 2);
      for (int unsigned b = 0; b < 16; b++) begin
        tr.busy_after_beat[b] = 0;
      end
      if (tr.num_beats > 1 && $urandom_range(0, 1) == 1) begin
        tr.busy_after_beat[0] = 1;
      end
      tr.keep_bus_next = 1'b0;
`else
      if (!tr.randomize()) begin
        `uvm_error("RANDFAIL", "Failed to randomize ahb_seq_item")
      end
      if (tr.haddr[7:2] == 6'h00 && tr.hwrite) tr.hwdata[0][3:2] = 2'b00;
`endif
      finish_item(tr);
    end
    // Restore CTRL wait_cfg = 0 at end
    do_write(32'h0000_0000, 32'h0000_0001, HSIZE_WORD, 4'b0011, 1'b0, 1);
  endtask

endclass

`endif
