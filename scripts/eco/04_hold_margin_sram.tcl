################################################################################
# 04_hold_margin_sram.tcl -- Day bien hold nhanh vao SRAM (125C)
#   NBUFFX2_LVT -> NBUFFX2_HVT, ca 3 Vt cung width 1.216 um.
# Ket qua da ghi nhan: hold xau nhat +0.005 -> +0.011, area khong doi.
# KHONG doi ram_in_op1_r_reg[129] sang HVT: SDFFX1_HVT rong 6.840 khac 5.168.
################################################################################
report_timing -scenarios [all_scenarios] -delay_type min -max_paths 3 -nosplit -significant_digits 3
size_cell [get_cells ropt_mt_inst_25940] [get_lib_cells */NBUFFX2_HVT]
size_cell [get_cells ropt_mt_inst_25938] [get_lib_cells */NBUFFX2_HVT]
report_timing -scenarios [all_scenarios] -delay_type min -max_paths 3 -nosplit -significant_digits 3
report_qor -summary
