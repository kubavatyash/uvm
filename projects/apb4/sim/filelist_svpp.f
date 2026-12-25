//------------------------------------------------------------------------------
// SV++ 1.12.0 (Microsoft Store build) filelist
// Uses tb/svpp_compat because Store build sets SVPP_ENABLE_CRAVE=OFF and
// SVPP_ENABLE_FC4SC=OFF.
//------------------------------------------------------------------------------
+define+SVPP_COMPAT
+incdir+tb/svpp_compat
+incdir+tb/apb_agent
+incdir+tb/apb_seq
+incdir+tb/env
+incdir+tb/test

tb/svpp_compat/uvm_svpp_pkg.sv
rtl/apb4_slave_dut.sv
tb/apb_agent/apb_if.sv
tb/apb_agent/apb_agent_pkg.sv
tb/apb_seq/apb_seq_pkg.sv
tb/env/apb_env_pkg.sv
tb/test/apb_test_pkg.sv
tb/top/hdl_top.sv
tb/top/hvl_top.sv
tb/top/tb_top.sv
