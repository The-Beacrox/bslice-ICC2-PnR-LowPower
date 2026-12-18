# Scripts

Only scripts I wrote or modified are here. The instructor's base flow (steps 01–09, built on the
Synopsys Reference Methodology), `rm_setup/`, the SAED32 libraries and the course netlist/UPF/SDC are
not published. Comments inside the scripts are in Vietnamese without diacritics, as typed in the VM.

## Flow stage scripts (modified copies of the course flow)

| File | Stage | What I changed |
|---|---|---|
| `03_powerplan_design.tcl` | 03 powerplan | Places 1 197 `HEAD2X16_HVT` power switches on a 53 × 23 grid (coordinates computed to avoid other-net straps); M1 rail blockage 0.5 µm around the 16 SRAMs; calls my `generate_pg_script` replacement; clears VSS M2/M4 pieces over SRAM power pins and connects all 16 SRAMs; "via staircase" M4 → VIA3 → M3 → VIA2 → M2 → VIA1 to reach each switch `VDDG` pin; removes floating PG wires; final PG checks |
| `04_placement_design.tcl` | 04 placement | Marked `[SUA 1..6]` in the file. Main fix `[SUA 6]`: inserts 512 `NBUFFX8_LVT` on single-driver SRAM `O[*]` pins, because ICC2 will not buffer a tri-state net. Also `fix_vddg.tcl` for MV-009, `save_block` after each `place_opt` phase, an option removed that O-2018.06 does not have |

Changes to other stages that are not published as files (see `docs/project_notes_vi.md`, section 7):
- 02 floorplan: absolute positions of the 16 SRAMs hard-coded (4 × 4 grid on the left edge), shifted twice so every macro edge clears every M5 strap by ≥ 1 µm.
- 07 route: secondary-PG `route_group` fixed to `VDD_LOW` (the course script used `VDD_HIGH` from ORCA_TOP).

## `pg_gen/`

| File | Purpose |
|---|---|
| `generate_pg_script.tcl` | Replacement for `generate_pg_script`, which ICC2 O-2018.06 does not have. 416 lines, 8 procs (`generate_pg_script` plus helpers): parse a StrapConfig/ViaConfig text file and write a Tcl file of `create_pg_mesh_pattern`, `create_pg_std_cell_conn_pattern`, `set_pg_strategy`, `compile_pg` and `create_pg_vias` commands. Options `-input -output -via_mode -prefix -run` |

## `power_switch_trials/`

Experiments run on copies of the nlib (`bslice_swtest`, `bslice_swfix`, ...), never on the real block.
They show how the switch connection was worked out before it went into `03`.

| File | Experiment |
|---|---|
| `test_sw2.tcl` | First switch placement, with rail cutting at each switch |
| `test_sw3.tcl` | Third attempt with the pin direction corrected (`VDD` = switched output, `VDDG` = always-on input) |
| `test_swvia.tcl`, `test_swvia2.tcl` | Via staircase to the switch pins, removal of shorting M1/VIA1 pieces |
| `test_sram.tcl` | Dry run of the SRAM power-pin connection step |
| `test_fix.tcl` | M1 DRC fix, SRAM `VDD` pins, missing-via export |

## `diag/` (read-only)

All open the block with `open_block -read` or on a copy, and save nothing.

| File | Purpose |
|---|---|
| `design_review.tcl` | Design overview: cell counts, Vt mix, clocks, MCMM, UPF, area and density |
| `inspect_pg.tcl`, `diag_mvia.tcl`, `diag_final.tcl` | PG shapes in a region, missing-via analysis, open PG wires |
| `diag_place.tcl`, `diag_timing.tcl` | Post-placement checks and timing root cause (led to the SRAM tri-state finding) |
| `capture_buf_margin.tcl` | For each leaf clock buffer: sink count, worst setup slack out of its sinks, worst hold slack into them. Run before useful skew |

## `eco/` (post-route timing closure, run in this order)

| File | Step | Result |
|---|---|---|
| `01_eco_vt_swap_10cell.tcl` | Same-footprint RVT → LVT on 10 cells, no `route_eco` | −0.03 / −0.11 / 10 → −0.03 / −0.08 / 5 |
| `02_useful_skew_capture_buf.tcl` | Capture-side useful skew: leaf clock buffer `NBUFFX32_LVT` → `_RVT` (same width 6.384 µm), three buffers one at a time | after buffer 3: 0.00 / 0.00 / 0 on all scenarios |
| `03_vt_swap_width_lock_loop.tcl` | Loop that swaps RVT/HVT → LVT on paths below a slack threshold, only when the old and new cell widths match | fixes s2 → s3 paths exposed by step 02; margin push |
| `04_hold_margin_sram.tcl` | Two `NBUFFX2_LVT` → `_HVT` on the SRAM input hold paths | worst hold +0.005 → +0.011 |
| `05_save_bslice_abstract.tcl` | `save_block -as bslice`, reopen, `create_abstract` | final block and abstract |
| `not_used/ccd_targeted_route_opt_NOT_RUN.tcl` | Launch-side alternative with targeted CCD | proposal only, never run |

`02` and `03` were rebuilt from my notes after the run: the exact commands of the first two swap rounds were not saved.
