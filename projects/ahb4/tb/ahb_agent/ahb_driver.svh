//------------------------------------------------------------------------------
// File: tb/ahb_agent/ahb_driver.svh
// Description: Pipelined AMBA AHB Manager Driver
//              Supports SINGLE, INCR, WRAP4/8/16, INCR4/8/16 bursts,
//              BYTE/HALFWORD/WORD transfers, BUSY cycle insertion,
//              HREADY wait-state holding, 2-cycle ERROR abort recovery,
//              and zero-gap pipelined NONSEQ->NONSEQ chaining (keep_bus_next).
//------------------------------------------------------------------------------
`ifndef AHB_DRIVER_SVH
`define AHB_DRIVER_SVH

class ahb_driver extends uvm_driver #(ahb_seq_item);
  `uvm_component_utils(ahb_driver)

  virtual ahb_if   vif;
  ahb_agent_config cfg;
  int              txn_bursts_driven;
  int              txn_beats_driven;

  // 1-deep data-phase pipeline state
  bit              dp_pending;
  ahb_seq_item     dp_tr;
  int              dp_beat;
  int              dp_waits;

  function new(string name = "ahb_driver", uvm_component parent = null);
    super.new(name, parent);
    cfg               = null;
    dp_tr             = null;
    txn_bursts_driven = 0;
    txn_beats_driven  = 0;
    dp_pending        = 1'b0;
    dp_beat           = 0;
    dp_waits          = 0;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(ahb_agent_config)::get(this, "", AHB_AGENT_CFG_KEY, cfg)) begin
      `uvm_fatal("NOCFG", "Failed to get ahb_agent_config from uvm_config_db")
    end
    vif = cfg.vif;
    if (vif == null) begin
      `uvm_fatal("NOVIF", "Virtual interface ahb_if is null in ahb_driver")
    end
  endfunction

  virtual task drive_idle_defaults();
    if (!vif.hresetn) begin
      vif.hsel      <= 1'b0;
      vif.haddr     <= 32'h0000_0000;
      vif.htrans    <= HTRANS_IDLE;
      vif.hwrite    <= 1'b0;
      vif.hsize     <= HSIZE_WORD;
      vif.hburst    <= HBURST_SINGLE;
      vif.hprot     <= 4'b0011;
      vif.hmastlock <= 1'b0;
      vif.hwdata    <= 32'h0000_0000;
      return;
    end
    vif.hsel      <= 1'b0;
    vif.haddr     <= 32'h0000_0000;
    vif.htrans    <= HTRANS_IDLE;
    vif.hwrite    <= 1'b0;
    vif.hsize     <= HSIZE_WORD;
    vif.hburst    <= HBURST_SINGLE;
    vif.hprot     <= 4'b0011;
    vif.hmastlock <= 1'b0;
    vif.hwdata    <= 32'h0000_0000;
  endtask

  virtual task drive_addr_phase_cb(
    input bit          sel,
    input logic [1:0]  trans,
    input logic [31:0] addr,
    input bit          wr,
    input logic [2:0]  size,
    input logic [2:0]  burst,
    input logic [3:0]  prot,
    input bit          lock
  );
    if (!vif.hresetn) begin
      wait (vif.hresetn === 1'b1);
    end
    vif.drv_cb.hsel      <= sel;
    vif.drv_cb.htrans    <= trans;
    vif.drv_cb.haddr     <= addr;
    vif.drv_cb.hwrite    <= wr;
    vif.drv_cb.hsize     <= size;
    vif.drv_cb.hburst    <= burst;
    vif.drv_cb.hprot     <= prot;
    vif.drv_cb.hmastlock <= lock;
  endtask

  virtual task drive_idle_cb();
    if (!vif.hresetn) begin
      wait (vif.hresetn === 1'b1);
    end
    vif.drv_cb.hsel      <= 1'b0;
    vif.drv_cb.htrans    <= HTRANS_IDLE;
    vif.drv_cb.haddr     <= 32'h0000_0000;
    vif.drv_cb.hwrite    <= 1'b0;
    vif.drv_cb.hmastlock <= 1'b0;
  endtask

  // Waits until HREADY=1; retires pending data phase if dp_pending==1.
  // If ERROR cycle 1 (HRESP=1, HREADY=0) occurs, drives HTRANS=IDLE for cycle 2.
  virtual task wait_hready_and_retire(output bit err_abort);
    err_abort = 1'b0;
    forever begin
      @(vif.drv_cb);
      if (!vif.drv_cb.hready) begin
        if (dp_pending) begin
          dp_waits++;
          if (vif.drv_cb.hresp) begin
            err_abort = 1'b1;
            drive_idle_cb();
          end
        end
      end else begin
        if (dp_pending && dp_tr != null) begin
          dp_tr.wait_cycles[dp_beat] = dp_waits;
          dp_tr.hresp[dp_beat]       = vif.drv_cb.hresp;
          dp_tr.hrdata[dp_beat]      = vif.drv_cb.hrdata;
          if (dp_beat == int'(dp_tr.num_beats) - 1 || err_abort) begin
            dp_tr.txn_end_time = $time;
          end
          txn_beats_driven++;
          dp_pending = 1'b0;
          dp_waits   = 0;
        end
        return;
      end
    end
  endtask

  virtual task drive_txn(ahb_seq_item tr);
    int unsigned n_beats;
    logic [31:0] cur_addr;
    logic [31:0] next_addr;
    bit          addr_accepted;
    bit          err_abort;

    if (!vif.hresetn) begin
      wait (vif.hresetn === 1'b1);
    end

    n_beats = (tr.num_beats >= 1 && tr.num_beats <= 16) ? tr.num_beats : 1;
    tr.num_beats       = n_beats;
    tr.aborted         = 1'b0;
    tr.beats_completed = 0;
    cur_addr           = tr.haddr;
    tr.addr_out[0]     = cur_addr;
    addr_accepted      = 1'b0;

    // If previous transaction left its final beat in data phase (keep_bus_next),
    // overlap beat 0's NONSEQ address phase right now with zero IDLE bubble.
    if (dp_pending) begin
      tr.txn_start_time = $time;
      drive_addr_phase_cb(1'b1, HTRANS_NONSEQ, cur_addr, tr.hwrite,
                          tr.hsize, tr.hburst, tr.hprot, tr.hmastlock);
      wait_hready_and_retire(err_abort);
      if (!err_abort) begin
        addr_accepted = 1'b1;
      end
    end else begin
      for (int unsigned i = 0; i < tr.idle_cycles; i++) begin
        drive_idle_cb();
        @(vif.drv_cb);
      end
    end

    for (int unsigned b = 0; b < n_beats; b++) begin
      // Address phase acceptance (skip when already pipelined during prior data phase)
      if (!addr_accepted) begin
        if (b == 0) tr.txn_start_time = $time;
        drive_addr_phase_cb(1'b1, (b == 0) ? HTRANS_NONSEQ : HTRANS_SEQ,
                            cur_addr, tr.hwrite, tr.hsize, tr.hburst,
                            tr.hprot, tr.hmastlock);
        wait_hready_and_retire(err_abort);
      end
      addr_accepted = 1'b0;

      // Enter data phase for beat b
      dp_pending = 1'b1;
      dp_tr      = tr;
      dp_beat    = int'(b);
      dp_waits   = 0;
      if (tr.hwrite) begin
        vif.drv_cb.hwdata <= tr.hwdata[b];
      end else begin
        vif.drv_cb.hwdata <= 32'h0000_0000;
      end

      // More beats remaining in this burst
      if (b < n_beats - 1) begin
        next_addr = ahb_calc_next_addr(cur_addr, tr.hsize, tr.hburst);
        tr.addr_out[b + 1] = next_addr;

        if (tr.busy_after_beat[b] > 0) begin
          // Insert BUSY cycles (holding next SEQ address on address bus)
          drive_addr_phase_cb(1'b1, HTRANS_BUSY, next_addr, tr.hwrite,
                              tr.hsize, tr.hburst, tr.hprot, tr.hmastlock);
          wait_hready_and_retire(err_abort);
          if (err_abort) begin
            tr.aborted         = 1'b1;
            tr.beats_completed = b + 1;
            txn_bursts_driven++;
            return;
          end
          for (int unsigned k = 1; k < tr.busy_after_beat[b]; k++) begin
            drive_addr_phase_cb(1'b1, HTRANS_BUSY, next_addr, tr.hwrite,
                                tr.hsize, tr.hburst, tr.hprot, tr.hmastlock);
            @(vif.drv_cb);
          end
          // Next iteration drives SEQ (addr_accepted remains 0)
        end else begin
          // Pipeline beat b+1's SEQ address phase directly over beat b's data phase
          drive_addr_phase_cb(1'b1, HTRANS_SEQ, next_addr, tr.hwrite,
                              tr.hsize, tr.hburst, tr.hprot, tr.hmastlock);
          wait_hready_and_retire(err_abort);
          if (err_abort) begin
            tr.aborted         = 1'b1;
            tr.beats_completed = b + 1;
            txn_bursts_driven++;
            return;
          end
          addr_accepted = 1'b1;
        end
        cur_addr = next_addr;
      end else begin
        // Final beat of burst
        if (tr.keep_bus_next) begin
          // Leave dp_pending=1 so next item overlaps its NONSEQ address phase immediately
          tr.beats_completed = n_beats;
          txn_bursts_driven++;
          return;
        end
        drive_idle_cb();
        wait_hready_and_retire(err_abort);
        if (err_abort) tr.aborted = 1'b1;
        tr.beats_completed = n_beats;
        txn_bursts_driven++;
        `uvm_info("AHB_DRV", $sformatf("Driven burst #%0d: %s addr=0x%08h beats=%0d sz=%0d brst=%0d",
          txn_bursts_driven, tr.hwrite ? "WR" : "RD", tr.haddr, n_beats, tr.hsize, tr.hburst), UVM_HIGH)
      end
    end
  endtask

  virtual task run_phase(uvm_phase phase);
    super.run_phase(phase);
    drive_idle_defaults();
    wait (vif.hresetn === 1'b1);
    @(vif.drv_cb);

    forever begin
      seq_item_port.get_next_item(req);
      drive_txn(req);
      seq_item_port.item_done();
    end
  endtask

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("AHB_DRV", $sformatf("Driver Summary: bursts=%0d beats=%0d",
      txn_bursts_driven, txn_beats_driven), UVM_LOW)
  endfunction

endclass

`endif
