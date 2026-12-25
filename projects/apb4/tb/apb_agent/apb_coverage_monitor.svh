//------------------------------------------------------------------------------
// File: tb/apb_agent/apb_coverage_monitor.svh
// Description: APB4 Functional Coverage Subscriber
//              Uses native IEEE 1800 covergroup in standard UVM mode, and
//              equivalent explicit bin counters under +define+SVPP_COMPAT
//              (SV++ 1.12.0 Store build has SVPP_ENABLE_FC4SC=OFF).
//------------------------------------------------------------------------------
`ifndef APB_COVERAGE_MONITOR_SVH
`define APB_COVERAGE_MONITOR_SVH

class apb_coverage_monitor extends uvm_subscriber #(apb_seq_item);
  `uvm_component_utils(apb_coverage_monitor)

`ifndef SVPP_COMPAT
  covergroup apb4_cg with function sample(apb_seq_item item);
    cp_dir: coverpoint item.pwrite {
      bins read  = {1'b0};
      bins write = {1'b1};
    }
    cp_addr: coverpoint item.paddr {
      bins ctrl      = {8'h00};
      bins status    = {8'h04};
      bins data0     = {8'h08};
      bins data1     = {8'h0C};
      bins scratch   = {8'h10};
      bins sec_key   = {8'h14};
      bins cfg_a     = {8'h18};
      bins cfg_b     = {8'h1C};
      bins unaligned = {[8'h01:8'h1F]} with (item[1:0] != 2'b00);
      bins oob       = {[8'h20:8'hFF]};
    }
    cp_pstrb: coverpoint item.pstrb {
      bins none  = {4'b0000};
      bins byte0 = {4'b0001};
      bins byte1 = {4'b0010};
      bins byte2 = {4'b0100};
      bins byte3 = {4'b1000};
      bins half_lo = {4'b0011};
      bins half_hi = {4'b1100};
      bins full  = {4'b1111};
      bins other = {4'b0101, 4'b0110, 4'b0111, 4'b1001, 4'b1010, 4'b1011, 4'b1101, 4'b1110};
    }
    cp_prot: coverpoint item.pprot[0] {
      bins unpriv = {1'b0};
      bins priv   = {1'b1};
    }
    cp_slverr: coverpoint item.pslverr {
      bins okay = {1'b0};
      bins err  = {1'b1};
    }
    cp_waits: coverpoint item.wait_cycles {
      bins zero_wait = {0};
      bins one_wait  = {1};
      bins two_wait  = {2};
      bins multi_wait = {[3:$]};
    }
    cx_dir_err: cross cp_dir, cp_slverr;
  endgroup
`else
  // Manual bin counters mirroring the exact covergroup above
  int total_samples;
  int bin_dir[2];
  int bin_reg[8];
  int bin_unaligned;
  int bin_oob;
  int bin_strb_none, bin_strb_single, bin_strb_half, bin_strb_full, bin_strb_other;
  int bin_prot[2];
  int bin_slverr[2];
  int bin_waits[4]; // 0, 1, 2, >=3
  int bin_dir_err[4];
`endif

  function new(string name = "apb_coverage_monitor", uvm_component parent = null);
    super.new(name, parent);
`ifndef SVPP_COMPAT
    apb4_cg = new();
`else
    total_samples = 0;
    bin_unaligned = 0;
    bin_oob       = 0;
    bin_strb_none = 0; bin_strb_single = 0; bin_strb_half = 0; bin_strb_full = 0; bin_strb_other = 0;
    for (int i = 0; i < 2; i++) begin bin_dir[i] = 0; bin_prot[i] = 0; bin_slverr[i] = 0; end
    for (int i = 0; i < 4; i++) begin bin_waits[i] = 0; bin_dir_err[i] = 0; end
    for (int i = 0; i < 8; i++) begin bin_reg[i] = 0; end
`endif
  endfunction

  virtual function void write(apb_seq_item t);
`ifndef SVPP_COMPAT
    apb4_cg.sample(t);
`else
    total_samples++;
    bin_dir[t.pwrite ? 1 : 0]++;
    if (t.paddr[1:0] != 2'b00) begin
      bin_unaligned++;
    end else if (t.paddr > 8'h1C) begin
      bin_oob++;
    end else begin
      bin_reg[t.paddr[4:2]]++;
    end

    case (t.pstrb)
      4'b0000: bin_strb_none++;
      4'b0001, 4'b0010, 4'b0100, 4'b1000: bin_strb_single++;
      4'b0011, 4'b1100: bin_strb_half++;
      4'b1111: bin_strb_full++;
      default: bin_strb_other++;
    endcase

    bin_prot[t.pprot[0] ? 1 : 0]++;
    bin_slverr[t.pslverr ? 1 : 0]++;
    if (t.wait_cycles >= 3) bin_waits[3]++;
    else                    bin_waits[t.wait_cycles]++;
    bin_dir_err[{t.pwrite, t.pslverr}]++;
`endif
  endfunction

  virtual function real get_coverage_pct();
`ifndef SVPP_COMPAT
    return apb4_cg.get_coverage();
`else
    int hit, total;
    hit = 0;
    total = 0;
    // Direction (2)
    for (int i = 0; i < 2; i++) begin total++; if (bin_dir[i] > 0) hit++; end
    // Addresses (8 regs + unaligned + oob = 10)
    for (int i = 0; i < 8; i++) begin total++; if (bin_reg[i] > 0) hit++; end
    total++; if (bin_unaligned > 0) hit++;
    total++; if (bin_oob > 0) hit++;
    // Strobes (5 classes)
    total++; if (bin_strb_none > 0) hit++;
    total++; if (bin_strb_single > 0) hit++;
    total++; if (bin_strb_half > 0) hit++;
    total++; if (bin_strb_full > 0) hit++;
    // Protection (2)
    for (int i = 0; i < 2; i++) begin total++; if (bin_prot[i] > 0) hit++; end
    // Response (2)
    for (int i = 0; i < 2; i++) begin total++; if (bin_slverr[i] > 0) hit++; end
    // Wait states (0,1,2,3+)
    for (int i = 0; i < 4; i++) begin total++; if (bin_waits[i] > 0) hit++; end
    // Cross dir x slverr (4)
    for (int i = 0; i < 4; i++) begin total++; if (bin_dir_err[i] > 0) hit++; end
    return (total > 0) ? (100.0 * hit / total) : 0.0;
`endif
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
`ifndef SVPP_COMPAT
    `uvm_info("APB_COV", $sformatf("Functional coverage = %0.1f%%", apb4_cg.get_coverage()), UVM_LOW)
`else
    `uvm_info("APB_COV", $sformatf("Functional Coverage Summary (%0d transactions sampled):", total_samples), UVM_LOW)
    `uvm_info("APB_COV", $sformatf("  dir      : RD=%0d WR=%0d", bin_dir[0], bin_dir[1]), UVM_LOW)
    `uvm_info("APB_COV", $sformatf("  regs     : CTRL=%0d STAT=%0d D0=%0d D1=%0d SCR=%0d SEC=%0d CFGA=%0d CFGB=%0d",
      bin_reg[0], bin_reg[1], bin_reg[2], bin_reg[3], bin_reg[4], bin_reg[5], bin_reg[6], bin_reg[7]), UVM_LOW)
    `uvm_info("APB_COV", $sformatf("  bad_addr : UNALIGNED=%0d OOB=%0d", bin_unaligned, bin_oob), UVM_LOW)
    `uvm_info("APB_COV", $sformatf("  pstrb    : NONE=%0d SINGLE=%0d HALF=%0d FULL=%0d OTHER=%0d",
      bin_strb_none, bin_strb_single, bin_strb_half, bin_strb_full, bin_strb_other), UVM_LOW)
    `uvm_info("APB_COV", $sformatf("  pprot[0] : UNPRIV=%0d PRIV=%0d", bin_prot[0], bin_prot[1]), UVM_LOW)
    `uvm_info("APB_COV", $sformatf("  pslverr  : OK=%0d ERR=%0d", bin_slverr[0], bin_slverr[1]), UVM_LOW)
    `uvm_info("APB_COV", $sformatf("  waits    : 0W=%0d 1W=%0d 2W=%0d 3+W=%0d",
      bin_waits[0], bin_waits[1], bin_waits[2], bin_waits[3]), UVM_LOW)
    `uvm_info("APB_COV", $sformatf("  x_dir_err: RD_OK=%0d RD_ERR=%0d WR_OK=%0d WR_ERR=%0d",
      bin_dir_err[0], bin_dir_err[1], bin_dir_err[2], bin_dir_err[3]), UVM_LOW)
    `uvm_info("APB_COV", $sformatf("  TOTAL BIN COVERAGE = %0.1f%%", get_coverage_pct()), UVM_LOW)
`endif
  endfunction

endclass

`endif
