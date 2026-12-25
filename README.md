# Universal Verification Methodology (UVM)

SystemVerilog and **IEEE 1800.2 / Accellera UVM 1.2** verification projects, testbenches, protocol assertions (SVA), and static-analysis reports.

## Projects

| Project | Protocol / Scope | Coverage & SVA | `svlang` Lint (`0.10.5`) | Report |
| :--- | :--- | :--- | :--- | :--- |
| [apb4](projects/apb4/) | AMBA APB4 (IHI 0024C) subordinate DUT & UVM Cookbook testbench (`SVPP_COMPAT` + UVM 1.2) | 100.0% bin cov, 9 SVA (448/448 pass) | **0E / 0W / 0I** (both modes; documented waivers) | [HTML Report](docs/apb4/index.html) |
| [ahb4](projects/ahb4/) | AMBA AHB-Lite / AMBA 5 AHB core ("AHB4") pipelined subordinate DUT & UVM Cookbook testbench (`SVPP_COMPAT` + UVM 1.2) | 100.0% bin cov, 12 SVA (1,048/1,048 pass) | **0E / 0W / 0I** (both modes; documented waivers) | [HTML Report](docs/ahb4/index.html) |

## Repository Layout

```text
uvm/
├── .gitignore          # Excludes generated waveforms, logs, stats, and lint caches
├── LICENSE             # Apache License 2.0
├── NOTICE
├── README.md
├── docs/
│   ├── apb4/
│   │   └── index.html  # Self-contained svlang lint & UVM 1.2 comparison report
│   └── ahb4/
│       └── index.html  # Self-contained svlang lint & UVM 1.2 comparison report
└── projects/
    ├── apb4/           # Self-contained APB4 UVM Cookbook verification environment
    │   ├── .svlang-lint/waivers.json
    │   ├── rtl/
    │   ├── tb/
    │   └── sim/
    └── ahb4/           # Self-contained AHB4 UVM Cookbook verification environment
        ├── .svlang-lint/waivers.json
        ├── rtl/
        ├── tb/
        └── sim/
```

## License

Licensed under the [Apache License 2.0](LICENSE).
