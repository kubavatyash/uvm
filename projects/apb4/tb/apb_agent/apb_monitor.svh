//------------------------------------------------------------------------------
// File: tb/apb_agent/apb_monitor.svh
// Description: Passive AMBA APB4 Bus Monitor (publishes completed transactions)
//------------------------------------------------------------------------------
`ifndef APB_MONITOR_SVH
`define APB_MONITOR_SVH

class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)

  virtual apb_if                    vif;
  apb_agent_config                  cfg;
  uvm_analysis_port #(apb_seq_item) ap;
  int                               txn_mon_cnt;

  function new(string name = "apb_monitor", uvm_component parent = null);
    super.new(name, parent);
    cfg         = null;
    ap          = new("ap", this);
    txn_mon_cnt = 0;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(apb_agent_config)::get(this, "", APB_AGENT_CFG_KEY, cfg)) begin
      `uvm_fatal("NOCFG", "Failed to get apb_agent_config from uvm_config_db")
    end
    vif = cfg.vif;
    if (vif == null) begin
      `uvm_fatal("NOVIF", "Virtual interface apb_if is null in apb_monitor")
    end
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_seq_item tr;
    int          waits;
    time         t_start;

    super.run_phase(phase);
    wait (vif.presetn === 1'b1);

    forever begin
      @(vif.mon_cb);
      if (vif.presetn && vif.mon_cb.psel && !vif.mon_cb.penable) begin
        // Captured SETUP phase
        t_start = $time;
        waits   = 0;

        // Advance into ACCESS and count wait cycles until PREADY==1
        do begin
          @(vif.mon_cb);
          if (vif.mon_cb.psel && vif.mon_cb.penable && !vif.mon_cb.pready) begin
            waits++;
          end
        end while (vif.presetn && !(vif.mon_cb.psel && vif.mon_cb.penable && vif.mon_cb.pready));

        if (!vif.presetn) continue;

        tr             = apb_seq_item::type_id::create("mon_item");
        tr.pwrite      = vif.mon_cb.pwrite;
        tr.paddr       = vif.mon_cb.paddr;
        tr.pwdata      = vif.mon_cb.pwdata;
        tr.pstrb       = vif.mon_cb.pstrb;
        tr.pprot       = vif.mon_cb.pprot;
        tr.prdata      = vif.mon_cb.prdata;
        tr.pslverr     = vif.mon_cb.pslverr;
        tr.wait_cycles    = waits;
        tr.txn_start_time = t_start;
        tr.txn_end_time   = $time;

        txn_mon_cnt++;
        `uvm_info("APB_MON", $sformatf("Observed #%0d: %s", txn_mon_cnt, tr.convert2string()), UVM_LOW)
        ap.write(tr);
      end
    end
  endtask

endclass

`endif
