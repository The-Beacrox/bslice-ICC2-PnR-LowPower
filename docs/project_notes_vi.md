# Hồ sơ tổng hợp dự án ICC2 Block-Level PnR: `bslice` (SAED32 1P9M, UPF power gating)

> Ghi chép kỹ thuật đầy đủ của dự án (tiếng Việt). README tiếng Anh ở thư mục gốc là bản tóm tắt.
> Số liệu lấy từ report ICC2 trong quá trình làm; file `.rpt` gốc không nằm trong repo.

## Mục lục

| Phần | Các mục |
|---|---|
| **A. Tổng quan** | 1 Tóm tắt · 2 Yêu cầu đồ án · 3 Môi trường và quy tắc · 4 Thông số thiết kế · 5 MCMM/SDC/UPF · 6 Workspace |
| **B. Flow 01 → 08 theo trình tự** | 7 Bảng flow · 8 Floorplan và powerplan · 9 Placement · 10 CTS → route_opt |
| **C. Chốt timing sau route (trọng tâm)** | 11 Mốc xuất phát · 12 Loại trừ cấu hình · 13 Đổi Vt data path · 14 Sự cố route_eco · 15 Giải phẫu 5 path · 16 Các hướng đã loại · 17 Useful skew phía capture · 18 Đẩy margin · 19 Kết quả cuối |
| **D. Hạng mục còn lại** | 20 Max capacitance · 21 Low power, DRC, open · 22 Bước 09 |
| **E. Tổng kết** | 23 Timeline QoR · 24 Trạng thái so với yêu cầu · 25 Bài học · 26 Câu hỏi bảo vệ · 27 Số liệu chưa khớp |
| **F. Tham chiếu** | 28 Cẩm nang lệnh |

---

# PHẦN A. TỔNG QUAN

## 1. Tóm tắt dự án

- **Tác giả:** Nguyễn Trần Quang (Beacrox), sinh viên Thiết kế vi mạch, FPT University HCM.
- **Loại dự án:** Mini project 1 của khóa Physical Design. Chạy full flow place-and-route cấp block bằng Synopsys IC Compiler II, rồi debug timing.
- **Block:** `bslice`, một slice của thiết kế ORCA trong workshop ICC2. Có 3 khối con:
  - `bslice_pre`, `bslice_post`: bộ nhân, pipeline thanh ghi `s1/s2/s3`;
  - `bslice_sram`: 16 SRAM.
- **Công cụ:** ICC2 **O-2018.06-SP1** (linux64). IC Validator dùng cho DRC và metal fill ở bước 09.
- **Công nghệ:** SAED32nm **1P9M**, thư viện giáo dục của Synopsys: `saed32_lvt`, `saed32_rvt`, `saed32_hvt`, `saed32_sram_lp`, `saed32_iodrivers`.
- **Các điểm khó chính:**
  1. **Low power có UPF:** 1197 power switch, 512 cell isolation, hai nguồn `VDD_LOW` (luôn bật) và `VDD_LOW_SW` (sau switch).
  2. **MCMM 3 scenario có temperature inversion:** −40°C chậm hơn 125°C, nên setup xấu nhất nằm ở −40°C.
  3. **ICC2 bản 2018 thiếu `generate_pg_script`**, nên mình tự viết proc thay thế.
  4. **Output SRAM là tri-state:** tool không chèn buffer được, setup âm tới −5.53 ns ở placement.
  5. **"Bức tường" path cân bằng sau route:** 5 path cuối đã 100% LVT. Cách sửa là useful skew phía capture, làm thủ công bằng đổi Vt cùng footprint.
- **Đường đi của WNS setup (corner −40°C):**
  - Placement: `−8.15` (lần chạy đầu) → `−5.53` → `−0.68` → `−0.24`.
  - Sau route_opt: `−0.03 / 10 vi phạm`.
  - Sau ECO đổi Vt: `−0.03 / 5`.
  - Sau useful skew phía capture: `0.00 / 0`.
  - Sau đẩy margin: worst `+0.004 ns`.
  - Hold: worst `+0.011 ns`. Max transition: 0 vi phạm.

## 2. Yêu cầu đồ án và tiêu chí

Yêu cầu của giảng viên:
- "Setup đúng flow, đúng tên block. Chạy full flow."
- "Debug timing và clean setup slack, clean hold slack, clean transition, capacitance."
- Được bỏ qua:
  - "low power, xóa power switch cell. Xem như design ko có low power";
  - "drc, short, open, antenna".

> (chờ xác nhận với giảng viên) Một bản ghi chép khác ghi hai điểm ngược với lời yêu cầu trên:
> - "21 lỗi `max_capacitance` cũ được phép bỏ qua", trong khi theo lời trên, capacitance thuộc nhóm **phải sạch**.
> - Đặt mục tiêu "0 open net", trong khi open thuộc nhóm **được bỏ qua**.
>
> Nếu giảng viên đã đồng ý miễn cap thì ghi rõ trong README. Nếu chưa, cap vẫn là việc còn mở (mục 20).

## 3. Môi trường và quy tắc làm việc

**Môi trường** (đáng nói, vì là điều kiện thực tế khó):
- ICC2 chạy trong máy ảo VMware trên laptop Windows, khoảng **4.7 GB RAM**, swap 6 GB, **1 core** (`host.max_cores 1`).
- Máy ảo không có `tclsh` và không kéo thả file được. Script tạo bằng vim rồi dán vào; từng dán thiếu (38/281 dòng), nên luôn kiểm tra bằng `wc -l`.
- VMware từng sập với lỗi `0xc0000006` (disk error while paging) khi chạy `check_pg_connectivity` trên design khoảng 87 nghìn cell và 327 nghìn via. Ổ chứa máy ảo là ổ ngoài.
- Thời gian chạy đo được:
  - bước 02 khoảng 191 s;
  - bước 03 khoảng 549–613 s, riêng `compile_pg` mesh 322–340 s;
  - bản 03 có switch: `compile_pg` 772–1044 s.

**Quy tắc tự đặt khi làm:**
- Bám bộ script gốc 01 → 09 và chỉ sửa đúng điểm lỗi. **Mỗi lần thử chỉ đổi một biến.**
- Không đoán cú pháp: đối chiếu `man` / `report_app_options` trên bản O-2018.06-SP1 trước khi dùng.
- **Thử trong bộ nhớ trước, sửa thật sau** (`size_cell` → đo → trả về). Dùng `save_block -as` làm điểm khôi phục.
- Không sửa tay layout trong GUI. Không mở 2 phiên ICC2 trên cùng `.nlib`. Không sửa dữ liệu gốc trong `Data_In/`.
- Dán nhiều dòng vào `icc2_shell` dễ dính dấu nhắc `?`, nên ưu tiên **lệnh một dòng** hoặc `source <file>.tcl`.

## 4. Thông số thiết kế `bslice` (đo trên tool)

| Mục | Giá trị |
|---|---|
| Die | `{0 0}` – `{1744.292 628.764}` µm |
| Core | `{2 2}` – `{1742.248 625.656}` µm; site 0.152 × 1.672 µm; 11 449 site × 373 hàng |
| Macro | 16 × `SRAMLP1RW64x32` (66.611 × 143.041 µm), **lưới 4 × 4 sát cạnh trái die** (mép phải 4 cột ở x ≈ 73.6 / 150.2 / 226.8 / 303.5 µm). Vị trí ghi cứng trong script 02 |
| Power switch | 1197 × `HEAD2X16_HVT` (cao 2 hàng, 4.56 × 3.344 µm), lưới 53 cột × 23 hàng |
| Isolation | 512 × `ISOLORAOX1/2/4_HVT` (`snps_PD_BSLICE__iso0_snps_result[*]_UPF_ISO`) |
| Số cell | khoảng 86.9 nghìn std cell lúc import/floorplan; 92 162 cell sau placement (gồm 16 SRAM); **91 842 leaf cell ở bản cuối** |
| Diện tích cell bản cuối | Cell Area (netlist) 484 260.58; gồm cả physical-only 487 328.10 |
| Net bản cuối | 101 422 net, trong đó 101 419 net detail routed |
| Routing | M1–M9 + MRDL; cell routing M1–M8; ngang M1/M3/M5/M7/M9, dọc M2/M4/M6/M8 |
| Clock | `SYS_CLK`, chu kỳ **5.10 ns** (≈ 196 MHz) |
| Uncertainty | placement 0.2; post-CTS/post-route: setup 0.1, hold 0.05 (trong `report_timing` hiện là −0.10 / +0.05) |
| Path group | `SYS_CLK` weight 5, `critical_range` 0.5 (0.7 ở `refine_opt`) |

## 5. Ràng buộc: MCMM, SDC, UPF

### 5.1 Scenario và temperature inversion

| Scenario | Mode / Corner | Vai trò |
|---|---|---|
| `ss_Cmax_125c_func` | func / ss_Cmax_125c | Hold sát nhất (125°C nhanh hơn −40°C) |
| `ss_Cmax_m40c_func` | func / ss_Cmax_m40c | **Setup xấu nhất** (temperature inversion: −40°C chậm hơn) |
| `ss_Cmax_m40c_test` | test / ss_Cmax_m40c | Cùng corner chậm với m40c_func |

Cả 3 scenario đều active cho setup và hold.

### 5.2 SDC (`scripts/mmmc/create_mcmm.tcl`)

- Script chỉ đặt `set_load 0.01 [all_outputs]` (3 lần) và nạp các file trong `Data_In/Constraint/bslice/`:
  - `corner_ss_125c.tcl`, `corner_ss_m40c.tcl`;
  - `mode_func.tcl`, `mode_test.tcl`;
  - `scenario_*.tcl`.
- **Mode func và test khác nhau ở:**
  - virtual clock: func dùng `virtualN_SYS_2x_CLK` (2.55 ns), test dùng `virtualN__no_clock_` (1000 ns);
  - test có thêm `create_clock ate_clk -period 30` và `set_clock_groups` bất đồng bộ cho `ate_clk`;
  - test có 1 272 dòng `set_false_path` từ `{PCI_CLK SYS_2x_CLK SYS_CLK SDRAM_CLK}` tới chân SI của s2/s3.
- **Hai file scenario** chỉ khác dòng `set_clock_transition 0.2 [get_clocks {ate_clk}]`.
- **Không có khác biệt** về `set_case_analysis` hay `set_max_capacitance` giữa func và test. Điều này khớp với việc 21 lỗi cap xuất hiện ở cả hai mode.

### 5.3 UPF

```
create_supply_net VDD_LOW ; create_supply_net VDD_LOW_SW -resolve parallel ; create_supply_net VSS
create_power_domain PD_BSLICE
create_supply_set ss_low    -function {power VDD_LOW}    -function {ground VSS}
create_supply_set ss_low_sw -function {power VDD_LOW_SW} -function {ground VSS}
associate_supply_set ss_low_sw -handle PD_BSLICE.primary
set_isolation iso0 -domain PD_BSLICE -isolation_supply_set ss_low ...
set_isolation_control iso0 -domain PD_BSLICE -isolation_signal isolate ...
create_power_switch sw0 -domain PD_BSLICE -output_supply_port {out ss_low_sw.power} \
    -input_supply_port {in ss_low.power} -control_port {sw0_sd shutdown} -on_state {state1 in {!sw0_sd}}
add_power_state: ss_low ON 0.75 V ; ss_low_sw ON/OFF ; PST RUN (cả hai ON), SLEEP (ss_low_sw OFF)
```

**Nguồn và tín hiệu điều khiển:**
- 1 power domain (`PD_BSLICE`), 1 voltage area (`DEFAULT_VA`).
- `VDD_LOW`: 0.75 V, luôn bật, có port.
- `VDD_LOW_SW`: nguồn sau switch, cấp cho toàn bộ logic và SRAM, không có port.
- `shutdown` nối thẳng vào chân `SLEEP` của **mọi** switch (kiểu high-fanout), `SLEEPOUT` để trống.
- `isolate` điều khiển cell isolation.

**Lịch sử lỗi MV:**
- `MV-009`: 22 cell `HFSBUF` thiếu kết nối `VDDG`. Đã sửa bằng `scripts/fix_vddg.tcl`.
- `MV-013`: 1709 cảnh báo. Driver của `isolate` nằm trên `VDD_LOW_SW`, trong khi chân `ISO` của cell ISO nằm trên `VDD_LOW`. Nguyên nhân là đặc tả UPF gốc (`-driver_supply ss_low_sw`). Thuộc nhóm low power được bỏ qua.

## 6. Cấu trúc workspace (`ICC2_Block_Flow/`)

- `scripts/`:
  - flow `01_import_design.tcl` → `09_chip_finish.tcl`;
  - `mmmc/create_mcmm.tcl`;
  - `fix_vddg.tcl`;
  - `power_plan/bslice_mesh_config2.txt`.
- `rm_setup/`: `design_info_setup.tcl`, `icc2_common_setup.tcl`, `icc2_pnr_setup.tcl`, `cts_include_refs.tcl`, `ndr.tcl`, `saed32nm_ant_1p9m.tcl`, `redundant_via_rules.tcl`.
- `nlib/`: `bslice_import` → `_floorplan` → `_powerplan` → `_placement` → `_cts` → `_post_cts` → `_route` → **`bslice_routeOpt.nlib`** (bản cuối).
- `reports/`:
  - report từng chặng: `placement.*`, `cts.*`, `route.*`, `routeOpt_qor.summary`, `routeOpt_setup/hold/drv.rpt`;
  - report thí nghiệm: `v0–v4.rpt`, `wall_1_11.rpt`, `wi_upsize.rpt`, `pba5_new.rpt`.

---

# PHẦN B. FLOW 01 → 08 THEO TRÌNH TỰ

## 7. Bảng flow tổng

Flow gốc là bộ script 01 → 09 của giảng viên, dựa trên Reference Methodology của Synopsys. Mỗi bước tự copy nlib của bước trước sang `nlib/bslice_<step>.nlib`, block tên `bslice`.

| Bước | Việc chính | Người làm đã thêm / sửa | Trạng thái |
|---|---|---|---|
| 01 import | đọc netlist và UPF, `connect_pg_net` | — | xong |
| 02 floorplan | init floorplan, pin, blockage | **Ghi cứng vị trí 16 SRAM** vào script; dời khối macro 2 lần bằng script Python để mép macro cách mọi strap ≥ 1 µm | xong |
| 03 powerplan | mesh PG M1–M9 | **Proc thay `generate_pg_script`**; nối nguồn SRAM; **đặt 1197 switch** lưới 53×23 và "bậc thang via"; rail blockage quanh macro; xóa dây hở | xong |
| 04 placement | MCMM, ISO, `place_opt` | **Chèn 512 buffer cho output SRAM tri-state** (`[SUA 6]`); `fix_vddg.tcl`; `save_block` từng chặng; thêm `refine_opt` | xong |
| 05 CTS | `clock_opt` với CCD | dùng CCD để cứu các path từ `oeb_reg` | xong |
| 06 post-CTS | hold fixing, `mark_clock_trees -fix_sinks -dont_touch` | — | xong |
| 07 route | antenna, redundant via, `route_group` nguồn phụ, `route_auto` | sửa net nguồn phụ cho đúng `bslice` (`VDD_LOW`, không phải `VDD_HIGH`) | xong |
| 08 routeOpt | `route_opt` × 2 | — | xong |
| ECO (mình) | — | đổi Vt 10 cell; useful skew phía capture; đẩy margin; lưu `bslice.design` (Phần C) | xong |
| 09 chip finish | filler, ICV DRC, metal fill, xuất dữ liệu | checklist ở mục 22 | **chưa chạy** |

## 8. Floorplan và powerplan (02–03)

| Vấn đề | Cách giải | Kết quả |
|---|---|---|
| ICC2 2018 không có `generate_pg_script` | Viết proc thay thế (281 dòng, 6 proc). Proc đọc file cấu hình StrapConfig/ViaConfig, rồi sinh `create_pg_mesh_pattern`, `create_pg_std_cell_conn_pattern`, `set_pg_strategy`, `compile_pg`, `create_pg_vias` và các lệnh check | Cú pháp sinh ra chạy đúng trên 2018 |
| Vị trí macro không nằm trong script | Ghi cứng vị trí tuyệt đối 16 SRAM vào 02 | Chạy lại flow không mất vị trí |
| SRAM không có nguồn `VDD_LOW_SW`. Chân nguồn là 4 ô 0.3 × 0.3 µm trên M5, strap gần như không đè trúng | `create_pg_macro_conn_pattern -pin_conn_type scattered_pin` trên M5/M6; về sau xóa thêm mảnh M2/M4 VSS và via VSS nằm ngay trên ô chân | Số macro hụt chân: 16 → 12 → 2 → 3 (mỗi macro hụt 1 trong 2 ô, ô kia đã nối; chấp nhận) |
| Hàng macro trên cùng không có strap để nối (`PGR-599 No extension target found`) | Dời khối macro x +2.077, y −6.688 µm | Hết lỗi, nhưng sinh 12 lỗi via |
| 12 lỗi via do strap VSS đè mép macro | Script Python quét bước 0.01 µm để mọi mép macro cách mọi strap M5 ≥ 1 µm; dời thêm y −2.84 µm | DRC PG 15 → 3 (3 lỗi M1 width còn từ đầu) |
| Tùy chọn `-keep_dash` làm lệch strap | Bỏ tùy chọn | Floating wire VSS 257 → 33 |
| Chân switch nằm dưới rail M1 `VDD_LOW_SW`; `compile_pg` không tự cắt rail | Đặt switch theo lưới 53 × 23 (tính bằng Python, tránh strap khác net); strap M4 `VDD_LOW` căn theo switch (`-insert_power_switch_alignment_straps`); "bậc thang" M4 → VIA3 → M3 → VIA2 → M2 → VIA1 → mảnh M1 trên chân `VDDG` | Cách làm cuối nằm trong 03; **số liệu check cuối (chưa có số liệu)** |

Mốc powerplan, trước khi có switch:

| Lần | Thay đổi | VSS floating wire | `VDD_LOW_SW` floating wire | Macro thiếu `VDD_LOW_SW` | Missing via VSS | DRC PG |
|---|---|---|---|---|---|---|
| R1 | mốc gốc | 33 | 232 | 16 | 2221 | 4 |
| R2 | thêm `-keep_dash` | 257 | 235 | 16 | 2782 | 3 |
| R5 | dời macro lần 1 + nối macro | 46 | 229 | 2 | 2185 | 15 |
| R6 | dời macro lần 2 | 33 | 235 | 3 (check từng ô chân) | 2185 | 3 |

Về chân switch `HEAD2X16_HVT`: `VDDG` là ngõ vào (`VDD_LOW` luôn bật), `VDD` là ngõ ra (`VDD_LOW_SW`, chạm rail). Lúc đầu mình hiểu ngược, sau đó đã sửa đúng trong 03.

## 9. Placement (04): nút thắt "SRAM tri-state"

**Triệu chứng:** WNS −5.53 ns ở −40°C, 9 910 net vi phạm DRC.

**Chẩn đoán:** `check_bufferability` báo *"The net is tri-state"* trên net output `O[*]` của SRAM. ICC2 không chèn buffer trên net tri-state, nên SRAM phải kéo thẳng fanout rất lớn.

**Cách sửa (`[SUA 6]` trong 04):**
- Trước `place_opt`, `add_buffer` NBUFFX8_LVT (`sram_out_buf*`) lên **512 chân `O` có đúng một driver**.
- Dùng `-filter "direction==out"` để không bắt nhầm 16 chân `OEB`.
- Sau đó chạy `connect_pg_net -automatic` và `check_mv_design`.
- Kèm theo: `fix_vddg.tcl` sửa lỗi MV-009.

| Giai đoạn | 125°C WNS / TNS / NVE | −40°C WNS / TNS / NVE | Net vi phạm DRC | Ghi chú |
|---|---|---|---|---|
| Lần chạy placement đầu tiên | — | −8.15 | — | |
| Trước `[SUA 6]` | −2.11 / −725.60 / 471 | −5.53 / −2376.55 / 711 | 9 910 | low_vt 63.79% |
| Đầu `initial_drc` (đã chèn 512 buffer) | −4.19 / −1568.80 / 966 | −5.60 / −3299.72 / 1096 | MaxTranCost 5648 | area 471 200 |
| Sau `initial_drc` | −2.02 / −570.76 / 753 | −3.71 / −2273.29 / 1055 | 3 349 | low_vt 40.75% |
| Sau `final_opto` | −0.04 / −0.18 / 8 | −0.68 / −172.15 / 482 | 96 | area 488 704.80; low_vt 63.14% |
| **Sau `refine_opt` (chốt placement)** | **+0.04 / 0 / 0** | **−0.24 / −43.23 / 380** | **38** | Total Cell Area 499 319.88; low_vt 66.39% |
| Thử upsize `oeb_reg` X1 → X2 (đã hoàn tác) | +0.03 / 0 / 0 | −0.28 / −52.14 / 409 | 38 | xấu hơn |

**Chỉ số chốt placement:**
- Utilization 37.51% (Std cell 343 802.70; Hard macro 154 763.53; Hard blockage 178 122.12).
- Congestion: GRC overflow 622 (0.08%), H 0.16%, V 0.00%. Không có bin nào density > 1.
- Legality: 0 lỗi moveable. 16 overlap UserFixed chính là 16 SRAM cố định từ floorplan.
- Phân bố Vt (92 162 cell): LVT 61 183 (66.39% số cell, 47.37% area); RVT 24 494 (26.58%); HVT 6 469 (7.02%).
- DRV pre-CTS: 7 lỗi `max_transition` nhẹ (−0.00 đến −0.02); 21 lỗi `max_capacitance`; `OPT-007` trên `HFSNET_619`.

**Nút thắt `oeb_reg`:**
- 100% top path còn lại xuất phát từ flop `oeb_reg` (`SDFFASX1_LVT`), đi qua 16 SRAM tới `bslice_pre/s1_op*_reg`. Các path này có 37 tầng logic, đều là LVT.
- `oeb_reg/D` nối thẳng từ port `cmd[7]` và **không có path setup đầu vào**, tức là có biên để kéo clock sớm.
- Kết luận: để CCD ở bước CTS xử lý.

## 10. CTS → post-CTS → route → route_opt (05–08)

- **05 CTS:**
  - Chỉ cho phép `*/NBUFF*LVT`, `*/INVX*_LVT`, `*/CGL*`, `*/LSUP*`, `*/*DFF*` cho CTS.
  - Bật `clock_opt.flow.enable_ccd true`.
  - CCD kéo clock `oeb_reg` sớm hơn và đẩy clock cụm s1 trễ ra (latency s1 ≈ 0.879 ns). Kết quả: **xóa hết 380 vi phạm từ `oeb_reg`**.
- **06 post-CTS:**
  - `synthesize_clock_trees -propagate_only`, `compute_clock_latency`, **`mark_clock_trees -fix_sinks -dont_touch`**. Lệnh này làm mọi flop thành `fixed` và khóa clock buffer `dont_touch` ở các bước sau.
  - Hold chỉ dùng `NBUFFX2/4/8_HVT` và `_RVT`.
  - `clock_opt.hold.effort high`, CRPR on, `clock_opt -from final_opto`.
- **07 route:**
  - Antenna rule, redundant via.
  - `route.global.crosstalk_driven false`, `route.track.crosstalk_driven true`.
  - `route_group -nets {VDD_LOW}`, `route_auto`, SI on.
- **08 routeOpt** (nguyên văn phần cài đặt):

```tcl
source -echo rm_setup/saed32nm_ant_1p9m.tcl
set_app_options -list { route.common.post_detail_route_redundant_via_insertion medium  route.common.threshold_noise_ratio 0.25 }
source -echo ./rm_setup/redundant_via_rules.tcl
set_app_options -list { route.global.timing_driven true route.global.crosstalk_driven false route.track.timing_driven true route.track.crosstalk_driven true route.detail.timing_driven true route.detail.force_max_number_iterations false }
set_app_options -list {time.si_enable_analysis true}
set_app_options -name opt.timing.effort -value high
set_scenario_status -active true -setup true -hold true [get_scenarios *]
route_opt
route_opt
connect_pg_net -automatic
save_block
```

- **Timer post-route:** Delay calculation `auto`, SI enabled, CRPR enabled, RDE enabled, Timing Window Analysis disabled, `fixed_derate`; `extract.enable_coupling_cap true`.
- (chưa có số liệu) QoR sau CTS, post-CTS và route, lấy từ `reports/cts.*`, `reports/timing_qor_clock_opt_psyn.summary`, `reports/route.qor.summary`.

---

# PHẦN C. CHỐT TIMING SAU ROUTE (TRỌNG TÂM)

## 11. Mốc xuất phát sau 08

```
Context                   WNS     TNS    NVE
ss_Cmax_125c_func (Setup) 0.00    0.00    0
ss_Cmax_m40c_func (Setup) -0.03  -0.11   10
ss_Cmax_m40c_test (Setup) -0.03  -0.11   10
Design (Hold)             0.01    0.00    0      (hold m40c +0.08)
Cell Area (netlist)       484260.58
```

- **Thử tắt SI** (crosstalk) trong bộ nhớ: setup về **−0.00 / −0.00 / 1**. Vậy phần thiếu chủ yếu là crosstalk delta (≈ 0.050 ns trên path xấu nhất).
- Max transition: 0. Max capacitance: 21, có từ trước (mục 20). Dòng `Nets with DRC Violations` của `report_qor -summary` hiện 0 nên không phản ánh lỗi cap này.

**10 vi phạm setup ban đầu** (−40°C, 3 chữ số, `v0.rpt`):

| # | Endpoint (`bslice_post/…`) | Slack | Startpoint (`bslice_pre/…`) | Cell `_RVT` trên path |
|:-:|---|:-:|---|---|
| 1 | `s2_op1_reg[1][11]` | −0.033 | `s1_op1_reg[2][17]` | `popt_d_inst_9187` (INVX1_RVT) |
| 2 | `s2_op1_reg[1][49]` | −0.022 | `s1_op1_reg[2][17]` | `popt_d_inst_9187` |
| 3 | `s2_op1_reg[1][25]` | −0.020 | `s1_op1_reg[2][17]` | `popt_d_inst_9187` |
| 4 | `s2_op2_reg[0][55]` | −0.015 | `s1_op2_reg[2][2]` | flop đích `SDFFX1_RVT` |
| 5 | `s2_op1_reg[2][57]` | −0.008 | `s1_op1_reg[1][19]` | flop đích `SDFFX1_RVT`, `ctmi_104656` (XOR2X1_RVT) |
| 6 | `s2_op2_reg[0][53]` | −0.007 | `s1_op2_reg[2][2]` | flop đích `SDFFX2_RVT` |
| 7 | `s2_op1_reg[1][18]` | −0.005 | `s1_op1_reg[2][17]` | `popt_d_inst_9187` |
| 8 | `s2_op1_reg[1][31]` | −0.001 | `s1_op1_reg[2][17]` | `popt_d_inst_9187` |
| 9 | `s2_op2_reg[3][39]` | −0.001 | `s1_op2_reg[0][19]` | `ctmi_116559` (AO22X1), `ctmi_116560` (XOR2X1), `popt_d_inst_8543` (INVX32) |
| 10 | `s2_op2_reg[3][52]` | −0.000 | `s1_op2_reg[0][17]` | `ctmi_119080` (AO22X1), `ctmi_119081` (XOR2X1), `popt_d_inst_8417` (INVX32) |

Ngoài ra còn nhiều endpoint dương rất mỏng (+0.000 đến +0.002), ví dụ `s2_op2_reg[1][52]`, `s2_op1_reg[2][40]`, `s2_op1_reg[3][11]`, `s3_op2_reg[3][63]`.

## 12. Loại trừ nguyên nhân cấu hình

| Kiểm tra | Kết quả | Kết luận |
|---|---|---|
| `dont_use` / `valid_purposes` của LVT | `dont_use=false`, có purpose `optimization` | LVT không bị cấm |
| Script có giới hạn lib cell không | chỉ giới hạn purpose cho CTS (05) và hold (06) | không chặn optimization |
| Số cell LVT | netlist 32 442 → block post-route 51 173 | tool đã dùng thêm nhiều LVT |
| `opt.power.mode`, `route_opt.flow.*` | `power.mode none`, `enable_power false`, `enable_ccd false`, `enable_targeted_ccd_wns_optimization false`, `xtalk_reduction false` | không có leakage recovery; route_opt **không chỉnh clock**, không giảm crosstalk |
| Flop đích | `physical_status = fixed`, `dont_touch = false` | route_opt không động vào flop, nhưng `size_cell` tay vẫn chạy được |
| Clock tree | buffer `dont_touch = true` | phải gỡ `dont_touch` tạm thời nếu muốn đổi |
| Width RVT / LVT / HVT | XOR2X1 2.584 = 2.584; SDFFX1 LVT/RVT 5.168 **≠ HVT 6.840**; NBUFFX2 1.216 (cả 3 Vt); NBUFFX32 6.384 (cả 3 Vt); FADDX1/X2 2.888/3.192 | **Đổi RVT ↔ LVT cùng drive giữ nguyên footprint**; với HVT phải kiểm tra width |

## 13. Thử nghiệm 1: đổi Vt trên data path (`v0` → `v4`)

Thử trong bộ nhớ, cộng dồn qua từng nhóm:
- **g1:** `popt_d_inst_9187`, cell INVX1 dùng chung 5 path;
- **g2:** 3 flop đích RVT → LVT;
- **g3:** 7 cell tổ hợp hoặc inverter;
- **v4:** đổi `9187` lên INVX2_LVT.

| Endpoint | v0 | v1 (+g1) | v2 (+g2) | v3 (+g3, 10 cell) | v4 |
|---|:-:|:-:|:-:|:-:|:-:|
| `s2_op1_reg[1][11]` | −0.033 | −0.033 | −0.033 | −0.033 | −0.033 |
| `s2_op1_reg[1][49]` | −0.022 | −0.022 | −0.022 | −0.022 | −0.022 |
| `s2_op1_reg[1][25]` | −0.020 | −0.020 | −0.020 | −0.020 | −0.020 |
| `s2_op2_reg[0][55]` | −0.015 | −0.015 | sạch | sạch | sạch |
| `s2_op1_reg[2][57]` | −0.008 | −0.008 | sạch | sạch | sạch |
| `s2_op2_reg[0][53]` | −0.007 | −0.007 | sạch | sạch | sạch |
| `s2_op1_reg[1][18]` | −0.005 | −0.005 | −0.004 | −0.004 | −0.004 |
| `s2_op1_reg[1][31]` | −0.001 | −0.001 | −0.001 | −0.001 | −0.001 |
| `s2_op2_reg[3][39]` | −0.001 | −0.001 | −0.001 | +0.002 | +0.002 |
| `s2_op2_reg[3][52]` | −0.000 | −0.000 | −0.000 | sạch | sạch |
| **QoR** | −0.03/−0.11/10 | −0.03/−0.11/10 | — | **−0.03/−0.08/5** | −0.03/−0.08/5 |

- **Kết quả:** 5 trong 10 vi phạm được sửa. Hold không đổi. Không cần legalize, vì RVT và LVT cùng width.
- **Phát hiện "bức tường":** đổi `9187` (kể cả lên INVX2_LVT) không cải thiện được slack nào, dù chính cell đó đã nhanh hơn.
  - Path xấu nhất chỉ chuyển sang nhánh song song `s1_op1_reg[2][23]`.
  - Nhánh này có cùng arrival 4.666 ns tại điểm hội tụ `ctmTdsLR_1_182496/Y`.
  - Tool đã cân bằng mọi nhánh của bộ cộng/nhân với nhau.

## 14. Sự cố `route_eco` (thất bại đã phân tích)

- Sau 10 lệnh `size_cell` (−0.03 / −0.08 / 5), chạy thêm `route_eco -reroute modified_nets_first_then_others` thì QoR vỡ thành **−0.05 / −1.25 / 56**; `check_routes` báo 534 DRC.
- **Nguyên nhân:** theo man page, `route_eco` mặc định **sửa DRC cho toàn design**. Lệnh này đi lại nhiều net khác và làm đổi RC/SI trên diện rộng. Đổi Vt cùng footprint không làm hở net nào, nên **không cần** `route_eco`.
- **Xử lý:** không save, mở lại block, làm lại 10 lệnh `size_cell` không kèm `route_eco`. Lưu thành `new_ver_5pathvio` (−0.03 / −0.08 / 5). Block này về sau đã xóa (mục 19).

## 15. Giải phẫu 5 path còn lại ("bức tường")

**Nhiều startpoint, slack gần bằng nhau.** `-nworst 10` vào `s2_op1_reg[1][11]/D` cho 5 startpoint cùng bank `s1_op1_reg[2][*]`:
- `[2][17]` −0.033306
- `[2][23]` −0.033134
- `[2][3]` −0.031933
- `[2][7]` −0.030655
- `[2][11]` −0.030369

Các slack chênh nhau dưới 0.003 ns.

**Đoạn chung:**
- Cả 5 path đều qua `ctmTdsLR_1_182496` (OA21X1_LVT, fo 1, arrival 4.666) → `HFSBUF_420_587` (NBUFFX16_LVT, fo 8, 4.782).
- 4 trên 5 path còn chung thêm `ctmTdsLR_1_185553` (OR2X1) → `ctmTdsLR_1_182493` (NAND2X4) → `BUFT_P_10560` (NBUFFX32) → `copt_d_inst_19667` (INVX32, fo 35).

**Delay nằm ở đâu:**
- Crosstalk delta trên path [1][11] khoảng **0.050 ns**. Lớn nhất ở `ctmi_97384/A3` (0.016) trước điểm hội tụ; sau điểm hội tụ chỉ ≈ 0.003.
- Delay dây khoảng 0.046 ns (dây cộng delta ≈ 0.096 ns), còn **delay chủ yếu nằm ở cell** (≈ 4.6 ns).

**Dây dài trên path:**
- `bslice_pre/p_abuf1058` (clock, fo 71): 932.8 µm
- `ropt_net_11268`: 590.9 µm
- **`copt_net_10580` (vào `[1][11]/D`): 576.0 µm**
- `BUF_net_4702`: 351.9 µm
- `copt_net_9141` (fo 35): 298.8 µm

**Hai cặp inverter trước chân D:**
- Nhánh [1][11]: MUX41X1 + INVX4 + INVX16 ở x ≈ 1061 µm; flop đích ở x ≈ 1615 µm (cách 554 µm).
- Nhánh [1][18]: x ≈ 1178–1180 µm → x ≈ 1634 µm (cách 453 µm).

| Endpoint | GBA | PBA (`pba5_new.rpt`) | Capture latency | Setup time | Path ra s2→s3 | Hold tại D | Leaf clock driver phía capture |
|---|:-:|:-:|:-:|:-:|:-:|:-:|---|
| `[1][11]` | −0.033 | **−0.014** | 0.783 | 0.274 | +0.131 | +1.390 | `buf_drc_cln22808` |
| `[1][49]` | −0.022 | −0.004 | 0.788 | 0.293 | +1.072 | +1.381 | `cts_buf_270322650` |
| `[1][25]` | −0.020 | −0.002 | 0.789 | 0.292 | **+0.041** | +1.503 | `cts_buf_270322650` |
| `[1][18]` | −0.005 | +0.015 | 0.781 | 0.268 | +0.116 | +1.461 | `cts_buf_270222649` |
| `[1][31]` | −0.001 | +0.017 | 0.795 | 0.297 | **+0.021** | +1.285 | `cts_buf_270322650` |

- **GBA và PBA:** PBA bớt bi quan khoảng 0.019 ns nhưng 3 path vẫn âm, nên vi phạm là thật.
- **Clock latency:** launch s1 ≈ 0.879 ns, capture s2 ≈ 0.78–0.795 ns. Clock s1 trễ hơn khoảng 0.09 ns do CCD ở bước 05.

## 16. Các hướng đã thử hoặc cân nhắc rồi loại

**a) Upsize data path** (in-memory, cộng dồn): **loại**.

| Bước | [1][11] | [1][49] | [1][25] | [1][18] | [1][31] | QoR | Cell area |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| S0 gốc | −0.0333 | −0.0220 | −0.0199 | −0.0047 | −0.0012 | −0.03/−0.08/5 | 484 260.58 |
| S1 `182496` OA21X1→X2 | −0.0536 | −0.0423 | −0.0402 | −0.0250 | −0.0216 | −0.05/−0.30/20 | 484 260.83 |
| S2 + `185553` OR2X1→X2 | −0.0536 | −0.0514 | −0.0493 | −0.0340 | −0.0306 | −0.05/−0.48/25 | 484 261.09 |
| S3 + `233791` AO21X1→X2 | −0.0538 | −0.0514 | −0.0493 | −0.0340 | −0.0306 | −0.05/−0.48/25 | 484 261.34 |
| S4 + `233788` MUX41X1→X2 | −0.0737 | −0.0514 | −0.0493 | −0.0340 | −0.0306 | −0.07/−0.50/25 | 484 261.85 |
| S5 + `HFSBUF_420_587` X16→X32 | −0.0777 | −0.0553 | −0.0532 | −0.0380 | −0.0346 | −0.08/−0.61/28 | 484 266.42 |
| S6 hoàn tác | −0.0333 | −0.0220 | −0.0199 | −0.0047 | −0.0012 | −0.03/−0.08/5 | 484 260.58 |

Mỗi cell upsize làm xấu thêm khoảng 0.01–0.02 ns. Có hai cách giải thích, chưa phân biệt được: input cap lớn hơn làm chậm tầng trước, hoặc pin dời chỗ khiến timer phải ước lượng lại đoạn hở.

**b) Gỡ cặp INVX4 → INVX16:** **loại.** Cặp này là tầng lái cho đoạn dây khoảng 500–576 µm tới flop đích; gỡ đi sẽ vỡ transition.

**c) Useful skew phía launch (kéo clock s1 sớm), làm tay hoặc bằng Targeted CCD:** **không chọn.**
- Ba leaf buffer phía launch (`cts_buf_269922646`, `cts_buf_270422651` 71 sink, `cts_buf_270522652` 13 sink) đã là NBUFFX32_LVT, cỡ lớn nhất và Vt nhanh nhất, nên không kéo sớm được bằng `size_cell`.
- Biên đo được:
  - `270422651`: min_in_setup +0.2064, min_out_hold +0.6892;
  - `270522652`: min_in_setup +0.0898, min_out_hold +0.6455.
- Targeted CCD trong `route_opt` có nguy cơ route lại diện rộng, như lần `route_eco`.
- Script đề xuất cho hướng này **chưa từng chạy**; đã chuyển vào `scripts/eco/not_used/`.

## 17. Giải pháp: useful skew phía capture + đổi Vt cùng footprint

**Cây clock** (`full_clock_expanded`):
```
clk (in, 0.009)
  -> cto_buf_drc_22745 (NBUFFX4_LVT, -> 0.147)
    -> cts_buf_279322740 (NBUFFX32_LVT, -> 0.270)
      -> bslice_post/clock_gate_s2_op1_reg_0 (CGLPPRX2_LVT, -> 0.537)
        -> bslice_post/cts_buf_271522662 (NBUFFX32_LVT, -> 0.701)   <-- điểm chia chung (CRPR +0.065)
             |-- [Launch]  cts_buf_270422651 (NBUFFX32_LVT, fo 71) -> s1_op1_reg[2][17]/CLK (0.879)
             |-- [Capture] buf_drc_cln22808  (NBUFFX32_LVT, fo 70) -> s2_op1_reg[1][11]/CLK (0.783)
```

**Vì sao làm trễ phía capture:**
- 5 endpoint vi phạm chỉ nằm trên **3 leaf clock buffer phía capture**.
- Đổi `NBUFFX32_LVT → NBUFFX32_RVT` làm buffer chậm hơn, tức clock tới flop đích trễ hơn.
- LVT và RVT cùng width 6.384 µm, nên không dịch cell, không cần legalize, không cần `route_eco`, không phát sinh open net.

**Biên của 3 buffer capture:**

| Buffer capture | Sink | Endpoint lỗi | min_in_hold | min_out_setup | Path s2 → s3 sát mép (< 0.05) |
|---|:-:|---|:-:|:-:|---|
| `buf_drc_cln22808` | 70 | [1][11] | +0.7135 | +0.0038 | → `s3_op1_reg[3][63]`, `[0][61]`, `[0][63]`, `[1][63]`, `[3][61]`, `[2][63]` |
| `cts_buf_270322650` | 50 | [1][49], [1][25], [1][31] | +1.1494 | +0.0014 | → `s3_op1_reg[0][61]`, `[1][63]`, `[0][63]`, `[2][63]` |
| `cts_buf_270222649` | 69 | [1][18] | +1.0686 | +0.0319 | → `s3_op1_reg[0][61]` |

- Biên hold đầu vào rất lớn (+0.71 đến +1.15), nên đẩy capture trễ khoảng +0.06 ns là an toàn cho hold.
- Biên setup đầu ra gần 0, nên đẩy capture trễ sẽ làm vài path s2 → s3 âm.
- Các path s2 → s3 này đi vào flop `s3_op1_reg` loại **SDFFX1_RVT**, có setup time 0.581–0.624 ns, gần gấp đôi bản LVT (≈ 0.28). Trên đường còn nhiều cổng RVT (ví dụ XNOR2X1_RVT 0.456 ns). Vì vậy có thể sửa chúng bằng **đổi Vt RVT/HVT → LVT cùng footprint**.

**Thực hiện từng bước** (mỗi buffer: `set_dont_touch false` → `size_cell` → `set_dont_touch true`):

1. **Buffer `buf_drc_cln22808`:**
   - `[1][11]` từ −0.033 lên **+0.024354** (+0.058 ns). Max transition vẫn 0.
   - Lộ 7 path s2 → s3 (11 NVE, WNS −0.06).
   - **Swap đợt 1**, 15 cell RVT → LVT: `BUFT_RR_15409`, `ctmTdsLR_1_228756`, `HFSINV_224_163149`, `ctmi_95848`, `ctmi_121131`, `s3_op1_reg[0][61]`, `s3_op1_reg[0][63]`, `s3_op1_reg[1][63]`, `s3_op1_reg[3][61]`, `ctmi_96281`, `ctmi_96280`, `ctmTdsLR_1_229186`, `s3_op1_reg[2][63]`, `ctmi_121603`, `s3_op1_reg[2][61]`. Sạch 6/7 path, còn nhánh `s2_op1_reg[3][22]` → `s3_op1_reg[3][63]` (−0.057).
   - **Swap đợt 2**, 4 vòng `-nworst 5`, tổng 27 cell (10 + 7 + 7 + 3), từ `phfnr_buf_147948`, `phfnr_buf_147870` (INVX0_HVT), `ctmi_96724`, … đến `ctmTdsLR_2_229616`.
   - QoR **−0.02 / −0.05 / 4**, hold +0.01.
2. **Buffer `cts_buf_270322650`:**
   - Sạch `[1][49]`, `[1][25]`, `[1][31]`.
   - Không phát sinh path s2 → s3 âm (`SWAPPED = 0`), vì flop s3 đã là LVT từ bước 1.
   - QoR **−0.00 / −0.00 / 1**.
3. **Buffer `cts_buf_270222649`:**
   - Sạch `[1][18]`, `SWAPPED = 0`.
   - **Setup 0.00 / 0.00 / 0 trên cả 3 scenario**, hold +0.01, max transition 0, Cell Area 484 260.58 (không đổi).
   - Lưu mốc **`routeOpt_timing_met.design`**.

Lệnh tương ứng nằm ở `scripts/eco/02_useful_skew_capture_buf.tcl` và `scripts/eco/03_vt_swap_width_lock_loop.tcl` (mục 28).

## 18. Đẩy margin setup và hold (giữ nguyên footprint)

**Khảo sát:**
- Có 52 path setup có slack < +0.020 ở −40°C.
- Hold sát nhất ở 125°C đều thuộc nhánh vào SRAM: `ram_in_op1_r_reg[11]` → `sram[9]_ram/I[11]` +0.005; `[7]` +0.008; `[129]` → `sram[13]_ram/I[1]` +0.011.
- Ba thanh ghi này dư setup đầu ra rất lớn (+4.43 đến +4.45).

**Bẫy footprint:** `SDFFX1_RVT` rộng 5.168 µm, còn `SDFFX1_HVT` rộng 6.840 µm.
- Vì vậy **không đổi** `ram_in_op1_r_reg[129]` sang HVT.
- Vòng lặp swap luôn có khóa `abs(width_cũ − width_mới) < 0.001`.

**Setup margin:**
- **Lượt 1:** trên `ss_Cmax_m40c_func`, 10 vòng, tổng 316 lần swap. −40°C lên +0.01.
  - Lộ ra path 125°C `s2_op2_reg[2][0]` → `s3_op2_reg[2][7]` +0.004. Path này có XNOR2X1_HVT 2.131 ns và NAND2X0_HVT 0.581 ns.
- **Lượt 2:** quét mọi scenario với slack < 0.020.
  - 125°C lên **+0.02**.
  - −40°C chạm giới hạn 100% LVT tại `bslice_post/s2_op1_reg[2][11]` → `s3_op1_reg[3][63]` (+0.006).

**Hold margin:**
- Đổi `ropt_mt_inst_25940` và `ropt_mt_inst_25938` từ NBUFFX2_LVT → **NBUFFX2_HVT**. Cả 3 Vt đều rộng 1.216 µm.
- Hold xấu nhất từ +0.005 lên **+0.011**; path thứ 2 +0.041, thứ 3 +0.053. Area không đổi.

## 19. Kết quả cuối và lưu block

Đóng rồi mở lại `bslice_routeOpt.nlib:bslice.design`, ICC2 trích xuất lại toàn bộ 101 419 net và SI từ đầu (`TIM-123`). Path setup sát nhất dịch 2 ps, từ +0.006 xuống **+0.004** (bảng 2 chữ số hiện `0.00`, TNS 0, NVE 0).

| Setup sát nhất (−40°C, 100% LVT) | Slack |
|---|:-:|
| `bslice_post/s2_op1_reg[2][11]` → `bslice_post/s3_op1_reg[3][63]` | +0.004 |
| `bslice_pre/s1_op2_reg[2][2]` → `bslice_post/s2_op2_reg[1][15]` | +0.008 |
| `bslice_pre/s1_op1_reg[0][31]` → `bslice_post/s2_op1_reg[3][15]` | +0.010 |

| Hold sát nhất (125°C) | Slack |
|---|:-:|
| `bslice_sram/ram_in_op1_r_reg[129]` → `sram[13]_ram/I[1]` | +0.011 |
| `ram_in_op1_r_reg[161]` → `sram[14]_ram/I[1]` | +0.041 |
| `ram_in_op1_r_reg[128]` → `sram[13]_ram/I[0]` | +0.053 |

**Lưu block và abstract:**
- `save_block -as bslice` chỉ ghi bản sao ra đĩa, **không đổi `current_block`**. Phải `close_blocks`, `open_block bslice.design` rồi mới chạy `create_abstract -read_only -timing_level full_interface`.
- `bslice.abstract`:
  - 9 568 leaf cell (giảm 89.58% so với 91 842);
  - 5 957 net có parasitics;
  - 7 488 cặp coupling cap;
  - 1 voltage area và congestion map.

**`nlib/bslice_routeOpt.nlib` hiện có:**
1. `bslice.design`: bản cuối;
2. `bslice.abstract`;
3. `bslice.frame`;
4. `routeOpt_timing_met.design`: mốc 0.00 / 0.00 / 0 trước khi đẩy margin.

Đã xóa 5 block cũ và 2 view tạm `new_ver_5pathvio`.

**Ghi chú:**
- `save_block -as bslice` đã ghi đè block `bslice` gốc của bước 08. Bản 08 nguyên trạng không còn; mốc trung gian còn lại là `routeOpt_timing_met`.
- Khi thoát GUI, hộp thoại "Save Modified Blocks" chỉ hiện `*bslice (abstract)`, do view read-only còn mở. Chọn **Discard All**.

---

# PHẦN D. HẠNG MỤC CÒN LẠI

## 20. 21 vi phạm `max_capacitance` (CHƯA SỬA)

Lỗi có ở cả `ss_Cmax_m40c_func` và `ss_Cmax_m40c_test`. Kiểm tra bằng `report_constraints -all_violators -max_capacitance`, vì `report_qor -summary` không hiện lỗi này.

| # | Net | Driver pin | Driver | Fanout | Giới hạn | Thực tế | Slack |
|:-:|---|---|---|:-:|:-:|:-:|:-:|
| 1 | `ZBUF_480` | `ZBUF_inst_24531/Y` | NBUFFX32_RVT | 16 | 168.00 | 192.50 | −24.50 |
| 2 | `HFSNET_3906` | `bslice_pre/popt_d_inst_8834/Y` | NBUFFX32_LVT | 33 | 168.00 | 189.28 | −21.28 |
| 3 | `ZBUF_426` | `ZBUF_inst_7269/Y` | NBUFFX32_RVT | 16 | 168.00 | 185.22 | −17.22 |
| 4 | `sram_out_net_472` | `sram_out_buf_472/Y` | NBUFFX32_LVT | **132** | 168.00 | 184.74 | −16.74 |
| 5 | `bslice_post/ZBUF_186` | `bslice_post/ZBUF_inst_7046/Y` | NBUFFX32 | 33 | 168.00 | 181.54 | −13.54 |
| 6 | `bslice_post/ZBUF_222` | `bslice_post/ZBUF_inst_7092/Y` | NBUFFX32 | 33 | 168.00 | 178.32 | −10.32 |
| 7 | `HFSNET_3405` | `bslice_pre/copt_d_inst_25465/Y` | NBUFFX32 | — | 168.00 | 176.89 | −8.89 |
| 8 | `HFSNET_2860` | `bslice_pre/copt_d_inst_25485/Y` | NBUFFX32 | — | 168.00 | 176.71 | −8.71 |
| 9 | `bslice_post/ZBUF_130` | `bslice_post/ZBUF_inst_6940/Y` | NBUFFX32 | — | 168.00 | 174.94 | −6.94 |
| 10 | `bslice_post/HFSNET_3877` | `bslice_post/HFSBUF_2714_2126/Y` | NBUFFX32 | — | 168.00 | 173.88 | −5.88 |
| 11 | `bslice_post/ZBUF_183` | `bslice_post/ZBUF_inst_7043/Y` | NBUFFX32 | — | 168.00 | 172.49 | −4.49 |
| 12 | `HFSNET_3866` | `bslice_pre/copt_d_inst_19654/Y` | NBUFFX32 | — | 168.00 | 171.41 | −3.41 |
| 13 | `ZBUF_464` | `ZBUF_inst_24520/Y` | NBUFFX32 | — | 168.00 | 170.65 | −2.65 |
| 14 | `ZBUF_353` | `ZBUF_inst_7073/Y` | NBUFFX16 (suy từ giới hạn 82) | — | 82.00 | 83.93 | −1.93 |
| 15 | `bslice_post/HFSNET_2883` | `bslice_post/HFSBUF_2718_1349/Y` | NBUFFX32 | — | 168.00 | 169.84 | −1.84 |
| 16 | `bslice_post/ZBUF_157` | `bslice_post/ZBUF_inst_7003/Y` | NBUFFX32 | — | 168.00 | 169.65 | −1.65 |
| 17 | `bslice_post/net_APSLS_116115` | `bslice_post/A154430/CO` | **FADDX1_LVT** | 1 | 8.00 | 9.56 | −1.56 |
| 18 | `bslice_post/ZBUF_424` | `bslice_post/ZBUF_inst_7396/Y` | NBUFFX32 | — | 168.00 | 169.28 | −1.28 |
| 19 | `HFSNET_2698` | `bslice_pre/BUFT_RR_12052/Y` | NBUFFX32 | — | 168.00 | 168.98 | −0.98 |
| 20 | `bslice_post/N461225` | `bslice_post/A153277/S` | **FADDX1_LVT** | 3 | 8.00 | 8.16 | −0.16 |
| 21 | `ZBUF_263` | `ZBUF_inst_24503/Y` | NBUFFX32 | — | 168.00 | 168.02 | −0.02 |

**Bằng chứng:**
1. **Không do ECO gây ra.** Không net nào trong 21 net này là net vào hay ra của 10 cell ECO Vt, và không cell ECO nào là driver.
2. **Có ở cả func và test**, vì SDC hai mode không khác nhau về max cap (mục 5.2).
3. **132 tải của `sram_out_net_472`** là các cổng tạo partial product của bộ nhân:
   - OA21X1_RVT 61, NAND2X0_LVT 21, NAND2X0_RVT 15, NAND2X1_LVT 7, AND2X1_LVT 7, AND2X1_RVT 5;
   - phần còn lại là các loại nhỏ hơn.
4. Các net này không bị `dont_touch`.

**Hướng sửa (chưa làm):**
- 2 net do FADDX1 kéo: upsize lên **FADDX2_LVT** (giới hạn 16, rộng hơn 0.304 µm, tức 2 site). Cần legalize.
- 19 net do NBUFFX32/16 kéo: driver đã là cỡ lớn nhất, nên phải **tách tải**:
  - `add_buffer`;
  - `legalize_placement -cells`;
  - `route_eco -reroute modified_nets_only -nets <net>` (chỉ route lại net đã sửa).
- Rủi ro: chạm vào timing đang có biên rất mỏng (+0.004). Nên làm trên bản `save_block -as`, mỗi lần một net, đo lại QoR sau mỗi lần.
- **Quyết định hiện tại:** giữ nguyên, chờ xác nhận với giảng viên (mục 2).

## 21. Low power, DRC, short, open, antenna

- **Low power:** đề cho bỏ qua. Bản hiện tại **vẫn giữ** 1197 switch, 512 ISO và UPF; 1709 cảnh báo MV-013 là vấn đề của UPF gốc.
  - Nếu phải xóa switch: tín hiệu `shutdown` nối kiểu high-fanout nên không cần nối lại tín hiệu.
  - Nhưng xóa toàn bộ switch đòi hỏi sửa bản copy UPF và làm lại PG. Nên hỏi giảng viên "xóa power switch" nghĩa là chạy lại flow không switch, hay chỉ bỏ qua.
- **DRC / short / antenna:** đề cho bỏ qua. Lần đo gần nhất có ghi nhận: `check_routes` 534 DRC.
- **Open:** đề cho bỏ qua, nhưng hai nguồn ghi khác nhau (2 open hay 0 open, mục 27). Bản cuối có 101 419 / 101 422 net detail routed. (chưa có số liệu) chạy `check_routes -open_net true -drc false -antenna false` trên `bslice.design`.

## 22. Bước 09 `chip_finish`: checklist (chưa chạy)

1. Kiểm tra 09 mở đúng lib và block:
   ```
   grep -n -E "open_lib|open_block|copy_lib|cp -rf" scripts/09_chip_finish.tcl
   ```
   Block cuối đã lưu đúng tên `bslice` trong `bslice_routeOpt.nlib`.
2. Phần ICV DRC và metal fill (`signoff.check_drc.runset`, `signoff.create_metal_fill.runset`) cần runset trong `ref/icv_runsets`. Đề cho bỏ qua DRC, nên có thể tạm comment nếu máy ảo không chạy được ICV.
3. Sau filler (`SHFILL*`) và `connect_pg_net -automatic`, chạy lại các lệnh sau để xác nhận filler không đổi timing:
   - `report_qor -summary`;
   - `report_timing -scenarios [all_scenarios] -max_paths 3 -nosplit -significant_digits 3`, cả max và min;
   - `report_constraints -scenarios [all_scenarios] -all_violators -nosplit -max_transition -max_capacitance`.
4. Xuất dữ liệu theo script 09 (GDS, netlist, DEF, SPEF/SDF nếu có). (chưa có số liệu) kết quả sau khi chạy.

---

# PHẦN E. TỔNG KẾT

## 23. Timeline QoR toàn dự án

| Mốc | 125°C setup WNS | −40°C setup WNS / TNS / NVE | Hold (WNS) | Max tran | Ghi chú |
|---|:-:|:-:|:-:|:-:|---|
| Placement lần đầu | — | −8.15 | — | — | |
| Placement trước `[SUA 6]` | −2.11 | −5.53 / −2376.55 / 711 | — | — | SRAM tri-state chưa buffer, DRC 9 910 |
| Sau `final_opto` (512 buffer) | −0.04 | −0.68 / −172.15 / 482 | — | — | DRC 96 |
| Chốt placement (`refine_opt`) | +0.04 | −0.24 / −43.23 / 380 | — | 7 | nút thắt `oeb_reg`; cell area (netlist) 496 252.36 |
| CTS / post-CTS / route | (chưa có số liệu) | (chưa có số liệu) | (chưa có số liệu) | | CCD xóa lỗi `oeb_reg` |
| Sau 08 (`route_opt` × 2) | 0.00 | −0.03 / −0.11 / 10 | +0.01 | 0 | tắt SI → −0.00 / 1 |
| ECO đổi Vt 10 cell | 0.00 | −0.03 / −0.08 / 5 | +0.01 | 0 | còn "bức tường" 5 path |
| Capture buffer 1 + swap | — | −0.02 / −0.05 / 4 | +0.01 | 0 | |
| Capture buffer 2 | — | −0.00 / −0.00 / 1 | +0.01 | 0 | |
| **Capture buffer 3** | 0.00 | **0.00 / 0.00 / 0** | +0.01 | 0 | lưu `routeOpt_timing_met` |
| Đẩy margin | +0.02 | +0.01 / 0 / 0 | +0.011 | 0 | worst setup +0.006 |
| **Bản cuối (mở lại, full extract)** | **+0.02** | **0.00 / 0.00 / 0** (worst **+0.004**) | **+0.011** | **0** | Cell Area 484 260.58 |

## 24. Trạng thái cuối so với yêu cầu đồ án

| Yêu cầu | Trạng thái |
|---|---|
| Đúng flow, đúng tên block, full flow | 01–08 xong, block `bslice`. **09 chưa chạy** |
| Clean setup | **Đạt** trên cả 3 scenario: worst +0.004 (−40°C), +0.02 (125°C). Theo GBA, timer ICC2 |
| Clean hold | **Đạt**: worst +0.011 (125°C, path vào SRAM) |
| Clean transition | **Đạt**: 0 vi phạm |
| Clean capacitance | **Chưa**: 21 vi phạm (mục 20). Một bản ghi chép khác ghi được miễn, (chờ xác nhận với giảng viên) |
| Low power | Bỏ qua theo đề; switch, ISO và UPF vẫn còn trong design |
| DRC / short / open / antenna | Bỏ qua theo đề; số open cuối (chưa có số liệu) |

## 25. Bài học rút ra

**Cách làm việc:**
1. **Mỗi lần chạy chỉ đổi một thứ**, ghi số liệu trước và sau. Luôn chạy `icc2_shell -f script | tee log`, và so thời gian của log với nlib trước khi đọc.
2. **Thử trong bộ nhớ trước, sửa thật sau:** `size_cell` → đo → trả về. Chỉ save khi đã chứng minh có lợi; giữ điểm khôi phục bằng `save_block -as`.
3. **Không đoán cú pháp ICC2 2018.** Nhiều lệnh và option của bản mới không có (`generate_pg_script`, `refine_opt.flow.effort`…), nên luôn `man` / `report_app_options` trước.
4. **Dán script vào terminal dễ hỏng:** dòng dài bị cắt khi copy từ vim, dấu nhắc `?` dính vào `proc`. Nên `source` file và viết lệnh một dòng.

**Powerplan:**

5. **`compile_pg` không tự cắt rail tại power switch**, và `check_pg_drc` không phát hiện rail chập với chân cell.
6. **Dời macro phải xét mọi strap của mọi net trên mọi layer**, vì strap đè mép macro sinh lỗi via.

**Placement:**

7. **Net tri-state không buffer được:** phải chèn buffer tường minh trên chân có một driver, trước `initial_drc`.

**Timing post-route:**

8. **Đọc các khóa của flow:** `mark_clock_trees -fix_sinks -dont_touch` ở post-CTS chặn `route_opt` sửa flop và clock.
9. **Đổi Vt cùng footprint không cần `route_eco`.** `route_eco` mặc định sửa DRC cả design và có thể phá timing (5 → 56 vi phạm).
10. **Cẩn thận với "bức tường" path cân bằng:** path report chỉ có một cell RVT không có nghĩa đổi cell đó là đủ. Luôn kiểm tra `-nworst`. Phải tác động sau điểm hội tụ hoặc vào clock.
11. **Upsize không phải lúc nào cũng tốt:** input cap lớn hơn có thể làm chậm tầng trước nhiều hơn phần lợi.
12. **Useful skew làm tay:** đổi Vt leaf clock buffer phía capture là cách sạch nhất ở post-route, vì cùng footprint và hoàn tác được ngay. Nhưng phải đo **biên setup đầu ra** (s2 → s3) và **biên hold đầu vào** của mọi sink trước khi làm.
13. **Khi đổi Vt tự động, luôn khóa điều kiện cùng width.** Trên SAED32, một số cell HVT (SDFFX1_HVT) rộng hơn RVT/LVT.

**Báo cáo và lưu block:**

14. **`report_qor -summary` làm tròn 2 chữ số và không hiện max cap theo từng scenario.** Dùng `-significant_digits 3` và `report_constraints -all_violators`.
15. **`save_block -as` không đổi `current_block`.** Muốn làm việc trên bản mới thì phải `open_block` bản đó.

## 26. Câu hỏi bảo vệ đồ án (tham khảo)

1. **Vì sao setup xấu nhất ở −40°C còn hold sát nhất ở 125°C?**
   Do temperature inversion ở công nghệ 32 nm với điện áp thấp. Khi nhiệt độ giảm, Vth tăng làm dòng giảm nhiều hơn phần lợi từ độ linh động, nên mạch ở −40°C chậm hơn ở 125°C.
2. **Vì sao placement ban đầu âm −5.53 ns, sửa thế nào?**
   Output `O[0..31]` của 16 SRAM là tri-state nên ICC2 không chèn buffer. Chèn 512 buffer NBUFFX8_LVT trước `initial_drc`; WNS về −0.68 (final_opto) rồi −0.24 (refine_opt).
3. **Vì sao −0.24 ns ở placement lại sạch sau CTS?**
   Mọi path vi phạm xuất phát từ `oeb_reg`, mà `oeb_reg/D` nối thẳng port `cmd[7]` không bị ràng buộc. CCD ở bước 05 kéo clock `oeb_reg` sớm hơn, sửa hết 380 path.
4. **Vì sao không upsize hay gỡ cặp inverter để sửa 5 path cuối?**
   Đã đo thực tế. Upsize làm QoR xấu dần từ −0.03 / 5 đến −0.08 / 28. Cặp INVX4 → INVX16 đang lái dây 576 µm tới flop đích, không gỡ được.
5. **Useful skew đã dùng hoạt động thế nào, vì sao không cần `route_eco`?**
   - Launch và capture chỉ tách nhau ở tầng leaf buffer cuối.
   - Đổi 3 buffer capture LVT → RVT (cùng width 6.384 µm) làm trễ capture khoảng +0.06 ns, hold đầu vào dư +0.71 đến +1.15.
   - Các path s2 → s3 bị lộ được sửa bằng đổi Vt cùng footprint.
   - Không dịch cell nào, nên không có open net và không cần route lại.
6. **Vì sao mở lại block, setup hiện 0.00 thay vì 0.01?**
   Mở lại block thì ICC2 trích xuất lại toàn bộ net và SI. Path sát nhất dịch 2 ps, từ +0.006 xuống +0.004; làm tròn 2 chữ số thành 0.00, vẫn TNS 0, NVE 0.
7. **Còn 21 lỗi max cap, vì sao chưa sửa?**
   Lỗi có từ trước ECO, ở cả func và test. 19 net do driver cỡ lớn nhất kéo, nên phải tách tải bằng `add_buffer` và route cục bộ; cách này có nguy cơ phá biên timing +0.004. Đang chờ xác nhận yêu cầu với giảng viên. (Trả lời thật, không nói là đã sạch.)
8. **GBA hay PBA?**
   Kết quả cuối sạch theo GBA, là chế độ mặc định và bi quan hơn. PBA chỉ dùng để chẩn đoán (ví dụ [1][11]: GBA −0.033, PBA −0.014).

## 27. Số liệu chưa khớp giữa các nguồn (đã chọn bản nào)

| # | Nội dung | Bản ghi (1) | Bản ghi (2) | Bản dùng trong file này |
|:-:|---|---|---|---|
| 1 | Bố trí 16 SRAM | lưới 4 × 4 sát cạnh trái (tọa độ đo, script 02) | "2 hàng, 8 trên 8 dưới, giữa die" | **Bản ghi (1)**, có tọa độ đo |
| 2 | Max cap | đề yêu cầu "clean … capacitance" | "được phép bỏ qua" | Ghi là **còn mở, (chờ xác nhận với giảng viên)** |
| 3 | Open net | đề cho bỏ qua; `check_routes` trên `new_ver_5pathvio`: 534 DRC, 2 open | mục tiêu "0 open"; lần `route_eco`: 534 DRC, 0 open | Ghi cả hai; số cuối (chưa có số liệu) |
| 4 | Biên useful skew phía launch | setup nhỏ nhất vào `s1_op*_reg` +0.159; hold nhỏ nhất ra từ s1 +0.550 | theo từng buffer: +0.2064 / +0.0898; hold +0.6892 / +0.6455 | Có thể khác tập flop hoặc scenario lúc đo. Hướng launch không dùng, nên không ảnh hưởng kết quả |
| 5 | Cell area chốt placement | — | 499 319.88 (Total Cell Area) và 496 252.36 (Cell Area netlist) | Hai loại area khác nhau, ghi kèm nhãn |
| 6 | Chữ "sign-off" | — | "SIGN-OFF bslice.design" | Nghĩa là **kết quả cuối trong ICC2**, chưa qua StarRC/PrimeTime |
| 7 | Lệnh swap đợt 1–2 ở mục 17 | — | đợt 2 dùng `-nworst 5`; script 10.2 dùng `-nworst 3`, `-max_paths 300` | Script trong `eco/03_…` là bản dùng cho lượt margin; lệnh chính xác của đợt 1–2 không được lưu |

---

# PHẦN F. THAM CHIẾU

## 28. Cẩm nang lệnh đã kiểm chứng trên O-2018.06-SP1

**Chẩn đoán timing:**
```tcl
report_qor -summary
report_timing -scenarios [all_scenarios] -max_paths 5 -nosplit -significant_digits 3
report_timing -scenarios [all_scenarios] -delay_type min -max_paths 5 -nosplit -significant_digits 3
report_timing -to [get_pins {bslice_post/s2_op1_reg[1][11]/D}] -pba_mode path -nosplit -significant_digits 3 -input_pins -nets -transition_time -crosstalk_delta
report_constraints -scenarios [all_scenarios] -all_violators -nosplit -max_transition -max_capacitance
report_timing -from bslice_pre/s1_op1_reg[2][17]/CLK -to bslice_post/s2_op1_reg[1][11]/D -path_type full_clock_expanded -max_paths 1 -nosplit -nets -significant_digits 3
check_routes -open_net true -drc false -antenna false
```

**Thử nghiệm in-memory và kiểm tra "bức tường":**
```tcl
proc m {tag} { global wall; echo "===== $tag"; foreach p $wall { echo "  $p  [get_attribute [get_timing_paths -to [get_pins $p]] slack]" }; report_qor -summary }
foreach_in_collection p [get_timing_paths -to [get_pins {bslice_post/s2_op1_reg[1][11]/D}] -nworst 10 -max_paths 10] { echo "[get_object_name [get_attribute $p startpoint]] slack=[get_attribute $p slack]" }
```

**Shell (phân tích report):**
```bash
awk '/Startpoint:/{sp=$2} /Endpoint:/{ep=$2} /slack \(/{print ep, $NF, "from", sp}' reports/routeOpt_setup.rpt
awk '/Endpoint:/{ep=$2} /_RVT\)/{c=$1; sub(/\/[^\/]*$/,"",c); print ep, c}' v0.rpt | sort -u
grep -E "Date|Startpoint:|Endpoint:|slack \(" pba5_new.rpt
```

**Script trong thư mục `scripts/`:**

| File | Việc |
|---|---|
| `04_placement_design.tcl` | có `[SUA 6]` chèn 512 buffer output SRAM |
| `diag/capture_buf_margin.tcl` | đo sink, min_out_setup, min_in_hold của leaf clock buffer |
| `eco/01_eco_vt_swap_10cell.tcl` | ECO đổi Vt 10 cell, **không** `route_eco` |
| `eco/02_useful_skew_capture_buf.tcl` | đổi một leaf buffer capture NBUFFX32_LVT → RVT |
| `eco/03_vt_swap_width_lock_loop.tcl` | vòng lặp đổi RVT/HVT → LVT có khóa width |
| `eco/04_hold_margin_sram.tcl` | 2 buffer NBUFFX2_LVT → HVT |
| `eco/05_save_bslice_abstract.tcl` | `save_block -as bslice`, mở lại, `create_abstract` |
