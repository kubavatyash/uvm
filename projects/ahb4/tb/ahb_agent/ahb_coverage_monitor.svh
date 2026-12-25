//------------------------------------------------------------------------------
// File: tb/ahb_agent/ahb_coverage_monitor.svh
// Description: AHB4 Functional Coverage Subscriber
//              Uses native IEEE 1800 covergroup in standard UVM 1.2 mode, and
//              equivalent explicit bin counters under +define+SVPP_COMPAT
//              (SV++ 1.12.0 Store build has SVPP_ENABLE_FC4SC=OFF).
//------------------------------------------------------------------------------
`ifndef AHB_COVERAGE_MONITOR_SVH
`define AHB_COVERAGE_MONITOR_SVH

class ahb_coverage_monitor extends uvm_subscriber #(ahb_seq_item);
  `uvm_component_utils(ahb_coverage_monitor)

`ifndef SVPP_COMPAT
  covergroup ahb4_cg with function sample(ahb_seq_item item);
    cp_dir: coverpoint item.hwrite {
      bins read  = {1'b0};
      bins write = {1'b1};
    }
    cp_htrans: coverpoint item.htrans {
      bins nonseq = {HTRANS_NONSEQ};
      bins seq    = {HTRANS_SEQ};
    }
    cp_busy: coverpoint (item.busy_before > 0) {
      bins no_busy  = {1'b0};
      bins had_busy = {1'b1};
    }
    cp_hsize: coverpoint item.hsize {
      bins byte_sz = {HSIZE_BYTE};
      bins half_sz = {HSIZE_HALF};
      bins word_sz = {HSIZE_WORD};
      bins bad_sz  = {[3'b011:3'b111]};
    }
    cp_hburst: coverpoint item.hburst {
      bins single = {HBURST_SINGLE};
      bins incr   = {HBURST_INCR};
      bins wrap4  = {HBURST_WRAP4};
      bins incr4  = {HBURST_INCR4};
      bins wrap8  = {HBURST_WRAP8};
      bins incr8  = {HBURST_INCR8};
      bins wrap16 = {HBURST_WRAP16};
      bins incr16 = {HBURST_INCR16};
    }
    cp_region: coverpoint item.haddr {
      bins ctrl    = {[32'h00:32'h03]};
      bins status  = {[32'h04:32'h07]};
      bins data0   = {[32'h08:32'h0B]};
      bins data1   = {[32'h0C:32'h0F]};
      bins scratch = {[32'h10:32'h13]};
      bins sec_key = {[32'h14:32'h17]};
      bins cfg_a   = {[32'h18:32'h1B]};
      bins cfg_b   = {[32'h1C:32'h1F]};
      bins sram    = {[32'h20:32'hFF]};
      bins oob     = {[32'h100:32'hFFFF_FFFF]};
    }
    cp_prot_priv: coverpoint item.hprot[1] {
      bins user_mode = {1'b0};
      bins priv_mode = {1'b1};
    }
    cp_lock: coverpoint item.hmastlock {
      bins unlocked = {1'b0};
      bins locked   = {1'b1};
    }
    cp_resp: coverpoint item.hresp[0] {
      bins okay = {1'b0};
      bins err  = {1'b1};
    }
    cp_waits: coverpoint item.wait_cycles[0] {
      bins zero_wait  = {0};
      bins one_wait   = {1};
      bins two_wait   = {2};
      bins multi_wait = {[3:$]};
    }
    cx_dir_resp: cross cp_dir, cp_resp;
  endgroup
`else
  int total_samples;
  int bin_dir[2];
  int bin_htrans[2];    // 0=NONSEQ, 1=SEQ
  int bin_busy[2];      // 0=no_busy, 1=had_busy
  int bin_hsize[4];     // 0=BYTE, 1=HALF, 2=WORD, 3=BAD
  int bin_hburst[8];
  int bin_region[10];   // 0..7=regs, 8=sram, 9=oob
  int bin_priv[2];      // hprot[1]
  int bin_lock[2];      // hmastlock
  int bin_resp[2];      // 0=OKAY, 1=ERROR
  int bin_waits[4];     // 0, 1, 2, >=3
  int bin_dir_resp[4];
`endif

  function new(string name = "ahb_coverage_monitor", uvm_component parent = null);
    super.new(name, parent);
`ifndef SVPP_COMPAT
    ahb4_cg = new();
`else
    total_samples = 0;
    for (int i = 0; i < 2; i++) begin
      bin_dir[i]    = 0;
      bin_htrans[i] = 0;
      bin_busy[i]   = 0;
      bin_priv[i]   = 0;
      bin_lock[i]   = 0;
      bin_resp[i]   = 0;
    end
    for (int i = 0; i < 4; i++) begin
      bin_hsize[i]    = 0;
      bin_waits[i]    = 0;
      bin_dir_resp[i] = 0;
    end
    for (int i = 0; i < 8; i++)  bin_hburst[i] = 0;
    for (int i = 0; i < 10; i++) bin_region[i] = 0;
`endif
  endfunction

  virtual function void write(ahb_seq_item t);
`ifndef SVPP_COMPAT
    ahb4_cg.sample(t);
`else
    total_samples++;
    bin_dir[t.hwrite ? 1 : 0]++;
    if (t.htrans == HTRANS_NONSEQ)   bin_htrans[0]++;
    else if (t.htrans == HTRANS_SEQ) bin_htrans[1]++;
    bin_busy[(t.busy_before > 0) ? 1 : 0]++;

    if (t.hsize <= HSIZE_WORD) bin_hsize[t.hsize]++;
    else                       bin_hsize[3]++;

    bin_hburst[t.hburst]++;

    if (t.haddr > 32'h0000_00FF)      bin_region[9]++;
    else if (t.haddr >= 32'h0000_0020) bin_region[8]++;
    else                               bin_region[t.haddr[4:2]]++;

    bin_priv[t.hprot[1] ? 1 : 0]++;
    bin_lock[t.hmastlock ? 1 : 0]++;
    bin_resp[t.hresp[0] ? 1 : 0]++;

    if (t.wait_cycles[0] >= 3) bin_waits[3]++;
    else                       bin_waits[t.wait_cycles[0]]++;

    bin_dir_resp[{t.hwrite, t.hresp[0]}]++;
`endif
  endfunction

  virtual function real get_coverage_pct();
`ifndef SVPP_COMPAT
    return ahb4_cg.get_coverage();
`else
    int hit, total;
    hit   = 0;
    total = 0;
    for (int i = 0; i < 2; i++) begin total++; if (bin_dir[i] > 0)    hit++; end
    for (int i = 0; i < 2; i++) begin total++; if (bin_htrans[i] > 0) hit++; end
    for (int i = 0; i < 2; i++) begin total++; if (bin_busy[i] > 0)   hit++; end
    for (int i = 0; i < 4; i++) begin total++; if (bin_hsize[i] > 0)  hit++; end
    for (int i = 0; i < 8; i++) begin total++; if (bin_hburst[i] > 0) hit++; end
    for (int i = 0; i < 10; i++) begin total++; if (bin_region[i] > 0) hit++; end
    for (int i = 0; i < 2; i++) begin total++; if (bin_priv[i] > 0)   hit++; end
    for (int i = 0; i < 2; i++) begin total++; if (bin_lock[i] > 0)   hit++; end
    for (int i = 0; i < 2; i++) begin total++; if (bin_resp[i] > 0)   hit++; end
    for (int i = 0; i < 4; i++) begin total++; if (bin_waits[i] > 0)  hit++; end
    for (int i = 0; i < 4; i++) begin total++; if (bin_dir_resp[i] > 0) hit++; end
    return (total > 0) ? (100.0 * hit / total) : 0.0;
`endif
  endfunction

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
`ifndef SVPP_COMPAT
    `uvm_info("AHB_COV", $sformatf("Functional coverage = %0.1f%%", ahb4_cg.get_coverage()), UVM_LOW)
`else
    `uvm_info("AHB_COV", $sformatf("Functional Coverage Summary (%0d beats sampled):", total_samples), UVM_LOW)
    `uvm_info("AHB_COV", $sformatf("  dir      : RD=%0d WR=%0d", bin_dir[0], bin_dir[1]), UVM_LOW)
    `uvm_info("AHB_COV", $sformatf("  htrans   : NONSEQ=%0d SEQ=%0d | busy_pre: NO=%0d YES=%0d",
      bin_htrans[0], bin_htrans[1], bin_busy[0], bin_busy[1]), UVM_LOW)
    `uvm_info("AHB_COV", $sformatf("  hsize    : B=%0d H=%0d W=%0d BAD=%0d",
      bin_hsize[0], bin_hsize[1], bin_hsize[2], bin_hsize[3]), UVM_LOW)
    `uvm_info("AHB_COV", $sformatf("  hburst   : S=%0d INCR=%0d W4=%0d I4=%0d W8=%0d I8=%0d W16=%0d I16=%0d",
      bin_hburst[0], bin_hburst[1], bin_hburst[2], bin_hburst[3],
      bin_hburst[4], bin_hburst[5], bin_hburst[6], bin_hburst[7]), UVM_LOW)
    `uvm_info("AHB_COV", $sformatf("  region   : CTRL=%0d STAT=%0d D0=%0d D1=%0d SCR=%0d SEC=%0d CFGA=%0d CFGB=%0d SRAM=%0d OOB=%0d",
      bin_region[0], bin_region[1], bin_region[2], bin_region[3], bin_region[4],
      bin_region[5], bin_region[6], bin_region[7], bin_region[8], bin_region[9]), UVM_LOW)
    `uvm_info("AHB_COV", $sformatf("  hprot[1] : USER=%0d PRIV=%0d | hmastlock: UNLK=%0d LOCK=%0d",
      bin_priv[0], bin_priv[1], bin_lock[0], bin_lock[1]), UVM_LOW)
    `uvm_info("AHB_COV", $sformatf("  hresp    : OKAY=%0d ERR=%0d", bin_resp[0], bin_resp[1]), UVM_LOW)
    `uvm_info("AHB_COV", $sformatf("  waits    : 0W=%0d 1W=%0d 2W=%0d 3+W=%0d",
      bin_waits[0], bin_waits[1], bin_waits[2], bin_waits[3]), UVM_LOW)
    `uvm_info("AHB_COV", $sformatf("  x_dir_rsp: RD_OK=%0d RD_ERR=%0d WR_OK=%0d WR_ERR=%0d",
      bin_dir_resp[0], bin_dir_resp[1], bin_dir_resp[2], bin_dir_resp[3]), UVM_LOW)
    `uvm_info("AHB_COV", $sformatf("  TOTAL BIN COVERAGE = %0.1f%%", get_coverage_pct()), UVM_LOW)
`endif
  endfunction

endclass

`endif
