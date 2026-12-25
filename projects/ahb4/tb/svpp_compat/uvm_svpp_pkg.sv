//------------------------------------------------------------------------------
// File: tb/svpp_compat/uvm_svpp_pkg.sv
// Description: Lightweight UVM 1.2 runtime subset for SV++ 1.12.0 Store builds
//              compiled with SVPP_ENABLE_CRAVE=OFF and SVPP_ENABLE_FC4SC=OFF.
//              Implements the UVM Cookbook building blocks:
//                - Factory (uvm_object_registry, uvm_component_registry)
//                - uvm_config_db #(T)
//                - uvm_object, uvm_transaction, uvm_sequence_item
//                - uvm_sequence, uvm_sequencer, uvm_driver (blocking handshake)
//                - uvm_component, uvm_monitor, uvm_agent, uvm_scoreboard,
//                  uvm_subscriber, uvm_env, uvm_test
//                - uvm_analysis_port, uvm_analysis_imp, uvm_tlm_analysis_fifo
//                - uvm_phase with objection tracking & full UVM phase ordering
//                - UVM report messaging & summary table
//------------------------------------------------------------------------------
`ifndef UVM_SVPP_PKG_SV
`define UVM_SVPP_PKG_SV

`timescale 1ns/1ps
`include "uvm_svpp_macros.svh"

package uvm_pkg;

  typedef enum int {
    UVM_NONE   = 0,
    UVM_LOW    = 100,
    UVM_MEDIUM = 200,
    UVM_HIGH   = 300,
    UVM_FULL   = 400,
    UVM_DEBUG  = 500
  } uvm_verbosity;

  typedef enum bit {
    UVM_PASSIVE = 1'b0,
    UVM_ACTIVE  = 1'b1
  } uvm_active_passive_enum;

  // Global report counters and verbosity
  int uvm_report_pkg_verbosity = UVM_MEDIUM;
  int uvm_info_count    = 0;
  int uvm_warning_count = 0;
  int uvm_error_count   = 0;
  int uvm_fatal_count   = 0;

  function automatic void uvm_report_info(string id, string msg, int verb, string fname, int lineno);
    uvm_info_count++;
    $display("UVM_INFO %s(%0d) @ %0t: [%s] %s", fname, lineno, $time, id, msg);
  endfunction

  function automatic void uvm_report_warning(string id, string msg, string fname, int lineno);
    uvm_warning_count++;
    $display("UVM_WARNING %s(%0d) @ %0t: [%s] %s", fname, lineno, $time, id, msg);
  endfunction

  function automatic void uvm_report_error(string id, string msg, string fname, int lineno);
    uvm_error_count++;
    $display("UVM_ERROR %s(%0d) @ %0t: [%s] %s", fname, lineno, $time, id, msg);
  endfunction

  function automatic void uvm_report_fatal(string id, string msg, string fname, int lineno);
    uvm_fatal_count++;
    $display("UVM_FATAL %s(%0d) @ %0t: [%s] %s", fname, lineno, $time, id, msg);
    $finish;
  endfunction

  // Forward declarations
  typedef class uvm_object;
  typedef class uvm_component;
  typedef class uvm_phase;

  //----------------------------------------------------------------------------
  // Base uvm_object
  //----------------------------------------------------------------------------
  class uvm_object;
    protected string m_name;

    function new(string name = "");
      m_name = name;
    endfunction

    virtual function string get_name();
      return m_name;
    endfunction

    virtual function string get_full_name();
      return m_name;
    endfunction

    virtual function string get_type_name();
      return "uvm_object";
    endfunction

    virtual function string convert2string();
      return m_name;
    endfunction

    virtual function void do_copy(uvm_object rhs);
    endfunction

    virtual function void copy(uvm_object rhs);
      if (rhs != null) do_copy(rhs);
    endfunction

    virtual function uvm_object create(string name = "");
      return null;
    endfunction

    virtual function uvm_object clone();
      uvm_object tmp;
      tmp = create(m_name);
      if (tmp != null) tmp.copy(this);
      return tmp;
    endfunction
  endclass

  //----------------------------------------------------------------------------
  // Factory wrapper interfaces
  //----------------------------------------------------------------------------
  class uvm_object_wrapper;
    virtual function uvm_object create_object(string name = "");
      return null;
    endfunction
    virtual function uvm_component create_component(string name, uvm_component parent);
      return null;
    endfunction
    virtual function string get_type_name();
      return "";
    endfunction
  endclass

  class uvm_factory;
    static uvm_object_wrapper m_type_names[string];

    static function void register_type(uvm_object_wrapper w);
      if (w != null && w.get_type_name() != "") begin
        m_type_names[w.get_type_name()] = w;
      end
    endfunction

    static function uvm_component create_component_by_name(
      string requested_type_name,
      string name,
      uvm_component parent
    );
      if (m_type_names.exists(requested_type_name)) begin
        return m_type_names[requested_type_name].create_component(name, parent);
      end
      uvm_report_fatal("BDTYP",
        $sformatf("Requested test/component type '%s' not registered in factory", requested_type_name),
        "uvm_svpp_pkg.sv", 0);
      return null;
    endfunction
  endclass

  class uvm_object_registry #(type T = uvm_object, string Tname = "<unknown>") extends uvm_object_wrapper;
    typedef uvm_object_registry #(T, Tname) this_type;
    static this_type me = get();

    static function this_type get();
      if (me == null) begin
        me = new();
        uvm_factory::register_type(me);
      end
      return me;
    endfunction

    virtual function string get_type_name();
      return Tname;
    endfunction

    virtual function uvm_object create_object(string name = "");
      T obj = new(name);
      return obj;
    endfunction

    static function T create(string name = "", uvm_component parent = null, string contxt = "");
      T obj = new(name);
      return obj;
    endfunction
  endclass

  class uvm_component_registry #(type T = uvm_component, string Tname = "<unknown>") extends uvm_object_wrapper;
    typedef uvm_component_registry #(T, Tname) this_type;
    static this_type me = get();

    static function this_type get();
      if (me == null) begin
        me = new();
        uvm_factory::register_type(me);
      end
      return me;
    endfunction

    virtual function string get_type_name();
      return Tname;
    endfunction

    virtual function uvm_component create_component(string name, uvm_component parent);
      T comp = new(name, parent);
      return comp;
    endfunction

    static function T create(string name, uvm_component parent, string contxt = "");
      T comp = new(name, parent);
      return comp;
    endfunction
  endclass

  //----------------------------------------------------------------------------
  // uvm_objection & uvm_phase with objection and drain-time tracking
  //----------------------------------------------------------------------------
  class uvm_objection extends uvm_object;
    time m_drain_time;

    function new(string name = "objection");
      super.new(name);
      m_drain_time = 0;
    endfunction

    virtual function void set_drain_time(uvm_object obj = null, time drain = 0);
      m_drain_time = drain;
    endfunction

    virtual function time get_drain_time(uvm_object obj = null);
      return m_drain_time;
    endfunction
  endclass

  class uvm_phase extends uvm_object;
    int           m_objection_count;
    uvm_objection phase_done;

    function new(string name = "run");
      super.new(name);
      m_objection_count = 0;
      phase_done        = new({name, "_done"});
    endfunction

    virtual function void raise_objection(uvm_object obj = null, string description = "", int count = 1);
      m_objection_count += count;
    endfunction

    virtual function void drop_objection(uvm_object obj = null, string description = "", int count = 1);
      m_objection_count -= count;
      if (m_objection_count < 0) m_objection_count = 0;
    endfunction

    virtual task wait_done();
      // Let fork'd run_phases raise initial objections before polling
      #1ns;
      while (m_objection_count > 0) begin
        #1ns;
      end
      if (phase_done.get_drain_time() > 0) begin
        #(phase_done.get_drain_time());
      end
    endtask
  endclass

  //----------------------------------------------------------------------------
  // uvm_component with full hierarchy & phase hooks
  //----------------------------------------------------------------------------
  class uvm_component extends uvm_object;
    uvm_component m_parent;
    uvm_component m_children[$];

    function new(string name = "", uvm_component parent = null);
      super.new(name);
      m_parent = parent;
      if (m_parent != null) begin
        m_parent.m_children.push_back(this);
      end
    endfunction

    virtual function uvm_component get_parent();
      return m_parent;
    endfunction

    virtual function string get_full_name();
      if (m_parent == null || m_parent.get_full_name() == "") begin
        return m_name;
      end
      return {m_parent.get_full_name(), ".", m_name};
    endfunction

    virtual function void build_phase(uvm_phase phase);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
    endfunction

    virtual function void end_of_elaboration_phase(uvm_phase phase);
    endfunction

    virtual function void start_of_simulation_phase(uvm_phase phase);
    endfunction

    virtual task run_phase(uvm_phase phase);
    endtask

    virtual function void extract_phase(uvm_phase phase);
    endfunction

    virtual function void check_phase(uvm_phase phase);
    endfunction

    virtual function void report_phase(uvm_phase phase);
    endfunction

    virtual function void final_phase(uvm_phase phase);
    endfunction

    // Recursive phase traversal
    function void do_build(uvm_phase phase);
      build_phase(phase);
      foreach (m_children[i]) begin
        m_children[i].do_build(phase);
      end
    endfunction

    function void do_connect(uvm_phase phase);
      foreach (m_children[i]) begin
        m_children[i].do_connect(phase);
      end
      connect_phase(phase);
    endfunction

    function void do_end_of_elab(uvm_phase phase);
      foreach (m_children[i]) begin
        m_children[i].do_end_of_elab(phase);
      end
      end_of_elaboration_phase(phase);
    endfunction

    function void do_start_of_sim(uvm_phase phase);
      foreach (m_children[i]) begin
        m_children[i].do_start_of_sim(phase);
      end
      start_of_simulation_phase(phase);
    endfunction

    task do_run(uvm_phase phase);
      fork
        run_phase(phase);
      join_none
      foreach (m_children[i]) begin
        m_children[i].do_run(phase);
      end
    endtask

    function void do_extract(uvm_phase phase);
      foreach (m_children[i]) begin
        m_children[i].do_extract(phase);
      end
      extract_phase(phase);
    endfunction

    function void do_check(uvm_phase phase);
      foreach (m_children[i]) begin
        m_children[i].do_check(phase);
      end
      check_phase(phase);
    endfunction

    function void do_report(uvm_phase phase);
      foreach (m_children[i]) begin
        m_children[i].do_report(phase);
      end
      report_phase(phase);
    endfunction

    function void do_final(uvm_phase phase);
      foreach (m_children[i]) begin
        m_children[i].do_final(phase);
      end
      final_phase(phase);
    endfunction

    function void print_topology_rec(int depth);
      string spaces = "                                ";
      string pad;
      pad = (depth > 0) ? spaces.substr(0, ((depth * 2) > 32 ? 31 : (depth * 2 - 1))) : "";
      uvm_report_info("UVMTOP", $sformatf("  %s%s (%s)", pad, m_name, get_type_name()), UVM_LOW, "uvm_svpp_pkg.sv", 0);
      foreach (m_children[i]) begin
        m_children[i].print_topology_rec(depth + 1);
      end
    endfunction

    function void print_topology();
      uvm_report_info("UVMTOP", "UVM testbench topology:", UVM_LOW, "uvm_svpp_pkg.sv", 0);
      print_topology_rec(0);
    endfunction
  endclass

  //----------------------------------------------------------------------------
  // uvm_config_db #(T) with wildcard-friendly lookup
  //----------------------------------------------------------------------------
  class uvm_config_db #(type T = int);
    static T m_vals[string];
    static string m_keys[$];
    static string m_fields[$];

    static function string make_key(uvm_component cntxt, string inst_name, string field_name);
      string scope;
      if (cntxt == null || cntxt.get_full_name() == "") begin
        scope = inst_name;
      end else if (inst_name == "") begin
        scope = cntxt.get_full_name();
      end else begin
        scope = {cntxt.get_full_name(), ".", inst_name};
      end
      return {scope, "::", field_name};
    endfunction

    static function bit match_glob(string pattern, string text);
      if (pattern == "*" || pattern == "") return 1'b1;
      if (pattern == text) return 1'b1;
      // Handle leading/trailing wildcard patterns used in UVM Cookbook
      if (pattern.len() >= 2 && pattern.substr(pattern.len()-1, pattern.len()-1) == "*") begin
        string pfx = pattern.substr(0, pattern.len()-2);
        if (text.len() >= pfx.len() && text.substr(0, pfx.len()-1) == pfx) return 1'b1;
      end
      if (pattern.len() >= 2 && pattern.substr(0, 0) == "*") begin
        string sfx = pattern.substr(1, pattern.len()-1);
        if (text.len() >= sfx.len() && text.substr(text.len()-sfx.len(), text.len()-1) == sfx) return 1'b1;
      end
      return 1'b0;
    endfunction

    static function void set(uvm_component cntxt, string inst_name, string field_name, T value);
      string scope;
      string k;
      if (cntxt == null || cntxt.get_full_name() == "") begin
        scope = inst_name;
      end else if (inst_name == "") begin
        scope = cntxt.get_full_name();
      end else begin
        scope = {cntxt.get_full_name(), ".", inst_name};
      end
      k = {scope, "::", field_name};
      m_vals[k] = value;
      m_keys.push_back(scope);
      m_fields.push_back(field_name);
    endfunction

    static function bit get(uvm_component cntxt, string inst_name, string field_name, output T value);
      string target_scope;
      string exact_k;
      if (cntxt == null || cntxt.get_full_name() == "") begin
        target_scope = inst_name;
      end else if (inst_name == "") begin
        target_scope = cntxt.get_full_name();
      end else begin
        target_scope = {cntxt.get_full_name(), ".", inst_name};
      end
      exact_k = {target_scope, "::", field_name};
      if (m_vals.exists(exact_k)) begin
        value = m_vals[exact_k];
        return 1'b1;
      end
      // Search most-recently-set matching entry
      for (int i = m_keys.size() - 1; i >= 0; i--) begin
        if (m_fields[i] == field_name && match_glob(m_keys[i], target_scope)) begin
          string mk = {m_keys[i], "::", m_fields[i]};
          value = m_vals[mk];
          return 1'b1;
        end
      end
      return 1'b0;
    endfunction
  endclass

  //----------------------------------------------------------------------------
  // TLM Analysis Ports / Imps / FIFOs
  //----------------------------------------------------------------------------
  class uvm_analysis_subscriber_base #(type T = uvm_object) extends uvm_object;
    function new(string name = "");
      super.new(name);
    endfunction
    virtual function void write(T t);
    endfunction
  endclass

  class uvm_analysis_imp #(type T = uvm_object, type IMP = uvm_component) extends uvm_analysis_subscriber_base #(T);
    IMP m_imp;
    function new(string name = "", IMP imp = null);
      super.new(name);
      m_imp = imp;
    endfunction
    virtual function void write(T t);
      if (m_imp != null) m_imp.write(t);
    endfunction
  endclass

  class uvm_analysis_port #(type T = uvm_object) extends uvm_object;
    uvm_analysis_subscriber_base #(T) m_subs[$];

    function new(string name = "", uvm_component parent = null);
      super.new(name);
    endfunction

    virtual function void connect(uvm_analysis_subscriber_base #(T) sub);
      if (sub != null) m_subs.push_back(sub);
    endfunction

    virtual function void write(T t);
      foreach (m_subs[i]) begin
        m_subs[i].write(t);
      end
    endfunction
  endclass

  class uvm_tlm_analysis_fifo #(type T = uvm_object, int DEPTH = 64) extends uvm_component;
    typedef uvm_tlm_analysis_fifo #(T, DEPTH) this_type;
    uvm_analysis_imp #(T, this_type) analysis_export;
    mailbox #(T) m_mb;

    function new(string name = "", uvm_component parent = null);
      super.new(name, parent);
      analysis_export = new("analysis_export", this);
      m_mb = new(DEPTH);
    endfunction

    virtual function void write(T t);
      if (!m_mb.try_put(t)) begin
        uvm_report_warning("TLM_FIFO", "Analysis FIFO is full; dropping transaction", "uvm_svpp_pkg.sv", 0);
      end
    endfunction

    virtual task get(output T t);
      m_mb.get(t);
    endtask

    virtual function bit try_get(output T t);
      return (m_mb.try_get(t) != 0);
    endfunction

    virtual function int used();
      return m_mb.num();
    endfunction
  endclass

  //----------------------------------------------------------------------------
  // Sequence items, Sequencer, Sequence, Driver
  //----------------------------------------------------------------------------
  class uvm_transaction extends uvm_object;
    function new(string name = "");
      super.new(name);
    endfunction
  endclass

  class uvm_sequence_item extends uvm_transaction;
    function new(string name = "");
      super.new(name);
    endfunction
  endclass

  class uvm_sequencer #(type REQ = uvm_sequence_item) extends uvm_component;
    `uvm_component_param_utils(uvm_sequencer #(REQ))
    mailbox #(REQ) req_mb;
    semaphore      done_sem;
    semaphore      arb_sem;

    function new(string name = "", uvm_component parent = null);
      super.new(name, parent);
      req_mb   = new(1);
      done_sem = new(0);
      arb_sem  = new(1);
    endfunction

    task put_req(REQ req);
      req_mb.put(req);
    endtask

    task wait_done();
      done_sem.get(1);
    endtask

    task get_next_item(output REQ req);
      req_mb.get(req);
    endtask

    function void item_done();
      done_sem.put(1);
    endfunction
  endclass

  class uvm_sequence_base extends uvm_object;
    function new(string name = "");
      super.new(name);
    endfunction
  endclass

  class uvm_sequence #(type REQ = uvm_sequence_item) extends uvm_sequence_base;
    uvm_sequencer #(REQ) m_sequencer;

    function new(string name = "");
      super.new(name);
    endfunction

    virtual task body();
    endtask

    virtual task start(uvm_sequencer #(REQ) seqr, uvm_sequence_base parent_seq = null);
      m_sequencer = seqr;
      body();
    endtask

    virtual task start_item(REQ item);
      if (m_sequencer == null) begin
        uvm_report_fatal("NULLSEQR", "start_item called with null sequencer", "uvm_svpp_pkg.sv", 0);
      end
      m_sequencer.arb_sem.get(1);
    endtask

    virtual task finish_item(REQ item);
      m_sequencer.put_req(item);
      m_sequencer.wait_done();
      m_sequencer.arb_sem.put(1);
    endtask
  endclass

  class uvm_driver #(type REQ = uvm_sequence_item) extends uvm_component;
    uvm_sequencer #(REQ) seq_item_port;
    REQ req;

    function new(string name = "", uvm_component parent = null);
      super.new(name, parent);
    endfunction
  endclass

  //----------------------------------------------------------------------------
  // Standard UVM component base classes
  //----------------------------------------------------------------------------
  class uvm_monitor extends uvm_component;
    function new(string name = "", uvm_component parent = null);
      super.new(name, parent);
    endfunction
  endclass

  class uvm_agent extends uvm_component;
    uvm_active_passive_enum is_active = UVM_ACTIVE;
    function new(string name = "", uvm_component parent = null);
      super.new(name, parent);
    endfunction
  endclass

  class uvm_scoreboard extends uvm_component;
    function new(string name = "", uvm_component parent = null);
      super.new(name, parent);
    endfunction
  endclass

  class uvm_subscriber #(type T = uvm_object) extends uvm_component;
    uvm_analysis_imp #(T, uvm_subscriber #(T)) analysis_export;
    function new(string name = "", uvm_component parent = null);
      super.new(name, parent);
      analysis_export = new("analysis_export", this);
    endfunction
    virtual function void write(T t);
    endfunction
  endclass

  class uvm_env extends uvm_component;
    function new(string name = "", uvm_component parent = null);
      super.new(name, parent);
    endfunction
  endclass

  class uvm_test extends uvm_component;
    function new(string name = "", uvm_component parent = null);
      super.new(name, parent);
    endfunction
  endclass

  //----------------------------------------------------------------------------
  // Root & run_test()
  //----------------------------------------------------------------------------
  class uvm_root extends uvm_component;
    `uvm_component_utils(uvm_root)
    function new(string name = "", uvm_component parent = null);
      super.new(name, parent);
    endfunction
  endclass

  uvm_root uvm_top = uvm_root::type_id::create("", null);

  function automatic void uvm_print_report_summary();
    $display("");
    $display("--- UVM Report Summary ---");
    $display("** Report counts by severity");
    $display("UVM_INFO    : %0d", uvm_info_count);
    $display("UVM_WARNING : %0d", uvm_warning_count);
    $display("UVM_ERROR   : %0d", uvm_error_count);
    $display("UVM_FATAL   : %0d", uvm_fatal_count);
    if (uvm_error_count == 0 && uvm_fatal_count == 0) begin
      $display("TEST VERDICT: PASS");
    end else begin
      $display("TEST VERDICT: FAIL");
    end
  endfunction

  task automatic run_test(string test_name = "");
    string selected_test;
    uvm_component test_comp;
    uvm_phase build_ph;
    uvm_phase conn_ph;
    uvm_phase eoe_ph;
    uvm_phase sos_ph;
    uvm_phase run_ph;
    uvm_phase ext_ph;
    uvm_phase chk_ph;
    uvm_phase rpt_ph;
    uvm_phase fin_ph;

    selected_test = test_name;
    if (!$value$plusargs("UVM_TESTNAME=%s", selected_test)) begin
      selected_test = test_name;
    end
    if (selected_test == "") begin
      uvm_report_fatal("NOTEST", "No test specified via run_test() or +UVM_TESTNAME", "uvm_svpp_pkg.sv", 0);
    end

    $display("UVM_INFO @ %0t: [RNTST] Running test %s...", $time, selected_test);
    test_comp = uvm_factory::create_component_by_name(selected_test, "uvm_test_top", uvm_top);

    build_ph = new("build");
    conn_ph  = new("connect");
    eoe_ph   = new("end_of_elaboration");
    sos_ph   = new("start_of_simulation");
    run_ph   = new("run");
    ext_ph   = new("extract");
    chk_ph   = new("check");
    rpt_ph   = new("report");
    fin_ph   = new("final");

    test_comp.do_build(build_ph);
    test_comp.do_connect(conn_ph);
    test_comp.do_end_of_elab(eoe_ph);
    test_comp.do_start_of_sim(sos_ph);
    test_comp.do_run(run_ph);
    run_ph.wait_done();
    test_comp.do_extract(ext_ph);
    test_comp.do_check(chk_ph);
    test_comp.do_report(rpt_ph);
    test_comp.do_final(fin_ph);

    uvm_print_report_summary();
    $finish;
  endtask

endpackage

`endif
