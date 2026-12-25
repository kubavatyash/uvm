//------------------------------------------------------------------------------
// File: tb/env/ahb_scoreboard.svh
// Description: Self-Checking AHB4 Scoreboard with Golden Register + SRAM Model
//              Verifies HRDATA, HRESP, HSIZE/HADDR byte-lane masking, RO
//              protection, HPROT[1] privilege checking, alignment/HSIZE/OOB
//              error responses, and STATUS hardware counters.
//------------------------------------------------------------------------------
`ifndef AHB_SCOREBOARD_SVH
`define AHB_SCOREBOARD_SVH

class ahb_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(ahb_scoreboard)

  uvm_analysis_imp #(ahb_seq_item, ahb_scoreboard) analysis_export;

  // Golden memory model: 8 CSRs (0x00..0x1C) + 56 SRAM words (0x20..0xFF)
  logic [31:0] exp_mem[64];
  logic [7:0]  exp_txn_cnt;
  logic [7:0]  exp_err_cnt;

  int pass_cnt;
  int fail_cnt;
  int err_rsp_cnt;

  function new(string name = "ahb_scoreboard", uvm_component parent = null);
    super.new(name, parent);
    analysis_export = new("analysis_export", this);
    reset_model();
    pass_cnt    = 0;
    fail_cnt    = 0;
    err_rsp_cnt = 0;
  endfunction

  function void reset_model();
    for (int i = 0; i < 64; i++) exp_mem[i] = 32'h0000_0000;
    exp_mem[0]  = 32'h0000_0001; // CTRL
    exp_mem[1]  = 32'hA55A_0000; // STATUS (dynamic)
    exp_mem[4]  = 32'h1234_5678; // SCRATCH
    exp_txn_cnt = 8'h00;
    exp_err_cnt = 8'h00;
  endfunction

  function logic [31:0] apply_ahb_lanes(
    logic [31:0] cur_v,
    logic [31:0] wr_v,
    logic [1:0]  addr_lo,
    logic [2:0]  size
  );
    logic [31:0] res;
    res = cur_v;
    case (size)
      HSIZE_BYTE: begin
        case (addr_lo)
          2'b00: res[7:0]   = wr_v[7:0];
          2'b01: res[15:8]  = wr_v[15:8];
          2'b10: res[23:16] = wr_v[23:16];
          2'b11: res[31:24] = wr_v[31:24];
          default: ;
        endcase
      end
      HSIZE_HALF: begin
        if (!addr_lo[1]) res[15:0]  = wr_v[15:0];
        else             res[31:16] = wr_v[31:16];
      end
      HSIZE_WORD: res = wr_v;
      default: ;
    endcase
    return res;
  endfunction

  virtual function void write(ahb_seq_item tr);
    logic        exp_err;
    logic [31:0] exp_rdata;
    bit          ok;
    int          widx;

    ok = 1'b1;
    exp_err = (tr.hsize > HSIZE_WORD) ||
              (tr.hsize == HSIZE_HALF && tr.haddr[0] != 1'b0) ||
              (tr.hsize == HSIZE_WORD && tr.haddr[1:0] != 2'b00) ||
              (tr.haddr > 32'h0000_00FF) ||
              (tr.haddr[7:2] == 6'h01 && tr.hwrite) ||
              (tr.haddr[7:2] == 6'h05 && !tr.hprot[1]);

    // 1. Check HRESP (assign ok before `uvm_error to avoid svlang macro-span bleed)
    if (tr.hresp[0] !== exp_err) begin
      ok = 1'b0;
      `uvm_error("AHB_SCB", $sformatf("HRESP mismatch! exp=%0b got=%0b (%s)",
        exp_err, tr.hresp[0], tr.convert2string()))
    end

    // 2. Check HRDATA on reads
    if (!tr.hwrite) begin
      if (exp_err) begin
        exp_rdata = 32'h0000_0000;
      end else if (tr.haddr[7:2] == 6'h01) begin
        exp_rdata = {16'hA55A, exp_err_cnt, exp_txn_cnt};
      end else begin
        widx = int'(tr.haddr[7:2]);
        exp_rdata = exp_mem[widx];
      end

      if (tr.hrdata[0] !== exp_rdata) begin
        ok = 1'b0;
        `uvm_error("AHB_SCB", $sformatf("HRDATA mismatch! addr=0x%08h sz=%0d exp=0x%08h got=0x%08h",
          tr.haddr, tr.hsize, exp_rdata, tr.hrdata[0]))
      end
    end

    // 3. Update golden model
    exp_txn_cnt = exp_txn_cnt + 8'd1;
    if (exp_err) begin
      exp_err_cnt = exp_err_cnt + 8'd1;
      err_rsp_cnt++;
    end else if (tr.hwrite) begin
      widx = int'(tr.haddr[7:2]);
      exp_mem[widx] = apply_ahb_lanes(exp_mem[widx], tr.hwdata[0], tr.haddr[1:0], tr.hsize);
    end

    if (ok) begin
      pass_cnt++;
      `uvm_info("AHB_SCB", $sformatf("PASS #%0d: %s", pass_cnt + fail_cnt, tr.convert2string()), UVM_HIGH)
    end else begin
      fail_cnt++;
    end
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("AHB_SCB", $sformatf("Scoreboard Summary: PASS=%0d FAIL=%0d (expected HRESP=ERROR beats=%0d)",
      pass_cnt, fail_cnt, err_rsp_cnt), UVM_LOW)
    if (fail_cnt > 0) begin
      `uvm_error("AHB_SCB", $sformatf("Scoreboard detected %0d mismatches!", fail_cnt))
    end
  endfunction

endclass

`endif
