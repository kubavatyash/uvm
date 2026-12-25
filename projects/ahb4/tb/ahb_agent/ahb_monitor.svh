//------------------------------------------------------------------------------
// File: tb/ahb_agent/ahb_monitor.svh
// Description: Passive Pipelined AMBA AHB Bus Monitor
//              Tracks overlapping address & data phases independently and
//              publishes one ahb_seq_item per completed data phase.
//------------------------------------------------------------------------------
`ifndef AHB_MONITOR_SVH
`define AHB_MONITOR_SVH

class ahb_monitor extends uvm_monitor;
  `uvm_component_utils(ahb_monitor)

  virtual ahb_if                    vif;
  ahb_agent_config                  cfg;
  uvm_analysis_port #(ahb_seq_item) ap;
  int                               txn_mon_cnt;
  int unsigned                      busy_cycles_total;

  function new(string name = "ahb_monitor", uvm_component parent = null);
    super.new(name, parent);
    cfg               = null;
    ap                = new("ap", this);
    txn_mon_cnt       = 0;
    busy_cycles_total = 0;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(ahb_agent_config)::get(this, "", AHB_AGENT_CFG_KEY, cfg)) begin
      `uvm_fatal("NOCFG", "Failed to get ahb_agent_config from uvm_config_db")
    end
    vif = cfg.vif;
    if (vif == null) begin
      `uvm_fatal("NOVIF", "Virtual interface ahb_if is null in ahb_monitor")
    end
  endfunction

  virtual task run_phase(uvm_phase phase);
    bit          dp_active;
    ahb_seq_item dp_item;
    int unsigned busy_accum;

    super.run_phase(phase);
    dp_active  = 1'b0;
    dp_item    = null;
    busy_accum = 0;
    wait (vif.hresetn === 1'b1);

    forever begin
      @(vif.mon_cb);
      if (!vif.hresetn) begin
        dp_active  = 1'b0;
        dp_item    = null;
        busy_accum = 0;
        continue;
      end

      // 1. Track active data phase completion / wait states
      if (dp_active && dp_item != null) begin
        if (!vif.mon_cb.hready) begin
          dp_item.wait_cycles[0]++;
        end else begin
          dp_item.hwdata[0]    = vif.mon_cb.hwdata;
          dp_item.hrdata[0]    = vif.mon_cb.hrdata;
          dp_item.hresp[0]     = vif.mon_cb.hresp;
          dp_item.txn_end_time = $time;
          dp_item.beats_completed = 1;
          txn_mon_cnt++;
          `uvm_info("AHB_MON", $sformatf("Observed #%0d: %s", txn_mon_cnt, dp_item.convert2string()), UVM_LOW)
          ap.write(dp_item);
          dp_active = 1'b0;
          dp_item   = null;
        end
      end

      // 2. Track incoming pipelined address phase when HREADY=1
      if (vif.mon_cb.hready) begin
        if (vif.mon_cb.hsel && vif.mon_cb.htrans == HTRANS_BUSY) begin
          busy_accum++;
          busy_cycles_total++;
        end else if (vif.mon_cb.hsel &&
                    (vif.mon_cb.htrans == HTRANS_NONSEQ || vif.mon_cb.htrans == HTRANS_SEQ)) begin
          dp_item                = ahb_seq_item::type_id::create("mon_beat");
          dp_item.haddr          = vif.mon_cb.haddr;
          dp_item.addr_out[0]    = vif.mon_cb.haddr;
          dp_item.htrans         = vif.mon_cb.htrans;
          dp_item.hwrite         = vif.mon_cb.hwrite;
          dp_item.hsize          = vif.mon_cb.hsize;
          dp_item.hburst         = vif.mon_cb.hburst;
          dp_item.hprot          = vif.mon_cb.hprot;
          dp_item.hmastlock      = vif.mon_cb.hmastlock;
          dp_item.num_beats      = 1;
          dp_item.wait_cycles[0] = 0;
          dp_item.busy_before    = busy_accum;
          dp_item.txn_start_time = $time;
          busy_accum             = 0;
          dp_active              = 1'b1;
        end
      end
    end
  endtask

  virtual function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("AHB_MON", $sformatf("Monitor Summary: beats=%0d busy_cycles=%0d",
      txn_mon_cnt, busy_cycles_total), UVM_LOW)
  endfunction

endclass

`endif
