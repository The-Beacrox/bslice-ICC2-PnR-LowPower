> Báo cáo trung gian ở giai đoạn placement (trước CTS). Kết quả cuối của dự án nằm trong `README.md` và `results/`.

# BÁO CÁO TỔNG HỢP DATA & TIMING LOG — BLOCK `bslice` (GIAI ĐOẠN PLACEMENT -> PRE-CTS)

> **Mục đích tài liệu:** Cung cấp toàn bộ bối cảnh thiết kế, lịch sử các lệnh đã chạy, dữ liệu timing/DRV/Vth/physical chi tiết từ bước sửa script `[SUA 6]` đến trạng thái chốt sau `refine_opt`, để tiếp tục phân tích tối ưu Timing ở Placement hoặc chuyển sang CTS (`05_cts_design.tcl`).

---

## 1. THÔNG TIN THIẾT KẾ & MÔI TRƯỜNG CHẠY

* **Tool EDA:** Synopsys IC Compiler II (ICC2) — Version `O-2018.06-SP1`
* **Block / Library:** `bslice` (`bslice_placement.nlib:bslice.design`)
* **Công nghệ / Thư viện:** SAED32 (`saed32_lvt_std`, `RVT`, `HVT`, `saed32cell_svt`)
* **Macro:** 16 khối SRAM (`SRAMLP1RW64x32`, đặt thành 2 hàng: 8 trên, 8 dưới ở vùng giữa chip)
* **Kích thước lõi (Core / Bounding Box):**
  * Design Bounding Box: `(0.00, 0.00, 1744.29, 628.76)` um
  * Chip Core shape: `(20000 20000) (17422480 6256560)` (Site map `unit` tại `{2 2} {1742.25 625.656}`, `11449 sites x 373 rows`)
* **UPF / Power Domains:** 1 Power Domain, 1 Voltage Area (`DEFAULT_VA`), 3 Supply Nets (`VDD_LOW`, `VDD_LOW_SW`, `VSS`). Có Power Switches (`1,197` 2-row cells) và Isolation Cells (`*_UPF_ISO`).
* **Routing Layers:** 10 lớp (`M1`–`M9`, `MRDL`). Cell routing: `Min = M1`, `Max = M8`.
* **Clock & Constraints:**
  * Clock chính: `SYS_CLK`, chu kỳ = `5.10 ns`, `clock network delay (ideal) = 0.00 ns`, `clock uncertainty = -0.20 ns`.
  * 3 Scenarios đang bật:
    1. `ss_Cmax_125c_func` (Mode `func`, Corner `ss_Cmax_125c`)
    2. `ss_Cmax_m40c_func` (Mode `func`, Corner `ss_Cmax_m40c`)
    3. `ss_Cmax_m40c_test` (Mode `test`, Corner `ss_Cmax_m40c`)

---

## 2. BẢNG SO SÁNH TIẾN TRÌNH QOR QUA CÁC GIAI ĐOẠN

| Giai đoạn | `ss_Cmax_125c_func` (WNS / TNS / NVE) | `ss_Cmax_m40c_func & test` (WNS / TNS / NVE) | Cell Area (Total) | Nets with DRC Viol | `low_vt` Cell Ratio |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Bản cũ (trước `[SUA 6]`, đã xong `final_opto`)** | *(không ghi chi tiết)* | `-5.53` / — / — | — | `9,910` | `63.79%` |
| **Đầu `initial_drc` (sau `[SUA 6]` chèn 512 buf)** | `-4.19` / `-1568.80` / `966` | `-5.60` / `-3299.72` / `1096` | `471,200` | *(MaxTranCost 5648)* | — |
| **Sau `initial_drc`** | `-2.02` / `-570.76` / `753` | `-3.71` / `-2273.29` / `1055` | `477,658.17` | `3,349` | `40.75%` |
| **Sau `place_opt -from initial_opto -to final_opto`** | `-0.04` / `-0.18` / `8` | `-0.68` / `-172.15` / `482` | `488,704.80` | `96` | `63.14%` |
| **Sau `refine_opt` (Mốc hiện tại tốt nhất)** | **`+0.04` / `0.00` / `0` (MET)** | **`-0.24` / `-43.23` / `380`** | **`499,319.88`** | **`38`** | **`66.39%`** |
| *(Thử nghiệm upsize `oeb_reg` X1->X2 — ĐÃ HOÀN TÁC)* | `+0.03` / `0.00` / `0` | `-0.28` / `-52.14` / `409` | `499,320.39` | `38` | — |

---

## 3. LỊCH SỬ CHI TIẾT TỪNG GIAI ĐOẠN CHẠY

### 3.1. Sửa Script `[SUA 6]` (Chèn Buffer đầu ra SRAM) & `initial_drc`
* **Kết quả `[SUA 6]`:**
  * `SRAM O pins se chen buffer: 512   bo qua: 0` (chèn buffer `sram_out_buf_*` cho đúng 512 chân dữ liệu `O[0..31]` của 16 SRAM, không dính 16 chân `OEB`, sạch lỗi `MV-009` và `Error:`).
* **Lệnh chạy:** `place_opt -from initial_drc -to initial_drc` -> `save_block` -> `route_global -congestion_map_only true`.
* **Thống kê `initial_drc`:**
  * Buffer-tree drivers: `3,891`. Deleted: `2,997` (2,019 buf, 978 inv). Added: `3,507` (2,239 buf, 1,268 inv). Drivers sized: `534 (13.72%)`.
  * `MAX TRAN COST` giảm từ `5648.063` xuống `299.119`; `MAX CAP COST` giảm từ `1.093e+06` xuống `54366.867`.
  * Global Route Congestion (phase3): Both Dirs Overflow = `1,791` (`0.32%`), Macro areas overflow = `0 (0.00%)`, Total WL = `3,585,100.75`.
  * Worst path lúc này (`-3.71 ns`): `oeb_reg` -> `sram[3]_ram/O[27]` (`1.10 ns`) -> `sram_out_buf_307 (NBUFFX8_LVT)` (`1.24 ns`) -> `bslice_pre/mult_50` (còn nhiều `FADDX1_RVT`, `AO22X1_RVT`) -> `bslice_pre/s1_op2_reg[1][37]`.

### 3.2. Chạy tiếp `place_opt -from initial_opto -to final_opto`
* Do lúc đầu bỏ sót chặng này, đã chạy tiếp trực tiếp trên block đã lưu sau `initial_drc`.
* **Kết quả:**
  * `ss_Cmax_125c_func`: WNS `-0.04`, TNS `-0.18`, NVE `8` (path tệ nhất còn `NAND2X0_HVT` tốn `0.63 ns` và `AO22X1_RVT` tốn `0.20 ns`).
  * `ss_Cmax_m40c_func/test`: WNS `-0.68`, TNS `-172.15`, NVE `482`.
  * Path tệ nhất ở `-40°C` (`oeb_reg` -> `sram[13]_ram/O[27]` -> `sram_out_buf_115 (NBUFFX2_LVT)` -> `bslice_pre/s1_op1_reg[3][51]`): **100% cell đã là `LVT`**.
  * DRC giảm từ `3,349` xuống `96` nets.

### 3.3. Chạy `refine_opt` với Timing Effort High
* **Các lệnh đã chạy:**
  ```tcl
  group_path -name SYS_CLK -weight 5 -critical_range 0.7
  set_app_options -name opt.timing.effort -value high
  # Lưu ý: lệnh set_app_options -name refine_opt.flow.effort -value high báo lỗi CMD-013 trên ICC2 2018.06-SP1 và bị bỏ qua.
  refine_opt
  ```
* **Cảnh báo phát sinh trong log `refine_opt`:**
  * `Warning: Net HFSNET_619 has MV violations. Buffering will be limited. (OPT-007)`
* **Kết quả sau `refine_opt`:**
  * `ss_Cmax_125c_func` đóng timing hoàn toàn: **WNS `+0.04`, TNS `0.00`, NVE `0`**.
  * `ss_Cmax_m40c_func/test` giảm mạnh từ `-0.68 ns` xuống **`-0.24 ns`** (TNS giảm từ `-172.15` xuống `-43.09`, NVE giảm từ `482` xuống `379`).
  * DRC nets giảm từ `96` xuống **`38`**.

### 3.4. Thử nghiệm Manual ECO (`size_cell` trên `oeb_reg`) & Hoàn tác
* Thư viện `SDFFASX*_LVT` chỉ có 2 size: `SDFFASX1_LVT` và `SDFFASX2_LVT`.
* Thử upsize `oeb_reg` từ `SDFFASX1_LVT` -> `SDFFASX2_LVT` + `legalize_placement -incremental` + `update_timing`.
* **Kết quả:** Tệ đi từ `-0.24 ns` thành `-0.28 ns` (TNS `-52.14`, NVE `409`) do tải sau `oeb_reg/Q` rất nhẹ (chỉ 1 `INVX4_LVT`), tăng size FF làm tăng intrinsic delay, cộng thêm tính lại RC ở mode `RDE`.
* **Hành động:** Đã hoàn tác `oeb_reg` về lại `SDFFASX1_LVT`.

---

## 4. BÁO CÁO TIMING CHI TIẾT Ở TRẠNG THÁI HIỆN TẠI

### 4.1. `report_qor -summary` (Trạng thái chốt hiện tại)
```text
Timing
---------------------------------------------------------------------------
Context                                 WNS            TNS            NVE
---------------------------------------------------------------------------
ss_Cmax_125c_func  (Setup)             0.04           0.00              0
ss_Cmax_m40c_func  (Setup)            -0.24         -43.23            380
ss_Cmax_m40c_test  (Setup)            -0.24         -43.23            380
Design             (Setup)            -0.24         -43.23            380

Design             (Hold)                --           0.00              0
---------------------------------------------------------------------------

Miscellaneous
---------------------------------------------------------------------------
Cell Area (netlist):                         496252.36
Cell Area (netlist and physical only):       499319.88
Nets with DRC Violations:       38
```

### 4.2. Full Critical Path — Corner `ss_Cmax_m40c` (WNS = `-0.24 ns`, 100% LVT)
```text
  Startpoint: oeb_reg (rising edge-triggered flip-flop clocked by SYS_CLK)
  Endpoint: bslice_pre/s1_op1_reg[1][43] (rising edge-triggered flip-flop clocked by SYS_CLK)
  Mode: func | Corner: ss_Cmax_m40c | Scenario: ss_Cmax_m40c_func | Path Group: SYS_CLK

  Point                                            Incr      Path  
  ------------------------------------------------------------------------
  clock SYS_CLK (rise edge)                        0.00      0.00
  clock network delay (ideal)                      0.00      0.00
  oeb_reg/CLK (SDFFASX1_LVT)                       0.00      0.00 r
  oeb_reg/Q (SDFFASX1_LVT)                         0.45      0.45 r
  popt_d_inst_8065/Y (INVX4_LVT)                   0.07      0.52 f
  popt_d_inst_8190/Y (INVX4_LVT)                   0.07      0.60 r
  bslice_sram/sram[12]_ram/O[3] (SRAMLP1RW64x32)   0.31      0.91 f
  SGI20_14614/Y (IBUFFX32_LVT)                     0.32      1.22 r
  BINV_R_4664/Y (INVX32_LVT)                       0.04      1.26 f
  bslice_pre/SGI164_15636/Y (XOR2X2_LVT)           0.19      1.45 r
  bslice_pre/SGI105_13311/Y (OR2X2_LVT)            0.14      1.59 r
  bslice_pre/SGI106_13312/Y (INVX16_LVT)           0.05      1.64 f
  bslice_pre/mult_48/ctmi_141495/Y (AO22X1_LVT)    0.11      1.76 f
  bslice_pre/mult_48/U_5087/CO (FADDX2_LVT)        0.19      1.95 f
  bslice_pre/mult_48/SGI14_171188/Y (NAND2X2_LVT)  0.16      2.10 r
  bslice_pre/mult_48/SGI15_171180/Y (AOI21X1_LVT)  0.11      2.22 f
  bslice_pre/mult_48/SGI32_168205/Y (OA21X1_LVT)   0.11      2.32 f
  bslice_pre/ctmTdsLR_1_210988/Y (OR3X1_LVT)       0.17      2.49 f
  bslice_pre/RLB_15618/Y (INVX4_LVT)               0.05      2.55 r
  bslice_pre/SGI43_13707/Y (OAI221X2_LVT)          0.17      2.72 f
  bslice_pre/SGI56_15486/Y (XNOR2X2_LVT)           0.14      2.86 r
  bslice_pre/mult_48/SGI17_168472/Y (INVX1_LVT)    0.03      2.89 f
  bslice_pre/mult_48/SGI15_168470/Y (AO22X1_LVT)   0.15      3.04 f
  bslice_pre/SGI82_15597/Y (OA22X1_LVT)            0.15      3.19 f
  bslice_pre/SGI60_16289/Y (OR2X2_LVT)             0.11      3.30 f
  bslice_pre/ctmTdsLR_3_183635/Y (XOR3X2_LVT)      0.23      3.52 f
  bslice_pre/ctmTdsLR_4_183636/Y (NOR3X2_LVT)      0.19      3.71 r
  bslice_pre/ctmTdsLR_2_222205/Y (OA21X1_LVT)      0.10      3.82 r
  bslice_pre/ctmTdsLR_2_239427/Y (NAND2X0_LVT)     0.05      3.86 f
  bslice_pre/SGI59_13825/Y (NAND3X0_LVT)           0.07      3.93 r
  bslice_pre/ctmTdsLR_1_201601/Y (NAND2X4_LVT)     0.12      4.05 f
  bslice_pre/ctmTdsLR_2_217451/Y (AO21X1_LVT)      0.08      4.12 f
  bslice_pre/ctmTdsLR_1_217450/Y (AO21X1_LVT)      0.10      4.22 f
  bslice_pre/ctmTdsLR_1_216678/Y (INVX4_LVT)       0.05      4.27 r
  bslice_pre/popt_d_inst_8123/Y (INVX8_LVT)        0.04      4.31 f
  bslice_pre/SGI101_15586/Y (AOI21X2_LVT)          0.19      4.50 r
  bslice_pre/SGI102_15587/Y (INVX8_LVT)            0.06      4.56 f
  bslice_pre/mult_48/SGI36_164443/Y (AND2X2_LVT)   0.13      4.69 f
  bslice_pre/ctmTdsLR_4_242076/Y (AO21X1_LVT)      0.14      4.83 f
  bslice_pre/ctmTdsLR_1_242073/Y (AO21X1_LVT)      0.08      4.91 f
  bslice_pre/s1_op1_reg[1][43]/D (SDFFX1_LVT)      0.00      4.91 f
  data arrival time                                          4.91

  clock SYS_CLK (rise edge)                        5.10      5.10
  clock uncertainty                               -0.20      4.90
  library setup time                              -0.23      4.67
  data required time                                         4.67
  slack (VIOLATED)                                          -0.24
```

### 4.3. Full Critical Path — Corner `ss_Cmax_125c` (WNS = `+0.04 ns`, MET)
* **Startpoint:** `bslice_post/s2_op2_reg[3][4]` -> **Endpoint:** `bslice_post/s3_op2_reg[3][15]`
* **Arrival:** `4.64 ns`, **Required:** `4.68 ns` (setup `-0.22`), **Slack:** **`+0.04 ns (MET)`**.
* Đường này vẫn còn nhiều `RVT`/`HVT` (`DELLN2X2_RVT`, `OAI21X1_RVT`, `NAND2X0_HVT`, `NAND2X0_RVT`), chứng tỏ các nhánh ngoài `oeb_reg` vẫn còn dư địa tối ưu lớn.

### 4.4. Phân tích Top Violating Paths & Đầu vào của `oeb_reg`
* **Toàn bộ Top 20 path vi phạm ở `-40°C` (`-0.24` đến `-0.22 ns`) đều xuất phát từ duy nhất `oeb_reg`** đi qua SRAM tới các thanh ghi `bslice_pre/s1_op1_reg[1/3][*]` và `bslice_pre/s1_op2_reg[1/3][*]` (ví dụ: `s1_op1_reg[1][43, 45, 46, 62, 33, 38, 53, 48, 51, 17, 20, 49]`, `s1_op1_reg[3][19, 62, 63, 51, 53]`, `s1_op2_reg[1][53]`, `s1_op2_reg[3][44, 55]`).
* **Kiểm tra đầu vào của `oeb_reg/D`:**
  * `report_timing -scenarios ss_Cmax_m40c_func -to [get_pins oeb_reg/D] -path_type short` -> **`No paths.`** (Không có ràng buộc setup ở đầu vào `oeb_reg`).
  * `get_object_name [all_fanin -to [get_pins oeb_reg/D] -flat -startpoints_only]` -> **`cmd[7]`** (nối trực tiếp từ primary input port `cmd[7]`).
  * **Nhận định quan trọng:** Vì `oeb_reg/D` không có đường timing ràng buộc, ở bước CTS (`clock_opt`) có thể dùng **Useful Skew (CCD)** đẩy clock đến `oeb_reg` sớm hơn `~0.25–0.30 ns` để cứu đồng loạt cả 380 path mà không làm hỏng setup đầu vào của `oeb_reg`.

---

## 5. PHÂN BỐ THRESHOLD VOLTAGE (`report_threshold_voltage_groups`)

| Vth Group | Cell Count | Cell % | Cell Area | Area % |
| :--- | :---: | :---: | :---: | :---: |
| `high_vt` | `6,469` | `7.02%` | `27,774.38` | `5.56%` |
| `low_vt` | `61,183` | `66.39%` | `236,509.96` | `47.37%` |
| `normal_vt` | `24,494` | `26.58%` | `82,585.87` | `16.54%` |
| `saed32cell_svt` (16 SRAM) | `16` | `0.02%` | `152,449.66` | `30.53%` |
| **Total** | **`92,162`** | **`100.00%`** | **`499,319.88`** | **`100.00%`** |

* `Low vth groups`: `0 (0.00%)` (không đặt trần giới hạn LVT).
* Không tính 16 SRAM, tỷ lệ diện tích standard cell `low_vt` hiện là `~68.2%`; toàn chip còn `33.6%` số cell là `RVT`/`HVT`, nhưng riêng critical path `-0.24 ns` đã là `100% LVT`.

---

## 6. KIỂM TRA VẬT LÝ, UPF/MV, PG, DRV & FANOUT (PRE-CTS SANITY)

### 6.1. Utilization & Congestion & Cell Density
* **`report_utilization`:**
  * Utilization Ratio: **`0.3751` (`37.51%`)**
  * Total Area: `1,085,316.1067` | Total Capacity Area: `916,670.2146` | Total Area of cells: `343,802.6993`
  * Excluded: `hard_macros = 154,763.5302`, `hard_blockages = 178,122.1161`
* **`report_congestion`:**
  * Both Dirs: Total overflow = `629`, Max = `4`, GRCs = **`622 (0.08%)`**
  * H routing: Total overflow = `625`, Max = `2`, GRCs = `621 (0.16%)`
  * V routing: Total overflow = `4`, Max = `4`, GRCs = `1 (0.00%)`
* **Bản đồ Cell Density (GUI):**
  * Bins `> 1.000`: **`0`** | `0.9–1.0`: `74` | `0.8–0.9`: `130` | `0.7–0.8`: `430`.
  * Mật độ cao tập trung phía bên trái khối SRAM (do gom logic timing-driven); có 2 cụm cell tách rời ở mép ngoài cùng bên trái (do bám I/O port và `magnet_placement` của ISO cells).

### 6.2. Legality (`check_legality -verbose`)
* Moveable violations: **`0`** | AppFixed: **`0`** | UserFixed: **`16` overlap** (là 16 khối SRAM cố định từ bước Floorplan).
* `spacing_rule`, `cell_on_site`, `legal_orient`, `pg_drc`: đều **`0`**.

### 6.3. Multi-Voltage & PG Connectivity
* **`check_mv_design`:** **`0` errors**, **`1,709` warnings (`MV-013`)**:
  * Nội dung: `Driver pin 'isolate' [VDD_LOW_SW, SNPS_INT_OFF] is less always-on than load pin 'snps_PD_BSLICE__iso0_snps_result[*]_UPF_ISO/ISO' [VDD_LOW, SNPS_INT_ON]`.
  * Toàn bộ các rule khác (Power domain, Supply set/net/port, Isolation/Switch cell, PG pin, Signal pin): `No errors or warnings`.
* **`check_pg_connectivity`:**
  * `VDD_LOW`: `0` floating wires/vias/macros, **`1,709` floating std cells** (chính là power switches + ISO cells chờ secondary PG routing).
  * `VSS`: `37` floating wires, `0` floating std cells/macros.
  * `VDD_LOW_SW`: `5` floating wires, `0` floating std cells, **`16` floating hard macros**.

### 6.4. Vi phạm DRV còn lại (`report_constraints -all_violators -max_transition -max_capacitance`)
Trong scenario `ss_Cmax_m40c_test` có tổng cộng `28` vi phạm (trên toàn design `report_qor` ghi nhận `38` nets):
* **7 lỗi `max_transition`** (Required `0.14 ns`, đều rất nhẹ từ `-0.00` đến `-0.02 ns`):
  * `bslice_post/s2_op1[24]` (`0.16`, slack `-0.02`), `HFSNET_4075` (`0.15`, `-0.01`), `bslice_post/s2_op1[75]` (`0.15`, `-0.01`), `HFSNET_2692` (`0.14`, `-0.01`), `bslice_post/s2_op2[133]` (`0.14`, `-0.01`), `bslice_post/s2_op2[30]` (`-0.00`), `bslice_post/s2_op2[145]` (`-0.00`).
* **21 lỗi `max_capacitance`:**
  * Nặng nhất: `sram_out_net_242` (`102.06` vs `82.00`, slack `-20.06`), `sram_out_net_472` (`183.64` vs `168.00`, slack `-15.64`), `BUFT_net_6320` (`-4.07`), `BUFT_net_6410` (`-3.82`).
  * 17 net còn lại đều vi phạm rất nhẹ (`< 2 fF`, từ `-1.89` đến `-0.00`).

### 6.5. High-Fanout Nets (`report_net_fanout -threshold 50`)
* **Clock nets (chưa chạy CTS):** `clk` (535), `clock_gate_net_518` (768), `bslice_pre/.../clk_clock_gate_s1_op2_reg_1` (256), `bslice_post/.../clk_clock_gate_s2_op2_reg_1` (512).
* **Data nets:** `sram_out_net_216` (132), `sram_out_net_472` (132), `sram_out_net_57` (73), `sram_out_net_59` (72), `BUFT_net_6589` (68), `bslice_post/popt_net_3234` (67).

---

## 7. TÓM TẮT VẤN ĐỀ CỐT LÕI & HƯỚNG XỬ LÝ

1. **Trạng thái hiện tại:** Placement đã đạt `125°C` MET (`+0.04 ns`), `-40°C` còn `-0.24 ns` (`380` paths), Congestion `0.08%`, Utilization `37.51%`, DRC nhẹ (`38` nets), `0` lỗi MV, `0` lỗi legality moveable.
2. **Nút thắt duy nhất:** 100% Top path vi phạm ở `-40°C` đều xuất phát từ 1 flip-flop `oeb_reg` (`SDFFASX1_LVT`, đầu vào `oeb_reg/D` nối từ port `cmd[7]` không bị ràng buộc timing) đi qua 16 SRAM tới `bslice_pre/s1_op1_reg` / `s1_op2_reg`, và toàn bộ 37 tầng trên critical path đã là `100% LVT`.
3. **Các hướng đã cân nhắc** (kết quả: chọn CCD ở bước 05, xóa hết 380 vi phạm từ `oeb_reg`; xem `project_notes_vi.md` mục 10):
   * Chốt Placement chuyển thẳng sang CTS (`05_cts_design.tcl`) và bật Useful Skew (`clock_opt.flow.enable_ccd true`) để kéo clock đến `oeb_reg` sớm hơn `~0.25–0.30 ns` hay có giải pháp nào tốt hơn (ví dụ: clone `oeb_reg` cho các cụm SRAM, xử lý 2 net fanout 132 `sram_out_net_216`/`472`, hoặc xử lý cảnh báo `OPT-007` trên `HFSNET_619` và `16` floating macros trên `VDD_LOW_SW` ở bước PG/CTS/Route).