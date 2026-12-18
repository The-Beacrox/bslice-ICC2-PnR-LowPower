################################################################################
# 02_useful_skew_capture_buf.tcl -- Useful skew phia CAPTURE bang doi Vt leaf clock buffer
#   NBUFFX32_LVT -> NBUFFX32_RVT (cung width 6.384 um: khong dich cell, khong route_eco)
#
# Tai tao tu ho so tong hop (muc 17). Thu tu da lam thuc te:
#   buffer 1 -> chay 03_vt_swap_width_lock_loop.tcl (sua path s2 -> s3 bi lo) -> buffer 2 -> buffer 3
#   Buffer 1: bslice_post/buf_drc_cln22808   (endpoint [1][11])
#   Buffer 2: bslice_post/cts_buf_270322650  ([1][49] [1][25] [1][31])
#   Buffer 3: bslice_post/cts_buf_270222649  ([1][18])
# Truoc khi doi: chay diag/capture_buf_margin.tcl, xem min_out_setup (path s2 -> s3) va min_in_hold.
# Ket qua da ghi nhan: sau 3 buffer, setup 0.00/0.00/0 tren ca 3 scenario, hold +0.01.
################################################################################

set drv bslice_post/buf_drc_cln22808   ;# doi thanh buffer 2, buffer 3 o cac lan sau

echo "==== TRUOC: $drv ([get_attribute [get_cells $drv] ref_name])"
report_qor -summary

set_dont_touch [get_cells $drv] false
size_cell [get_cells $drv] [get_lib_cells */NBUFFX32_RVT]
set_dont_touch [get_cells $drv] true

echo "==== SAU: $drv ([get_attribute [get_cells $drv] ref_name])"
report_qor -summary
report_timing -scenarios [all_scenarios] -max_paths 10 -nosplit -significant_digits 3
report_timing -scenarios [all_scenarios] -delay_type min -max_paths 3 -nosplit -significant_digits 3
report_constraints -scenarios [all_scenarios] -all_violators -nosplit -max_transition
# Neu lo path s2 -> s3 am: chay 03_vt_swap_width_lock_loop.tcl voi slk_th 0.0
