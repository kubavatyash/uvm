//------------------------------------------------------------------------------
// File: tb/ahb_agent/ahb_agent.svh
// Description: UVM Cookbook AHB4 Agent (Active or Passive)
//------------------------------------------------------------------------------
`ifndef AHB_AGENT_SVH
`define AHB_AGENT_SVH

class ahb_agent extends uvm_agent;
  `uvm_component_utils(ahb_agent)

  ahb_agent_config                  cfg;
  ahb_sequencer                     m_sequencer;
  ahb_driver                        m_driver;
  ahb_monitor                       m_monitor;
  ahb_coverage_monitor              m_coverage_monitor;
  uvm_analysis_port #(ahb_seq_item) ap;

  function new(string name = "ahb_agent", uvm_component parent = null);
    super.new(name, parent);
    cfg = null;
  endfunction

  virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(ahb_agent_config)::get(this, "", AHB_AGENT_CFG_KEY, cfg)) begin
      `uvm_fatal("NOCFG", "Failed to get ahb_agent_config in ahb_agent")
    end
    m_monitor = ahb_monitor::type_id::create("m_monitor", this);
    if (cfg.has_coverage) begin
      m_coverage_monitor = ahb_coverage_monitor::type_id::create("m_coverage_monitor", this);
    end
    if (cfg.active == UVM_ACTIVE) begin
      m_sequencer = ahb_sequencer::type_id::create("m_sequencer", this);
      m_driver    = ahb_driver::type_id::create("m_driver", this);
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
