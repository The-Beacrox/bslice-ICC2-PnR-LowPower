################################################################################
# 01_eco_vt_swap_10cell.tcl -- ECO doi Vt cung footprint (RVT -> LVT) cho 10 cell, SAU buoc 08
#
# Ket qua da kiem chung: setup -0.03/-0.11/10 -> -0.03/-0.08/5, hold khong doi.
# KHONG chay route_eco: doi Vt cung footprint khong lam ho net (open = 0).
#   (Ban cu co route_eco mac dinh -> sua DRC toan design -> timing xau thanh -0.05/-1.25/56.)
# Chay trong icc2_shell, sau khi mo block ket qua cua 08:
#   open_lib nlib/bslice_routeOpt.nlib
#   open_block routeOpt_before_cap_eco.design
################################################################################

echo "==== QoR TRUOC ECO (phai la -0.03 / -0.11 / 10) ===="
report_qor -summary

set eco_cells {bslice_post/s2_op2_reg[0][55] bslice_post/s2_op2_reg[0][53] bslice_post/s2_op1_reg[2][57] bslice_post/ctmi_119081 bslice_post/ctmi_119080 bslice_post/ctmi_116560 bslice_post/ctmi_116559 bslice_post/ctmi_104656 bslice_pre/popt_d_inst_8543 bslice_pre/popt_d_inst_8417}

foreach c $eco_cells {
  set cell [get_cells $c]
  set ref  [get_attribute $cell ref_name]
  if {[regsub {_RVT$} $ref {_LVT} new]} {
    echo "ECO $c : $ref -> $new"
    size_cell $cell [get_lib_cells */$new]
  } else {
    echo "SKIP $c : $ref"
  }
}
connect_pg_net -automatic

echo "==== QoR SAU ECO (ky vong -0.03 / -0.08 / 5) ===="
report_qor -summary
report_constraints -all_violators -nosplit -max_transition -max_capacitance
report_timing -max_paths 15 -nosplit -significant_digits 3 > eco_vt_setup.rpt
report_timing -delay_type min -max_paths 5 -nosplit -significant_digits 3 > eco_vt_hold.rpt

# Dat thi luu sang ten moi (khong ghi de block goc):
# save_block -as new_ver_5pathvio
