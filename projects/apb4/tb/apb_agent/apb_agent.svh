//------------------------------------------------------------------------------
// File: tb/apb_agent/apb_agent.svh
// Description: UVM Cookbook APB4 Agent (Active or Passive)
//------------------------------------------------------------------------------
`ifndef APB_AGENT_SVH
`define APB_AGENT_SVH

class apb_agent extends uvm_agent;
  `uvm_component_utils(apb_agent)

  apb_agent_config                  cfg;
  apb_sequencer                     m_sequencer;
  apb_driver                        m_driver;
  apb_monitor                       m_monitor;
  apb_coverage_monitor              m_coverage_monitor;
  uvm_analysis_port #(apb_seq_item) ap;

  function new(string name = "apb_agent", uvm_component parent = null);
    super.new(name, parent);
    cfg = null;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(apb_agent_config)::get(this, "", APB_AGENT_CFG_KEY, cfg)) begin
      `uvm_fatal("NOCFG", "Failed to get apb_agent_config in apb_agent")
    end
    m_monitor = apb_monitor::type_id::create("m_monitor", this);
    if (cfg.has_coverage) begin
      m_coverage_monitor = apb_coverage_monitor::type_id::create("m_coverage_monitor", this);
    end
    if (cfg.active == UVM_ACTIVE) begin
      m_sequencer = apb_sequencer::type_id::create("m_sequencer", this);
      m_driver    = apb_driver::type_id::create("m_driver", this);
    end
  endfunction

  virtual function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    ap = m_monitor.ap;
    if (cfg.has_coverage) begin
      m_monitor.ap.connect(m_coverage_monitor.analysis_export);
    end
    if (cfg.active == UVM_ACTIVE) begin
`ifdef SVPP_COMPAT
      m_driver.seq_item_port = m_sequencer;
`else
      m_driver.seq_item_port.connect(m_sequencer.seq_item_export);
`endif
    end
  endfunction

endclass

`endif
