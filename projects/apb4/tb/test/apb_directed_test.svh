//------------------------------------------------------------------------------
// File: tb/test/apb_directed_test.svh
// Description: Directed APB4 test
//------------------------------------------------------------------------------
`ifndef APB_DIRECTED_TEST_SVH
`define APB_DIRECTED_TEST_SVH

class apb_directed_test extends apb_base_test;
  `uvm_component_utils(apb_directed_test)

  function new(string name = "apb_directed_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_directed_seq seq;
    super.run_phase(phase);
    phase.phase_done.set_drain_time(this, 40ns);
    phase.raise_objection(this, "apb_directed_seq");
    seq = apb_directed_seq::type_id::create("seq");
    seq.start(m_env.m_apb_agent.m_sequencer);
    phase.drop_objection(this, "apb_directed_seq");
  endtask

endclass

`endif
