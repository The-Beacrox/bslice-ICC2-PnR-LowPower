### test_fix.tcl - THU sua DRC M1 + chan VDD SRAM + xuat missing vias, tren BAN COPY
### chay: icc2_shell -f scripts/test_fix.tcl | tee test_fix.log
sh rm -rf nlib/bslice_pgtest.nlib
sh cp -r nlib/bslice_powerplan.nlib nlib/bslice_pgtest.nlib
open_lib nlib/bslice_pgtest.nlib
open_block bslice
link_block

echo "=== 0. TRUOC KHI SUA"
check_pg_drc

echo "=== 1. SUA DRC M1: ve lai rail, cam M1 cach mep macro 0.5 um"
remove_routes -net_types {power ground} -lib_cell_pin_connect
create_pg_std_cell_conn_pattern P_RAIL_FIX -layers {M1} -rail_width {0.058}
set blk {}
foreach_in_collection m [get_flat_cells -filter "is_hard_macro==true"] {
    set b [get_attribute $m bbox]
    set x1 [expr {[lindex $b 0 0]-0.5}]; set y1 [expr {[lindex $b 0 1]-0.5}]
    set x2 [expr {[lindex $b 1 0]+0.5}]; set y2 [expr {[lindex $b 1 1]+0.5}]
    lappend blk [list {layers: M1} [list polygon: [list [list $x1 $y1] [list $x2 $y1] [list $x2 $y2] [list $x1 $y2]]]]
}
echo "SO VUNG CAM: [llength $blk]"
set_pg_strategy S_RAIL_FIX -core -pattern {{name: P_RAIL_FIX} {nets: {VDD_LOW_SW VSS}}} -blockage $blk
compile_pg -strategies {S_RAIL_FIX}
echo "=== 1b. DRC SAU KHI SUA RAIL"
check_pg_drc

echo "=== 2. SUA CHAN VDD SRAM: xoa 3 mau M2 VSS tren chan, noi lai"
set kill ""
foreach y {154.3 460.4 613.4} {
    set s [get_shapes -quiet -intersect [list [list 71.70 $y] [list 71.84 [expr {$y+0.2}]]] -filter "layer_name==M2 && shape_use==stripe"]
    foreach_in_collection x $s {echo "STUB: [get_object_name [get_nets -of_objects $x]] [get_attribute $x bbox]"}
    append_to_collection -unique kill $s
}
echo "SO STUB: [sizeof_collection $kill]"
if {[sizeof_collection $kill] == 3} {
    if {[catch {remove_shapes $kill} err]} {
        echo "remove_shapes LOI: $err -> thu remove_objects"
        catch {remove_objects $kill} err2
        echo "remove_objects: $err2"
    }
    create_pg_macro_conn_pattern P_SRAM_FIX -pin_conn_type scattered_pin -nets {VDD_LOW_SW} -layers {M5 M6}
    set_pg_strategy S_SRAM_FIX -macros [get_cells -physical_context {bslice_sram/sram[2]_ram bslice_sram/sram[11]_ram bslice_sram/sram[13]_ram}] -pattern {{name: P_SRAM_FIX} {nets: {VDD_LOW_SW}}}
    compile_pg -strategies {S_SRAM_FIX}
} else {
    echo "KHONG DUNG 3 STUB -> BO QUA BUOC 2"
}

echo "=== 3. KIEM TRA CUOI"
check_pg_connectivity
check_pg_connectivity -check_std_cell_pins none -check_macro_pins all
check_pg_missing_vias -output_file missing_vias.rpt
echo "=== 3b. MISSING VIAS BO QUA GIAO DIEM QUA NHO"
check_pg_missing_vias -ignore_small_intersections
check_pg_drc

save_block
close_lib -all
exit
