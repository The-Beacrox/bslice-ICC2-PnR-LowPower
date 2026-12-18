################################################################################
# 03_vt_swap_width_lock_loop.tcl -- Doi Vt RVT/HVT -> LVT tren path co slack < nguong,
#   CHI doi khi width cu = width moi (khoa footprint), bo qua SRAM, macro, cell dont_touch.
#
# Tai tao tu ho so tong hop (muc 17-18, ban 10.2). Dung cho:
#   - sua path s2 -> s3 bi lo sau khi doi buffer capture: slk_th 0.0
#   - day margin setup (luot 2, moi scenario): slk_th 0.020
# Luu y: SDFFX1_HVT (6.840) khac SDFFX1_RVT/LVT (5.168) -> bi khoa width loai, dung y muon.
# Lenh chinh xac cua dot swap 1-2 (muc 17) khong duoc luu; dot 2 dung -nworst 5.
################################################################################

set slk_th  0.020   ;# nguong slack
set nw      3       ;# -nworst
set max_it  15

for {set i 1} {$i <= $max_it} {incr i} {
    set sw 0; array unset done
    foreach_in_collection p [get_timing_paths -scenarios [all_scenarios] -max_paths 300 -nworst $nw -slack_lesser_than $slk_th] {
        foreach_in_collection pt [get_attribute $p points] {
            set c [get_cells -quiet -of_objects [get_attribute $pt object]]
            if {[sizeof_collection $c]==0} continue
            set cn [get_object_name $c]
            if {[info exists done($cn)]} continue; set done($cn) 1
            if {[string match "*bslice_sram*" $cn] || [get_attribute $c is_hard_macro] eq "true" || [get_attribute $c dont_touch] eq "true"} continue
            set r [get_attribute $c ref_name]
            if {[regsub {_(RVT|HVT)$} $r {_LVT} nr]} {
                set olc [get_lib_cells -quiet */$r]; set nlc [get_lib_cells -quiet */$nr]
                if {[sizeof_collection $olc]>0 && [sizeof_collection $nlc]>0} {
                    set ow [get_attribute [index_collection $olc 0] width]
                    set nw_ [get_attribute [index_collection $nlc 0] width]
                    if {abs($ow - $nw_) < 0.001 && ![catch {size_cell $c [index_collection $nlc 0]}]} { incr sw }
                }
            }
        }
    }
    echo "vong $i: doi $sw cell"
    if {$sw == 0} break
}
report_qor -summary
report_timing -scenarios [all_scenarios] -delay_type min -max_paths 3 -nosplit -significant_digits 3
