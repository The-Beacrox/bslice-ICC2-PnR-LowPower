### diag_final.tcl - CHAN DOAN cuoi (tren BAN COPY cua block test_sw3)
###  1) liet ke day ho VSS / VDD_LOW_SW
###  2) ep noi chan VDD hong cua sram[13] (bo qua DRC) roi xem DRC bao gi o vung do
### chay: icc2_shell -f scripts/diag_final.tcl | tee diag_final.log
sh rm -rf nlib/bslice_diag.nlib
sh cp -r nlib/bslice_swtest.nlib nlib/bslice_diag.nlib
open_lib nlib/bslice_diag.nlib
open_block bslice
link_block

echo "=== 1. DAY HO"
foreach net {VSS VDD_LOW_SW} {
    array unset cnt
    foreach_in_collection s [check_pg_connectivity -nets $net] {
        set l "?"; catch {set l [get_attribute $s layer_name]}
        if {[info exists cnt($l)]} {incr cnt($l)} else {set cnt($l) 1}
        puts "HO $net $l [get_attribute $s bbox]"
    }
    foreach l [lsort [array names cnt]] {puts "TONG_HO $net $l = $cnt($l)"}
}

echo "=== 2. CHAN DOAN SRAM[13] (vung x 60-85, y 140-180)"
create_pg_macro_conn_pattern P_SRAM_FIX -pin_conn_type scattered_pin -nets {VDD_LOW_SW} -layers {M5 M6}
set_pg_strategy S_SRAM_FIX -macros [get_cells -physical_context {bslice_sram/sram[13]_ram}] -pattern {{name: P_SRAM_FIX} {nets: {VDD_LOW_SW}}}
compile_pg -strategies {S_SRAM_FIX} -ignore_drc
check_pg_drc
catch {open_drc_error_data DRC_report_by_check_pg_drc}
foreach_in_collection e [get_drc_errors -quiet -error_data DRC_report_by_check_pg_drc] {
    set b [get_attribute $e bbox]
    set x [lindex $b 0 0]; set y [lindex $b 0 1]
    if {$x > 60 && $x < 85 && $y > 140 && $y < 180} {
        set ob ""; catch {foreach_in_collection o [get_attribute $e objects] {append ob " [get_object_name $o]"}}
        echo "SRAMLOI [get_attribute $e type_name] $b :$ob"
    }
}
foreach_in_collection s [get_shapes -quiet -intersect {{70 150} {73 180}} -filter "shape_use==macro_pin_connect"] {
    echo "SRAMDAY [get_attribute $s layer_name] [get_object_name [get_nets -of_objects $s]] [get_attribute $s bbox]"
}
foreach_in_collection v [get_vias -quiet -intersect {{70 150} {73 180}}] {
    if {[get_attribute $v shape_use] eq "macro_pin_connect"} {
        echo "SRAMVIA [get_attribute $v cut_layer_names] [get_object_name [get_nets -of_objects $v]] [get_attribute $v bbox]"
    }
}

save_block
close_lib -all
exit
