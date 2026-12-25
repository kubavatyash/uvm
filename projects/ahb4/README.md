# AMBA AHB4 UVM Cookbook Testbench (SV++ 1.12.0 & Standard UVM 1.2)

Complete AMBA AHB verification environment structured according to the **Siemens Verification Academy UVM Cookbook** guidelines (dual-top `hdl_top`/`hvl_top`, configuration objects, reusable active/passive agent, analysis ports, self-checking golden scoreboard, functional coverage subscriber, 12 SVA protocol assertions, and directed + burst + constrained-random sequences).

> **AMBA Naming Note:** ARM's official AHB specifications are AMBA 3 AHB-Lite (IHI 0033A) and AMBA 5 AHB (IHI 0033C); there is no formally numbered "AHB4" specification. Following the common verification naming convention alongside APB4/AXI4, this project implements the pipelined 32-bit AHB-Lite / AMBA 5 AHB core signal set (`HSEL`, `HADDR`, `HTRANS`, `HWRITE`, `HSIZE`, `HBURST`, `HPROT[3:0]`, `HMASTLOCK`, `HWDATA`, `HRDATA`, `HREADY`/`HREADYOUT`, and 2-cycle `HRESP`).

## Dual-Mode Compatibility (SV++ 1.12.0 Store Build vs Standard UVM 1.2)

The Microsoft Store `svpp.exe` 1.12.0 build compiles with `SVPP_ENABLE_CRAVE=OFF` and `SVPP_ENABLE_FC4SC=OFF`, so unmodified Accellera `uvm_pkg.sv` cannot compile directly. Minimal `` `ifdef SVPP_COMPAT `` guards support both modes from one codebase:

| Mode | Filelist | Description |
| :--- | :--- | :--- |
| **SV++ 1.12.0 Store** | [sim/filelist_svpp.f](sim/filelist_svpp.f) | Uses `tb/svpp_compat/uvm_svpp_pkg.sv` + `$urandom_range` + manual functional coverage bins. Runs natively in `svpp.exe` with full SVA, VCD, and FST waveform output. |
| **Standard UVM 1.2** | [sim/filelist_uvm.f](sim/filelist_uvm.f) | Uses unmodified Accellera `uvm_pkg.sv`, `rand`/`constraint`, and native IEEE 1800 `covergroup`/`cross`. Ready for Questa, VCS, Xcelium, or CRAVE+FC4SC-enabled SV++. |

## Directory Structure

```text
projects/ahb4/
├── .svlang-lint/
│   └── waivers.json               # Documented waivers (4 entries)
├── rtl/
│   └── ahb4_slave_dut.sv          # Synthesizable pipelined AHB subordinate (8 CSRs + 224B SRAM)
├── tb/
│   ├── svpp_compat/
│   │   ├── uvm_svpp_macros.svh    # UVM 1.2 macros for SV++ Store build
│   │   └── uvm_svpp_pkg.sv        # Lightweight UVM 1.2 runtime (factory, config_db, TLM, phases, objections)
│   ├── ahb_agent/
│   │   ├── ahb_if.sv              # AHB interface, clocking blocks, decode signals, 12 SVA assertions
│   │   ├── ahb_seq_item.svh       # Single & up to 16-beat burst transaction item
│   │   ├── ahb_agent_config.svh   # Active/passive & coverage configuration
│   │   ├── ahb_sequencer.svh      # uvm_sequencer #(ahb_seq_item)
│   │   ├── ahb_driver.svh         # Pipelined manager driver (bursts, BUSY, waits, 2-cyc ERROR abort, b2b RAW)
│   │   ├── ahb_monitor.svh        # Passive pipelined bus monitor publishing 1 item per completed data phase
│   │   ├── ahb_coverage_monitor.svh # Functional coverage subscriber (42 bins / cross)
│   │   ├── ahb_agent.svh          # Active/passive agent wiring
│   │   └── ahb_agent_pkg.sv       # Config keys, protocol encodings, burst/wrap address helpers
│   ├── ahb_seq/
│   │   ├── ahb_base_seq.svh       # Reusable do_write / do_read / do_burst_write / do_burst_read helpers
│   │   ├── ahb_directed_seq.svh   # 8-stage directed suite (lanes, lock, RAW, INCR/WRAP4/8/16, BUSY, waits, errors)
│   │   ├── ahb_random_seq.svh     # Constrained-random single & burst traffic sequence
│   │   └── ahb_seq_pkg.sv
│   ├── env/
│   │   ├── ahb_env_config.svh     # Env configuration object
│   │   ├── ahb_scoreboard.svh     # Self-checking golden register + SRAM reference model
│   │   ├── ahb_env.svh            # Connects agent.ap -> scoreboard
│   │   └── ahb_env_pkg.sv
│   ├── test/
│   │   ├── ahb_base_test.svh      # Config setup + topology printing
│   │   ├── ahb_directed_test.svh
│   │   ├── ahb_random_test.svh
│   │   ├── ahb_full_test.svh      # Combined directed + burst + error + random regression test
│   │   └── ahb_test_pkg.sv
│   └── top/
│       ├── hdl_top.sv             # Clock, reset, ahb_if, HREADY=HREADYOUT, DUT, config_db vif set
│       ├── hvl_top.sv             # Calls run_test()
│       └── tb_top.sv              # Single-root wrapper instantiating hdl_top and hvl_top
└── sim/
    ├── filelist_svpp.f
    ├── filelist_uvm.f
    └── run_svpp.ps1               # Build, simulate, emit VCD/FST/log/stats JSON
```

## DUT Address Map (`ahb4_slave_dut.sv`)

| Offset | Name | Access | Reset | Notes |
| :--- | :--- | :--- | :--- | :--- |
| `0x00` | `CTRL` | RW | `0x0000_0001` | `[0]` enable, `[1]` irq_en, `[3:2]` extra wait states (`0..3`); always 0-wait |
| `0x04` | `STATUS` | RO | `0xA55A_0000` | `[15:8]` err_cnt, `[7:0]` txn_cnt; writes return 2-cycle `HRESP=ERROR` |
| `0x08` | `DATA0` | RW | `0x0000_0000` | Supports `BYTE` / `HALFWORD` / `WORD` lane masking |
| `0x0C` | `DATA1` | RW | `0x0000_0000` | Supports `BYTE` / `HALFWORD` / `WORD` lane masking |
| `0x10` | `SCRATCH` | RW | `0x1234_5678` | Supports `BYTE` / `HALFWORD` / `WORD` lane masking |
| `0x14` | `SEC_KEY` | PRIV RW | `0x0000_0000` | Requires `HPROT[1] == 1` (Privileged); user access returns 2-cycle `HRESP=ERROR` |
| `0x18` | `CFG_A` | RW | `0x0000_0000` | Supports `BYTE` / `HALFWORD` / `WORD` lane masking |
| `0x1C` | `CFG_B` | RW | `0x0000_0000` | Supports `BYTE` / `HALFWORD` / `WORD` lane masking |
| `0x20`–`0xFF` | `SRAM` | RW | `0x0000_0000` | 56 × 32-bit words (224B) for `INCR`/`WRAP` 4/8/16 bursts & `BUSY` cycles |

**2-cycle `HRESP=ERROR` Triggers:** unsupported `HSIZE` (`> 3'b010`), unaligned `HALFWORD`/`WORD` address, out-of-range address (`> 0xFF`), write to RO `STATUS` (`0x04`–`0x07`), or unprivileged access to `SEC_KEY` (`0x14`–`0x17`, `HPROT[1] == 0`).

## Running Simulations

```powershell
# Run from projects/ahb4 (full regression with VCD & FST waveforms)
powershell -ExecutionPolicy Bypass -File sim\run_svpp.ps1 -TestName ahb_full_test -Seed 42

# Individual tests
svpp -f sim/filelist_svpp.f --top tb_top +UVM_TESTNAME=ahb_directed_test --seed 1 --vcd sim/ahb4_dir.vcd
svpp -f sim/filelist_svpp.f --top tb_top +UVM_TESTNAME=ahb_random_test --seed 7 --vcd sim/ahb4_rnd.vcd
```

Latest `ahb_full_test` (`--seed 42`) results:
- **Scoreboard:** `197 PASS / 0 FAIL` (9 expected 2-cycle `HRESP=ERROR` beats, including mid-burst abort at `0x100`)
- **Monitor / Driver:** `73 bursts`, `197 beats`, `5 BUSY cycles`
- **SVA Assertions:** `12` concurrent properties, `1,048 PASS / 0 FAIL`
- **Functional Coverage:** `100.0%` bin coverage (`RD/WR`, `NONSEQ/SEQ`, `BUSY`, `BYTE/HALF/WORD/BAD`, all 8 `HBURST` types, all 8 CSRs + `SRAM` + `OOB`, `HPROT[1]`, `HMASTLOCK`, `OKAY/ERROR`, `0W/1W/2W/3+W`, and `dir × resp` cross)
- **UVM Reports:** `229 UVM_INFO / 0 WARNING / 0 ERROR / 0 FATAL` (`end_time = 3,706 ns`)

## Static Analysis (`svlang 0.10.5`)

Verified cleanly in both modes with [`.svlang-lint/waivers.json`](.svlang-lint/waivers.json) (auto-discovered by `svlang lint`):

| Mode | `svlang check` | `svlang lint` | Waived |
| :--- | :--- | :--- | :--- |
| **`SVPP_COMPAT`** (`sim/filelist_svpp.f`) | 0E / 0W | **0E / 0W / 0I** | 16 (`SVL-RND-002` ×14, `UVM-SEQ-021` ×1, `UVM-FAC-007` ×1) |
| **Accellera UVM 1.2** (`sim/filelist_uvm.f`) | 0E / 0W | **0E / 0W / 0I** | 1 (`SVL-COV-001` ×1) |
| **RTL only** (`rtl/ahb4_slave_dut.sv`) | 0E / 0W | **0E / 0W / 0I** | 0 (`--preset all`: 0E / 0W / 51I style hints) |

```powershell
# Run from projects/ahb4
svlang lint -f sim/filelist_svpp.f -top tb_top
svlang lint +incdir+<UVM_HOME> <UVM_HOME>/uvm_pkg.sv -f sim/filelist_uvm.f -top tb_top
```

Full before/after comparison report: [../../docs/ahb4/index.html](../../docs/ahb4/index.html)

## Viewing Waveforms in SV++ Studio

```powershell
svpp studio open "C:\Users\ykuba\Projects\uvm\projects\ahb4\sim\ahb4_tb.vcd"
svpp studio zoom fit
```
