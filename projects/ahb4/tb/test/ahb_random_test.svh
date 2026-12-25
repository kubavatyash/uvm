//------------------------------------------------------------------------------
// File: tb/test/ahb_random_test.svh
// Description: Constrained-random AHB4 test
//------------------------------------------------------------------------------
`ifndef AHB_RANDOM_TEST_SVH
`define AHB_RANDOM_TEST_SVH

class ahb_random_test extends ahb_base_test;
  `uvm_component_utils(ahb_random_test)

  function new(string name = "ahb_random_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_random_seq seq;
    super.run_phase(phase);
    phase.phase_done.set_drain_time(this, 40ns);
    phase.raise_objection(this, "ahb_random_seq");
    seq = ahb_random_seq::type_id::create("seq");
    seq.num_txns = 20;
    seq.start(m_env.m_ahb_agent.m_sequencer);
    phase.drop_objection(this, "ahb_random_seq");
  endtask

endclass

`endif
