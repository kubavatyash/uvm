//------------------------------------------------------------------------------
// File: tb/test/ahb_full_test.svh
// Description: Combined AHB4 regression test (directed + burst + error + random)
//------------------------------------------------------------------------------
`ifndef AHB_FULL_TEST_SVH
`define AHB_FULL_TEST_SVH

class ahb_full_test extends ahb_base_test;
  `uvm_component_utils(ahb_full_test)

  function new(string name = "ahb_full_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    ahb_directed_seq dir_seq;
    ahb_random_seq   rnd_seq;
    super.run_phase(phase);
    phase.phase_done.set_drain_time(this, 40ns);
    phase.raise_objection(this, "ahb_full_test directed and random sequences");

    dir_seq = ahb_directed_seq::type_id::create("dir_seq");
    dir_seq.start(m_env.m_ahb_agent.m_sequencer);

    rnd_seq = ahb_random_seq::type_id::create("rnd_seq");
    rnd_seq.num_txns = 12;
    rnd_seq.start(m_env.m_ahb_agent.m_sequencer);

    phase.drop_objection(this, "ahb_full_test directed and random sequences");
  endtask

endclass

`endif
