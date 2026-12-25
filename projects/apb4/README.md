# AMBA APB4 UVM Cookbook Testbench (SV++ 1.12.0 & Standard UVM 1.2)

Complete AMBA APB4 (IHI 0024C) verification environment structured according to the **Siemens Verification Academy UVM Cookbook** guidelines (dual-top `hdl_top`/`hvl_top`, configuration objects, reusable active/passive agent, analysis ports, self-checking scoreboard, functional coverage subscriber, SVA protocol assertions, and directed + constrained-random sequences).

## Important Note on SV++ 1.12.0 (Microsoft Store Build)

The installed `svpp.exe` 1.12.0 (`svlang.SV_1.12.0.0_x64__tfgfwz6wvn21e`) bundles Accellera UVM 1.2 (`share\uvm`) and UVM 2020 (`share\uvm2020`), **but** this Windows Store binary is compiled with:
- `SVPP_ENABLE_CRAVE=OFF` (`error[E2004]` on `rand`, `constraint`, `randomize()`)
- `SVPP_ENABLE_FC4SC=OFF` (`error[E2004]` on `covergroup`, `coverpoint`)

Because unmodified Accellera `uvm_pkg.sv` uses `rand`, `constraint`, and `randomize()` internally, this repository provides **dual-mode compatibility** with minimal `` `ifdef SVPP_COMPAT `` guards:

| Mode | Filelist | Description |
| :--- | :--- | :--- |
| **SV++ 1.12.0 Store** | [sim/filelist_svpp.f](sim/filelist_svpp.f) | Uses `tb/svpp_compat/uvm_svpp_pkg.sv` + `$urandom_range` + manual functional coverage bins. Runs natively in `svpp.exe` with full SVA, VCD, and FST waveform output. |
| **Standard UVM 1.2** | [sim/filelist_uvm.f](sim/filelist_uvm.f) | Uses unmodified Accellera `uvm_pkg.sv`, `rand`/`constraint`, and native IEEE 1800 `covergroup`/`cross`. Ready for Questa, VCS, Xcelium, or CRAVE+FC4SC-enabled SV++. |

## Directory Structure

```text
projects/apb4/
├── .svlang-lint/
│   └── waivers.json               # Documented waivers (4 entries)
├── rtl/
│   └── apb4_slave_dut.sv          # Synthesizable APB4 subordinate (8 x 32-bit regs, PSTRB, PPROT, wait states, PSLVERR)
├── tb/
│   ├── svpp_compat/
│   │   ├── uvm_svpp_macros.svh    # UVM 1.2 macros for SV++ Store build
│   │   └── uvm_svpp_pkg.sv        # Lightweight UVM 1.2 runtime (factory, config_db, TLM, phases, objections)
│   ├── apb_agent/
│   │   ├── apb_if.sv              # APB4 interface, clocking blocks, modports, 9 SVA protocol assertions
│   │   ├── apb_seq_item.svh       # APB4 transaction item
│   │   ├── apb_agent_config.svh   # Active/passive & coverage configuration
│   │   ├── apb_sequencer.svh      # uvm_sequencer #(apb_seq_item)
│   │   ├── apb_driver.svh         # SETUP -> ACCESS -> WAIT pin-level master driver (supports back-to-back)
│   │   ├── apb_monitor.svh        # Passive bus monitor publishing completed txns via analysis_port
│   │   ├── apb_coverage_monitor.svh # Functional coverage subscriber
│   │   ├── apb_agent.svh          # Active/passive agent wiring
│   │   └── apb_agent_pkg.sv
│   ├── apb_seq/
│   │   ├── apb_base_seq.svh       # Reusable do_write / do_read tasks
│   │   ├── apb_directed_seq.svh   # Reset, full WR/RD, PSTRB, 1/2/3 wait states, back-to-back, PPROT & PSLVERR
│   │   ├── apb_random_seq.svh     # Constrained-random traffic sequence
│   │   └── apb_seq_pkg.sv
│   ├── env/
│   │   ├── apb_env_config.svh     # Env configuration object
│   │   ├── apb_scoreboard.svh     # Self-checking golden register model
│   │   ├── apb_env.svh            # Connects agent.ap -> scoreboard
│   │   └── apb_env_pkg.sv
│   ├── test/
│   │   ├── apb_base_test.svh      # Config setup + topology printing
│   │   ├── apb_directed_test.svh
│   │   ├── apb_random_test.svh
│   │   ├── apb_full_test.svh      # Directed + error + random regression test
│   │   └── apb_test_pkg.sv
│   └── top/
│       ├── hdl_top.sv             # Clock, reset, apb_if, DUT, config_db vif set
│       ├── hvl_top.sv             # Calls run_test()
│       └── tb_top.sv              # Single-root wrapper instantiating hdl_top and hvl_top
└── sim/
    ├── filelist_svpp.f
    ├── filelist_uvm.f
    └── run_svpp.ps1               # Build, simulate, emit VCD/FST/log/stats JSON
```

## DUT Register Map (`apb4_slave_dut.sv`)

| Offset | Name | Access | Reset | Notes |
| :--- | :--- | :--- | :--- | :--- |
| `0x00` | `CTRL` | RW | `0x0000_0001` | `[0]` enable, `[1]` irq_en, `[3:2]` extra wait states (`0..3`) |
| `0x04` | `STATUS` | RO | `0xA55A_0000` | `[15:8]` err_cnt, `[7:0]` txn_cnt; write returns `PSLVERR=1` |
| `0x08` | `DATA0` | RW | `0x0000_0000` | Full `PSTRB[3:0]` byte-lane masking |
| `0x0C` | `DATA1` | RW | `0x0000_0000` | Full `PSTRB[3:0]` byte-lane masking |
| `0x10` | `SCRATCH` | RW | `0x1234_5678` | Full `PSTRB[3:0]` byte-lane masking |
| `0x14` | `SEC_KEY` | PRIV RW | `0x0000_0000` | Requires `PPROT[0] == 1`; unprivileged access returns `PSLVERR=1` |
| `0x18` | `CFG_A` | RW | `0x0000_0000` | Full `PSTRB[3:0]` byte-lane masking |
| `0x1C` | `CFG_B` | RW | `0x0000_0000` | Full `PSTRB[3:0]` byte-lane masking |

## Running Simulations

```powershell
# Run from projects/apb4 (full regression with VCD & FST waveforms)
powershell -ExecutionPolicy Bypass -File sim\run_svpp.ps1 -TestName apb_full_test -Seed 42

# Individual tests
svpp -f sim/filelist_svpp.f --top tb_top +UVM_TESTNAME=apb_directed_test --vcd sim/apb4_dir.vcd
svpp -f sim/filelist_svpp.f --top tb_top +UVM_TESTNAME=apb_random_test --seed 7 --vcd sim/apb4_rnd.vcd
```

## Static Analysis (`svlang 0.10.5`)

Verified cleanly in both modes with [`.svlang-lint/waivers.json`](.svlang-lint/waivers.json) (auto-discovered by `svlang lint`):

| Mode | `svlang check` | `svlang lint` | Waived |
| :--- | :--- | :--- | :--- |
| **`SVPP_COMPAT`** (`sim/filelist_svpp.f`) | 0E / 0W | **0E / 0W / 0I** | 9 (`SVL-RND-002` ×7, `UVM-SEQ-021` ×1, `UVM-FAC-007` ×1) |
| **Accellera UVM 1.2** (`sim/filelist_uvm.f`) | 0E / 0W | **0E / 0W / 0I** | 1 (`SVL-COV-001` ×1) |
| **RTL only** (`rtl/apb4_slave_dut.sv`) | 0E / 0W | **0E / 0W / 0I** | 0 (`--preset all`: 0E / 0W / 22I style hints) |

```powershell
# Run from projects/apb4
svlang lint -f sim/filelist_svpp.f -top tb_top
svlang lint +incdir+<UVM_HOME> <UVM_HOME>/uvm_pkg.sv -f sim/filelist_uvm.f -top tb_top
```

Full before/after comparison report: [../../docs/apb4/index.html](../../docs/apb4/index.html)

## Viewing Waveforms in SV++ Studio

```powershell
svpp studio open "C:\Users\ykuba\Projects\uvm\projects\apb4\sim\apb4_tb.vcd"
svpp studio zoom fit
```
