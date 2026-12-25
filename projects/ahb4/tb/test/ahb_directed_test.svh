//------------------------------------------------------------------------------
// File: tb/test/ahb_directed_test.svh
// Description: Directed AHB4 test
//------------------------------------------------------------------------------
`ifndef AHB_DIRECTED_TEST_SVH
`define AHB_DIRECTED_TEST_SVH

class ahb_directed_test extends ahb_base_test;
  `uvm_component_utils(ahb_directed_test)

  function new(string name = "ahb_directed_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_directed_seq seq;
    super.run_phase(phase);
    phase.phase_done.set_drain_time(this, 40ns);
    phase.raise_objection(this, "ahb_directed_seq");
    seq = ahb_directed_seq::type_id::create("seq");
    seq.start(m_env.m_ahb_agent.m_sequencer);
    phase.drop_objection(this, "ahb_directed_seq");
  endtask

endclass

`endif
