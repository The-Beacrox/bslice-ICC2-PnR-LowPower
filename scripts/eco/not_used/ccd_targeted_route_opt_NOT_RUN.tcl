################################################################################
# ccd_targeted_route_opt_NOT_RUN.tcl -- route_opt voi targeted CCD cho 5 endpoint "buc tuong"
#
# TRANG THAI: DE XUAT, CHUA CO KET QUA. Chay tren block da luu (new_ver_5pathvio),
# dat thi save_block -as ten moi; xau hon thi KHONG luu.
# Co so so lieu:
#   - 5 endpoint s2_op1_reg[1][11/49/25/18/31]: path can bang, toan LVT -> doi Vt / upsize het tac dung.
#   - Setup nho nhat vao moi s1_op*_reg = +0.159 ; hold nho nhat ra tu s1 = +0.550
#       -> keo clock s1 som <= 0.05 ns an toan.
#   - Path ra tu s2: [1][25] = +0.041, [1][31] = +0.021 -> han che day clock s2 tre (postpone 0.01).
# Option da xac nhan co tren O-2018.06-SP1 (report_app_options / man):
#   ccd.max_prepone, ccd.max_postpone (don vi thiet ke, ns), ccd.hold_control_effort,
#   ccd.targeted_ccd_end_points_file, route_opt.flow.enable_targeted_ccd_wns_optimization.
################################################################################

# --- cai dat route giong buoc 08 (phai chay lai trong phien moi) ---
source rm_setup/saed32nm_ant_1p9m.tcl
set_app_options -list {route.common.post_detail_route_redundant_via_insertion medium route.common.threshold_noise_ratio 0.25}
source ./rm_setup/redundant_via_rules.tcl
set_app_options -list {route.global.timing_driven true route.global.crosstalk_driven false route.track.timing_driven true route.track.crosstalk_driven true route.detail.timing_driven true route.detail.force_max_number_iterations false}
set_app_options -list {time.si_enable_analysis true}
set_app_options -name opt.timing.effort -value high
set_scenario_status -active true -setup true -hold true [get_scenarios *]

# --- 5 endpoint can sua ---
set wall {bslice_post/s2_op1_reg[1][11]/D bslice_post/s2_op1_reg[1][49]/D bslice_post/s2_op1_reg[1][25]/D bslice_post/s2_op1_reg[1][18]/D bslice_post/s2_op1_reg[1][31]/D}
proc m {tag} { global wall; echo "===== $tag"; foreach p $wall { echo "  $p  [get_attribute [get_timing_paths -to [get_pins $p]] slack]" }; report_qor -summary }
set fp [open s2_wall_eps.txt w]; foreach p $wall { puts $fp $p }; close $fp
m TRUOC_CCD

# --- mo khoa clock tree (chi -dont_touch, giu -fix_sinks) + gioi han CCD ---
mark_clock_trees -clear -dont_touch
set_app_options -name ccd.max_prepone -value 0.05
set_app_options -name ccd.max_postpone -value 0.01
set_app_options -name ccd.hold_control_effort -value high
set_app_options -name ccd.targeted_ccd_end_points_file -value s2_wall_eps.txt
set_app_options -name route_opt.flow.enable_targeted_ccd_wns_optimization -value true

route_opt
connect_pg_net -automatic

m SAU_CCD
report_timing -delay_type min -max_paths 3 -nosplit -significant_digits 3
report_constraints -all_violators -nosplit -max_transition -max_capacitance
# Dat (setup NVE=0, hold>=0, tran=0, cap khong tang): save_block -as routeOpt_ccd
