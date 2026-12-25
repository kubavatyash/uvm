//------------------------------------------------------------------------------
// File: tb/env/apb_scoreboard.svh
// Description: Self-Checking APB4 Scoreboard with Golden Register Reference Model
//              Verifies PRDATA, PSLVERR, PSTRB byte masking, RO protection,
//              PPROT privilege checking, and STATUS hardware counters.
//------------------------------------------------------------------------------
`ifndef APB_SCOREBOARD_SVH
`define APB_SCOREBOARD_SVH

class apb_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(apb_scoreboard)

  uvm_analysis_imp #(apb_seq_item, apb_scoreboard) analysis_export;

  // Golden register model matching RTL reset values
  logic [31:0] exp_regs[8];
  logic [7:0]  exp_txn_cnt;
  logic [7:0]  exp_err_cnt;

  int pass_cnt;
  int fail_cnt;
  int err_rsp_cnt;

  function new(string name = "apb_scoreboard", uvm_component parent = null);
    super.new(name, parent);
    analysis_export = new("analysis_export", this);
    reset_model();
    pass_cnt    = 0;
    fail_cnt    = 0;
    err_rsp_cnt = 0;
  endfunction

  function void reset_model();
    exp_regs[0] = 32'h0000_0001; // CTRL
    exp_regs[1] = 32'hA55A_0000; // STATUS (dynamic)
    exp_regs[2] = 32'h0000_0000; // DATA0
    exp_regs[3] = 32'h0000_0000; // DATA1
    exp_regs[4] = 32'h1234_5678; // SCRATCH
    exp_regs[5] = 32'h0000_0000; // SEC_KEY
    exp_regs[6] = 32'h0000_0000; // CFG_A
    exp_regs[7] = 32'h0000_0000; // CFG_B
    exp_txn_cnt = 8'h00;
    exp_err_cnt = 8'h00;
  endfunction

  function logic [31:0] apply_strb(logic [31:0] cur_v, logic [31:0] wr_v, logic [3:0] strb);
    logic [31:0] res;
    res = cur_v;
    if (strb[0]) res[7:0]   = wr_v[7:0];
    if (strb[1]) res[15:8]  = wr_v[15:8];
    if (strb[2]) res[23:16] = wr_v[23:16];
    if (strb[3]) res[31:24] = wr_v[31:24];
    return res;
  endfunction

  virtual function void write(apb_seq_item tr);
    logic        exp_err;
    logic [31:0] exp_rdata;
    bit          ok;
    int          idx;

    ok = 1'b1;
    exp_err = (tr.paddr[1:0] != 2'b00) ||
              (tr.paddr > 8'h1C) ||
              (tr.paddr == 8'h04 && tr.pwrite) ||
              (tr.paddr == 8'h14 && !tr.pprot[0]);

    // 1. Check PSLVERR
    if (tr.pslverr !== exp_err) begin
      ok = 1'b0;
      `uvm_error("APB_SCB", $sformatf("PSLVERR mismatch! exp=%0b got=%0b (%s)",
        exp_err, tr.pslverr, tr.convert2string()))
    end

    // 2. Check PRDATA on reads
    if (!tr.pwrite) begin
      if (exp_err) begin
        exp_rdata = 32'h0000_0000;
      end else if (tr.paddr == 8'h04) begin
        exp_rdata = {16'hA55A, exp_err_cnt, exp_txn_cnt};
      end else begin
        idx = tr.paddr[4:2];
        exp_rdata = exp_regs[idx];
      end

      if (tr.prdata !== exp_rdata) begin
        ok = 1'b0;
        `uvm_error("APB_SCB", $sformatf("PRDATA mismatch! addr=0x%02h exp=0x%08h got=0x%08h",
          tr.paddr, exp_rdata, tr.prdata))
      end
    end

    // 3. Update golden model
    exp_txn_cnt = exp_txn_cnt + 8'd1;
    if (exp_err) begin
      exp_err_cnt = exp_err_cnt + 8'd1;
      err_rsp_cnt++;
    end else if (tr.pwrite) begin
      idx = tr.paddr[4:2];
      exp_regs[idx] = apply_strb(exp_regs[idx], tr.pwdata, tr.pstrb);
    end

    if (ok) begin
      pass_cnt++;
      `uvm_info("APB_SCB", $sformatf("PASS #%0d: %s", pass_cnt + fail_cnt, tr.convert2string()), UVM_HIGH)
    end else begin
      fail_cnt++;
    end
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("APB_SCB", $sformatf("Scoreboard Summary: PASS=%0d FAIL=%0d (expected PSLVERR txns=%0d)",
      pass_cnt, fail_cnt, err_rsp_cnt), UVM_LOW)
    if (fail_cnt > 0) begin
      `uvm_error("APB_SCB", $sformatf("Scoreboard detected %0d mismatches!", fail_cnt))
    end
  endfunction

endclass

`endif
