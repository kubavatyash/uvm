//------------------------------------------------------------------------------
// File: tb/apb_seq/apb_random_seq.svh
// Description: Constrained-random APB4 traffic sequence
//------------------------------------------------------------------------------
`ifndef APB_RANDOM_SEQ_SVH
`define APB_RANDOM_SEQ_SVH

class apb_random_seq extends apb_base_seq;
  `uvm_object_utils(apb_random_seq)

  int unsigned num_txns = 12;

  function new(string name = "apb_random_seq");
    super.new(name);
  endfunction

  virtual task body();
    apb_seq_item tr;
    `uvm_info("APB_SEQ", $sformatf("=== Random APB4 sequence (%0d transactions) ===", num_txns), UVM_LOW)
    for (int unsigned i = 0; i < num_txns; i++) begin
      tr = apb_seq_item::type_id::create($sformatf("rand_req_%0d", i));
      start_item(tr);
`ifdef SVPP_COMPAT
      // Deterministic PRNG-driven constrained stimulus ($urandom_range)
      tr.pwrite      = ($urandom_range(0, 1) == 1);
      tr.paddr       = $urandom_range(0, 7) << 2;
      // Avoid overwriting wait_cfg randomly past 2 to keep waveforms crisp
      if (tr.paddr == 8'h00) begin
        tr.pwdata = {28'h0, $urandom_range(0, 2), 2'b01};
      end else begin
        tr.pwdata = $urandom;
      end
      tr.pstrb          = tr.pwrite ? ($urandom_range(1, 15) & 4'hF) : 4'h0;
      tr.pprot          = {2'b00, ($urandom_range(0, 1) == 1)};
      tr.idle_cycles    = $urandom_range(0, 2);
      tr.keep_psel_next = 1'b0;
`else
      if (!tr.randomize()) begin
        `uvm_error("RANDFAIL", "Failed to randomize apb_seq_item")
      end
      if (tr.paddr == 8'h00) tr.pwdata[3:2] = 2'b00;
`endif
      finish_item(tr);
    end
    // Restore CTRL wait_cfg = 0 at end
    do_write(8'h00, 32'h0000_0001, 4'hF, 3'b000, 1);
  endtask

endclass

`endif
