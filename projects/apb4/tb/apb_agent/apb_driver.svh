//------------------------------------------------------------------------------
// File: tb/apb_agent/apb_driver.svh
// Description: AMBA APB4 Master Driver (SETUP -> ACCESS -> WAIT handling)
//------------------------------------------------------------------------------
`ifndef APB_DRIVER_SVH
`define APB_DRIVER_SVH

class apb_driver extends uvm_driver #(apb_seq_item);
  `uvm_component_utils(apb_driver)

  virtual apb_if   vif;
  apb_agent_config cfg;
  int              txn_driven_cnt;

  function new(string name = "apb_driver", uvm_component parent = null);
    super.new(name, parent);
    cfg            = null;
    txn_driven_cnt = 0;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(apb_agent_config)::get(this, "", APB_AGENT_CFG_KEY, cfg)) begin
      `uvm_fatal("NOCFG", "Failed to get apb_agent_config from uvm_config_db")
    end
    vif = cfg.vif;
    if (vif == null) begin
      `uvm_fatal("NOVIF", "Virtual interface apb_if is null in apb_driver")
    end
  endfunction

  virtual task drive_idle_defaults();
    if (!vif.presetn) begin
      vif.psel    <= 1'b0;
      vif.penable <= 1'b0;
      vif.pwrite  <= 1'b0;
      vif.paddr   <= 8'h00;
      vif.pwdata  <= 32'h0000_0000;
      vif.pstrb   <= 4'h0;
      vif.pprot   <= 3'b000;
      return;
    end
    vif.psel    <= 1'b0;
    vif.penable <= 1'b0;
    vif.pwrite  <= 1'b0;
    vif.paddr   <= 8'h00;
    vif.pwdata  <= 32'h0000_0000;
    vif.pstrb   <= 4'h0;
    vif.pprot   <= 3'b000;
  endtask

  virtual task drive_transfer(apb_seq_item tr, bit prev_keep_psel);
    int wait_cnt;
    if (!vif.presetn) begin
      wait (vif.presetn === 1'b1);
    end
    // Wait requested idle cycles unless continuing a back-to-back burst
    if (!prev_keep_psel) begin
      for (int unsigned i = 0; i < tr.idle_cycles; i++) begin
        @(vif.drv_cb);
      end
      // Extra edge if we came from reset or idle without waiting above
      if (tr.idle_cycles == 0) begin
        @(vif.drv_cb);
      end
    end

    // SETUP phase
    tr.txn_start_time   = $time;
    vif.drv_cb.psel    <= 1'b1;
    vif.drv_cb.penable <= 1'b0;
    vif.drv_cb.pwrite  <= tr.pwrite;
    vif.drv_cb.paddr   <= tr.paddr;
    vif.drv_cb.pwdata  <= tr.pwdata;
    vif.drv_cb.pstrb   <= tr.pwrite ? tr.pstrb : 4'h0;
    vif.drv_cb.pprot   <= tr.pprot;

    // Transition to ACCESS phase on next clock edge
    @(vif.drv_cb);
    vif.drv_cb.penable <= 1'b1;

    // Wait for PREADY high
    wait_cnt = 0;
    do begin
      @(vif.drv_cb);
      wait_cnt++;
    end while (!vif.drv_cb.pready);

    // Sample response on completion edge
    tr.wait_cycles = wait_cnt - 1;
    tr.prdata       = vif.drv_cb.prdata;
    tr.pslverr      = vif.drv_cb.pslverr;
    tr.txn_end_time = $time;
    txn_driven_cnt++;

    `uvm_info("APB_DRV", $sformatf("Driven #%0d: %s", txn_driven_cnt, tr.convert2string()), UVM_HIGH)

    // Return to IDLE unless caller marked next transfer back-to-back
    if (!tr.keep_psel_next) begin
      vif.drv_cb.psel    <= 1'b0;
      vif.drv_cb.penable <= 1'b0;
      vif.drv_cb.pstrb   <= 4'h0;
    end
  endtask

  virtual task run_phase(uvm_phase phase);
    bit prev_keep;
    super.run_phase(phase);
    prev_keep = 1'b0;
    drive_idle_defaults();
    wait (vif.presetn === 1'b1);
    @(vif.drv_cb);

    forever begin
      seq_item_port.get_next_item(req);
      drive_transfer(req, prev_keep);
      prev_keep = req.keep_psel_next;
      seq_item_port.item_done();
    end
  endtask

endclass

`endif
