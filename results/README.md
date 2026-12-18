# Results: `bslice` final QoR

All numbers below were read from ICC2 O-2018.06-SP1 reports (`report_qor -summary`,
`report_timing -significant_digits 3`, `report_constraints -all_violators`) during the project.
The raw `.rpt` files and the design database (`nlib/`) are not in this repository.
"Final" means the result inside ICC2 (ICC2 extraction and timer). No StarRC or PrimeTime signoff was run.

## 1. Final block: `bslice_routeOpt.nlib:bslice.design`

Reopened block, full re-extraction of 101 419 nets with SI (`TIM-123`).

| Metric | Value |
|---|---|
| Setup, `ss_Cmax_m40c_func` / `_test` (worst corner, temperature inversion) | WNS 0.00 / TNS 0.00 / NVE 0, worst path **+0.004 ns** |
| Setup, `ss_Cmax_125c_func` | **+0.02 ns**, TNS 0, NVE 0 |
| Hold, all scenarios | worst **+0.011 ns** (125 °C, path into SRAM), NVE 0 |
| Max transition | **0** violations |
| Max capacitance | **21** violations (open, see section 4) |
| Cell Area (netlist) | 484 260.58 (487 328.10 with physical-only cells) |
| Leaf cells / nets | 91 842 / 101 422 (101 419 detail routed) |
| Abstract (`bslice.abstract`) | 9 568 leaf cells (−89.58 %), 5 957 nets with parasitics, 7 488 coupling-cap pairs |

Closest setup paths (−40 °C, every cell on the path is already LVT):

| Path | Slack (ns) |
|---|:-:|
| `bslice_post/s2_op1_reg[2][11]` → `bslice_post/s3_op1_reg[3][63]` | +0.004 |
| `bslice_pre/s1_op2_reg[2][2]` → `bslice_post/s2_op2_reg[1][15]` | +0.008 |
| `bslice_pre/s1_op1_reg[0][31]` → `bslice_post/s2_op1_reg[3][15]` | +0.010 |

Closest hold paths (125 °C):

| Path | Slack (ns) |
|---|:-:|
| `bslice_sram/ram_in_op1_r_reg[129]` → `sram[13]_ram/I[1]` | +0.011 |
| `ram_in_op1_r_reg[161]` → `sram[14]_ram/I[1]` | +0.041 |
| `ram_in_op1_r_reg[128]` → `sram[13]_ram/I[0]` | +0.053 |

## 2. Starting point after step 08 (`route_opt` × 2)

```
Context                   WNS     TNS    NVE
ss_Cmax_125c_func (Setup) 0.00    0.00    0
ss_Cmax_m40c_func (Setup) -0.03  -0.11   10
ss_Cmax_m40c_test (Setup) -0.03  -0.11   10
Design (Hold)             0.01    0.00    0      (hold m40c +0.08)
Cell Area (netlist)       484260.58
```

Turning SI off in memory gave −0.00 / −0.00 / 1, so most of the deficit was crosstalk delta
(about 0.050 ns on the worst path).

## 3. QoR timeline

| Milestone | 125 °C setup WNS | −40 °C setup WNS / TNS / NVE | Hold WNS | Max tran | Note |
|---|:-:|:-:|:-:|:-:|---|
| First placement run | — | −8.15 | — | — | |
| Placement before SRAM buffer fix | −2.11 | −5.53 / −2376.55 / 711 | — | — | SRAM tri-state outputs not buffered, 9 910 DRC nets |
| After `final_opto` (512 buffers) | −0.04 | −0.68 / −172.15 / 482 | — | — | 96 DRC nets |
| Placement signed off (`refine_opt`) | +0.04 | −0.24 / −43.23 / 380 | — | 7 | all from `oeb_reg`; fixed later by CCD at CTS |
| After 08 (`route_opt` × 2) | 0.00 | −0.03 / −0.11 / 10 | +0.01 | 0 | SI off → −0.00 / 1 |
| ECO: Vt swap of 10 cells | 0.00 | −0.03 / −0.08 / 5 | +0.01 | 0 | 5 balanced "wall" paths left |
| Capture buffer 1 + Vt swaps | — | −0.02 / −0.05 / 4 | +0.01 | 0 | |
| Capture buffer 2 | — | −0.00 / −0.00 / 1 | +0.01 | 0 | |
| **Capture buffer 3** | 0.00 | **0.00 / 0.00 / 0** | +0.01 | 0 | saved `routeOpt_timing_met` |
| Margin push | +0.02 | +0.01 / 0 / 0 | +0.011 | 0 | worst setup +0.006 |
| **Final (reopened, full extraction)** | **+0.02** | **0.00 / 0.00 / 0** (worst +0.004) | **+0.011** | **0** | Cell Area 484 260.58 |

CTS, post-CTS and route QoR were not recorded in the notes, so they are not listed.

## 4. Open item: 21 `max_capacitance` violations

Present in both `ss_Cmax_m40c_func` and `_test` and already there before the ECO
(none of the 21 nets touches an ECO cell). `report_qor -summary` does not show them;
use `report_constraints -all_violators -max_capacitance`.

| # | Net | Driver | Limit | Actual | Slack |
|:-:|---|---|:-:|:-:|:-:|
| 1 | `ZBUF_480` | NBUFFX32_RVT | 168.00 | 192.50 | −24.50 |
| 2 | `HFSNET_3906` | NBUFFX32_LVT | 168.00 | 189.28 | −21.28 |
| 3 | `ZBUF_426` | NBUFFX32_RVT | 168.00 | 185.22 | −17.22 |
| 4 | `sram_out_net_472` (fanout 132) | NBUFFX32_LVT | 168.00 | 184.74 | −16.74 |
| 5 | `bslice_post/ZBUF_186` | NBUFFX32 | 168.00 | 181.54 | −13.54 |
| 6 | `bslice_post/ZBUF_222` | NBUFFX32 | 168.00 | 178.32 | −10.32 |
| 7 | `HFSNET_3405` | NBUFFX32 | 168.00 | 176.89 | −8.89 |
| 8 | `HFSNET_2860` | NBUFFX32 | 168.00 | 176.71 | −8.71 |
| 9 | `bslice_post/ZBUF_130` | NBUFFX32 | 168.00 | 174.94 | −6.94 |
| 10 | `bslice_post/HFSNET_3877` | NBUFFX32 | 168.00 | 173.88 | −5.88 |
| 11 | `bslice_post/ZBUF_183` | NBUFFX32 | 168.00 | 172.49 | −4.49 |
| 12 | `HFSNET_3866` | NBUFFX32 | 168.00 | 171.41 | −3.41 |
| 13 | `ZBUF_464` | NBUFFX32 | 168.00 | 170.65 | −2.65 |
| 14 | `ZBUF_353` | NBUFFX16 | 82.00 | 83.93 | −1.93 |
| 15 | `bslice_post/HFSNET_2883` | NBUFFX32 | 168.00 | 169.84 | −1.84 |
| 16 | `bslice_post/ZBUF_157` | NBUFFX32 | 168.00 | 169.65 | −1.65 |
| 17 | `bslice_post/net_APSLS_116115` | FADDX1_LVT | 8.00 | 9.56 | −1.56 |
| 18 | `bslice_post/ZBUF_424` | NBUFFX32 | 168.00 | 169.28 | −1.28 |
| 19 | `HFSNET_2698` | NBUFFX32 | 168.00 | 168.98 | −0.98 |
| 20 | `bslice_post/N461225` | FADDX1_LVT | 8.00 | 8.16 | −0.16 |
| 21 | `ZBUF_263` | NBUFFX32 | 168.00 | 168.02 | −0.02 |

Planned fix (not done): upsize the two FADDX1 drivers to FADDX2_LVT; split the load of the 19 nets
driven by the largest buffer with `add_buffer` + `legalize_placement -cells` +
`route_eco -reroute modified_nets_only -nets <net>`, one net at a time on a `save_block -as` copy,
because the setup margin is only +0.004 ns.
