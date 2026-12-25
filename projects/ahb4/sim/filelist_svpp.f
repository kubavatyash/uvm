//------------------------------------------------------------------------------
// SV++ 1.12.0 (Microsoft Store build) filelist
// Uses tb/svpp_compat because Store build sets SVPP_ENABLE_CRAVE=OFF and
// SVPP_ENABLE_FC4SC=OFF.
//------------------------------------------------------------------------------
+define+SVPP_COMPAT
+incdir+tb/svpp_compat
+incdir+tb/ahb_agent
+incdir+tb/ahb_seq
+incdir+tb/env
+incdir+tb/test

tb/svpp_compat/uvm_svpp_pkg.sv
rtl/ahb4_slave_dut.sv
tb/ahb_agent/ahb_if.sv
tb/ahb_agent/ahb_agent_pkg.sv
tb/ahb_seq/ahb_seq_pkg.sv
tb/env/ahb_env_pkg.sv
tb/test/ahb_test_pkg.sv
tb/top/hdl_top.sv
tb/top/hvl_top.sv
tb/top/tb_top.sv
