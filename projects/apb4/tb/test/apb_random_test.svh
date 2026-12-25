//------------------------------------------------------------------------------
// File: tb/test/apb_random_test.svh
// Description: Constrained-random APB4 test
//------------------------------------------------------------------------------
`ifndef APB_RANDOM_TEST_SVH
`define APB_RANDOM_TEST_SVH

class apb_random_test extends apb_base_test;
  `uvm_component_utils(apb_random_test)

  function new(string name = "apb_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_random_seq seq;
    super.run_phase(phase);
    phase.phase_done.set_drain_time(this, 40ns);
    phase.raise_objection(this, "apb_random_seq");
    seq = apb_random_seq::type_id::create("seq");
    seq.num_txns = 20;
    seq.start(m_env.m_apb_agent.m_sequencer);
    phase.drop_objection(this, "apb_random_seq");
  endtask

endclass

`endif
