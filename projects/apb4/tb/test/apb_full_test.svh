//------------------------------------------------------------------------------
// File: tb/test/apb_full_test.svh
// Description: Combined APB4 regression test (directed + error + random)
//------------------------------------------------------------------------------
`ifndef APB_FULL_TEST_SVH
`define APB_FULL_TEST_SVH

class apb_full_test extends apb_base_test;
  `uvm_component_utils(apb_full_test)

  function new(string name = "apb_full_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    apb_directed_seq dir_seq;
    apb_random_seq   rnd_seq;
    super.run_phase(phase);
    phase.phase_done.set_drain_time(this, 40ns);
    phase.raise_objection(this, "apb_full_test directed and random sequences");

    dir_seq = apb_directed_seq::type_id::create("dir_seq");
    dir_seq.start(m_env.m_apb_agent.m_sequencer);

    rnd_seq = apb_random_seq::type_id::create("rnd_seq");
    rnd_seq.num_txns = 12;
    rnd_seq.start(m_env.m_apb_agent.m_sequencer);

    phase.drop_objection(this, "apb_full_test directed and random sequences");
  endtask

endclass

`endif
