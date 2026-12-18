# bslice: Block-Level Place & Route with UPF Power Gating (Synopsys ICC2, SAED32 nm 1P9M)

Full place-and-route of the `bslice` block in **Synopsys IC Compiler II O-2018.06-SP1**, from netlist import to a
post-route database with **0 setup and 0 hold violations on all 3 MCMM scenarios**, followed by manual
post-route timing closure with **capture-side useful skew**.

Mini project 1 of the Physical Design course, FPT University HCMC. Nov 2026 – Dec 2026.

| | |
|---|---|
| Block | `bslice`, a slice of the ORCA workshop design: `bslice_pre` and `bslice_post` (multiplier, pipeline registers `s1/s2/s3`) and `bslice_sram` |
| Size | 91 842 leaf cells (final), 16 × `SRAMLP1RW64x32`, die 1744.3 × 628.8 µm |
| Low power | UPF power gating: **1 197 power switches** (`HEAD2X16_HVT`), **512 isolation cells**, supplies `VDD_LOW` (always-on, 0.75 V) and `VDD_LOW_SW` (switched) |
| Clock | `SYS_CLK`, 5.10 ns (≈ 196 MHz) |
| MCMM | `ss_Cmax_125c_func`, `ss_Cmax_m40c_func`, `ss_Cmax_m40c_test`. **Temperature inversion**: −40 °C is the setup-critical corner |
| Routing | M1–M9 + MRDL |
| Environment | ICC2 in a VMware VM, ~4.7 GB RAM, 1 core |

## Final result (inside ICC2)

| Check | Result |
|---|---|
| Setup, −40 °C (func + test) | **WNS 0.00 / TNS 0 / NVE 0**, worst path +0.004 ns |
| Setup, 125 °C | **+0.02 ns**, NVE 0 |
| Hold | **+0.011 ns**, NVE 0 |
| Max transition | **0** |
| Max capacitance | **21 violations, open** (see Limitations) |
| Cell area (netlist) | 484 260.58, unchanged by the post-route ECO |

Full numbers, QoR timeline and the max-cap list: [`results/README.md`](results/README.md).

```
-40C setup WNS (ns)
placement  -8.15 -> -5.53 -> -0.68 -> -0.24 | route_opt -0.03 (10) | Vt ECO -0.03 (5) | useful skew 0.00 (0) | final +0.004
```

## Flow

```mermaid
flowchart LR
  A[01 import<br/>netlist + UPF] --> B[02 floorplan<br/>16 SRAM placed]
  B --> C[03 powerplan<br/>M1-M9 mesh<br/>1197 switches]
  C --> D[04 placement<br/>512 SRAM out buffers]
  D --> E[05 CTS<br/>CCD]
  E --> F[06 post-CTS<br/>hold fix]
  F --> G[07 route]
  G --> H[08 route_opt x2]
  H --> I[Manual ECO<br/>Vt swap + useful skew]
  I --> J[09 chip finish<br/>not run yet]
```

| Step | What I added or fixed | Status |
|---|---|---|
| 01 import | — | done |
| 02 floorplan | Hard-coded positions of the 16 SRAMs; shifted the macro block twice (Python sweep) so every macro edge clears every strap by ≥ 1 µm | done |
| 03 powerplan | Own replacement for `generate_pg_script` (missing in O-2018.06); SRAM power-pin hookup; 1 197 switches on a 53 × 23 grid with a via staircase to `VDDG`; rail blockage around macros; floating-wire cleanup | done |
| 04 placement | 512 buffers on tri-state SRAM outputs; `fix_vddg.tcl` (MV-009); `refine_opt` | done |
| 05 CTS | CCD pulled `oeb_reg` clock earlier, cleared all 380 placement violations | done |
| 06 post-CTS | hold fixing, `mark_clock_trees -fix_sinks -dont_touch` | done |
| 07 route | secondary-PG route fixed to `VDD_LOW` | done |
| 08 route_opt | `route_opt` × 2 | done |
| ECO | 10-cell Vt swap, capture-side useful skew on 3 leaf clock buffers, same-footprint Vt swaps, hold margin | done |
| 09 chip finish | filler, ICV DRC, metal fill, export | **not run** |

## Three problems and how they were solved

### 1. Power switches on ICC2 2018 (step 03)

- ICC2 O-2018.06 has no `generate_pg_script`, so I wrote a replacement: it reads the course StrapConfig/ViaConfig
  file and writes the `create_pg_*` / `set_pg_strategy` / `compile_pg` commands ([`scripts/pg_gen`](scripts/pg_gen)).
- `compile_pg` does not cut the M1 rail at a power switch, and `check_pg_drc` does not flag a rail shorted to a cell pin.
  The switch `VDD` pin is the switched output and touches the `VDD_LOW_SW` rail; `VDDG` is the always-on input.
  I first had them the wrong way round, then fixed it.
- Final method: 1 197 switches on a 53 × 23 grid computed to avoid other-net straps, M4 `VDD_LOW` straps aligned to
  the switches, and an M4 → VIA3 → M3 → VIA2 → M2 → VIA1 staircase onto each `VDDG` pin.
  The experiments that led there are in [`scripts/power_switch_trials`](scripts/power_switch_trials).

| Run | Change | VSS floating wires | `VDD_LOW_SW` floating wires | Macros missing `VDD_LOW_SW` | PG DRC |
|---|---|:-:|:-:|:-:|:-:|
| R1 | baseline | 33 | 232 | 16 | 4 |
| R2 | `-keep_dash` | 257 | 235 | 16 | 3 |
| R5 | macro shift 1 + macro pin hookup | 46 | 229 | 2 | 15 |
| R6 | macro shift 2 | 33 | 235 | 3 (per-pin check) | 3 |

### 2. Tri-state SRAM outputs (step 04)

- Placement started at **WNS −5.53 ns** at −40 °C with 9 910 DRC nets.
- `check_bufferability` reported *"The net is tri-state"* on the SRAM `O[*]` nets, so ICC2 would not buffer them.
- Fix: before `place_opt`, `add_buffer` an `NBUFFX8_LVT` on each of the **512 single-driver `O` pins**
  (`-filter "direction==out"` keeps the 16 `OEB` pins out).
- Result: −0.68 after `final_opto`, **−0.24 / 380 NVE** after `refine_opt`. Every remaining path started at `oeb_reg`, whose
  `D` input comes from an unconstrained port, so CCD at CTS could pull its clock earlier and cleared all 380.

### 3. The post-route "wall" (ECO after step 08)

- After `route_opt`: −0.03 / −0.11 / 10. Same-footprint RVT → LVT on 10 cells fixed 5.
- The last 5 endpoints formed a **wall**: 5 startpoints within 0.003 ns of each other, merging at one node, all LVT.
  Speeding up one branch only moved the worst path to a parallel branch.
- Ruled out with measurements: data-path upsizing made it worse (−0.03 / 5 → −0.08 / 28); removing the INVX4 → INVX16
  pair would break transition on a 576 µm wire; the launch-side buffers were already the largest LVT.
- **`route_eco` broke timing** (5 → 56 violations, 534 DRC) because by default it repairs DRC on the whole design.
  A same-footprint Vt swap opens no net, so it needs no `route_eco`.
- **Fix: capture-side useful skew.** Launch and capture split only at the last leaf clock buffer. Swapping the 3 capture
  leaf buffers `NBUFFX32_LVT → NBUFFX32_RVT` (same 6.384 µm width) delays the capture clock by about 0.06 ns.
  Hold into those flops had +0.71 to +1.15 ns of margin. The s2 → s3 paths this exposed were fixed by same-footprint
  Vt swaps, using a loop that only swaps when the old and new widths match (`SDFFX1_HVT` is wider than `_RVT`).
- Result: **0.00 / 0.00 / 0** on all 3 scenarios, no cell moved, no reroute, cell area unchanged.

## Repository layout

```
README.md
results/README.md            final QoR, timeline, report excerpts, max-cap list
scripts/README.md            what each script does and what was changed
scripts/03_powerplan_design.tcl
scripts/04_placement_design.tcl
scripts/pg_gen/              generate_pg_script replacement for ICC2 O-2018.06
scripts/power_switch_trials/ power-switch experiments on nlib copies
scripts/diag/                read-only diagnosis scripts
scripts/eco/                 post-route ECO, steps 01-05 in order
docs/project_notes_vi.md     full engineering notes (Vietnamese)
docs/placement_timing_report_vi.md   placement-stage timing report (Vietnamese)
```

## Limitations and next steps

- **21 `max_capacitance` violations remain** (both −40 °C modes). They existed before the ECO. 19 nets are driven by the
  largest buffer, so the fix is load splitting with `add_buffer` + local `route_eco`, which risks the +0.004 ns margin.
  Not done yet; waiting for the instructor to confirm whether capacitance is in scope.
- **Step 09 (chip finish) not run**: no filler, ICV DRC, metal fill or GDS export yet.
- Final open-net count on `bslice.design` was not re-measured. The course brief lists DRC, short, open, antenna and
  low power as out of scope. The design still keeps the switches, ISO cells and UPF.
- "Final" is ICC2's own extraction and timer (GBA). No StarRC/PrimeTime signoff.
- The 08-step block was overwritten by `save_block -as bslice`; the intermediate `routeOpt_timing_met` block was kept.
- Raw report files, logs and the database are not in the repository.

## Not included (licensing)

SAED32 PDK/EDK and libraries, ICV runsets, the Synopsys Reference Methodology (`rm_setup/`), the course netlist, SDC
and UPF (`Data_In/`), the instructor's base scripts, and design databases. Only my own scripts, notes and results
are published. See `.gitignore`.

Related: [ICC2 lab flow on ORCA_TOP](https://github.com/The-Beacrox/ICC2-PnR-Flow-ORCA_TOP).

---

**Tóm tắt (VI):** Chạy full flow PnR cho block `bslice` (91 842 leaf cell ở bản cuối, 16 SRAM, 1197 power switch, 512 ISO, 196 MHz)
bằng ICC2 O-2018.06 trên SAED32. Đã sạch setup/hold/transition trên cả 3 scenario trong ICC2 (setup xấu nhất +0.004 ns,
hold +0.011 ns) nhờ useful skew phía capture làm tay. Còn mở: 21 lỗi max capacitance và bước 09 chưa chạy.
Ghi chép chi tiết: [`docs/project_notes_vi.md`](docs/project_notes_vi.md).
