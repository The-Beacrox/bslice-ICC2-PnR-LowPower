### test_sw2.tcl - THU dat 1197 power switch + cat rail VDD_LOW_SW tai switch, tren BAN COPY
### Lam lai toan bo PG tu floorplan (giong 03) nhung tren nlib/bslice_swtest.nlib
### chay: icc2_shell -f scripts/test_sw2.tcl | tee test_sw2.log
sh rm -rf nlib/bslice_swtest.nlib
sh cp -r nlib/bslice_floorplan.nlib nlib/bslice_swtest.nlib
open_lib nlib/bslice_swtest.nlib
open_block bslice
link_block
remove_pg_strategies -all
remove_pg_patterns -all
remove_pg_regions -all
remove_pg_via_master_rules -all
remove_pg_strategy_via_rules -all
remove_routes -net_types {power ground} -ring -stripe -macro_pin_connect -lib_cell_pin_connect

echo "=== 1. DAT 1197 SWITCH (luoi 53 cot x 23 hang, ben phai vung macro)"
set sw_x {329.712 356.768 383.216 409.056 437.632 463.472 490.224 516.976 543.424 569.264 597.84 623.984 650.432 677.488 703.632 732.208 758.048 784.496 811.552 838.0 863.84 892.416 918.256 945.008 971.76 998.208 1024.048 1052.624 1078.768 1105.216 1132.272 1158.416 1186.992 1212.832 1239.28 1266.336 1292.784 1318.624 1347.2 1373.04 1399.792 1426.544 1452.992 1478.832 1507.408 1533.552 1560.0 1587.056 1613.2 1641.776 1667.616 1694.064 1721.12}
set sw_y {7.016 33.768 60.52 87.272 117.368 140.776 167.528 194.28 221.032 251.128 274.536 301.288 328.04 354.792 384.888 408.296 438.392 461.8 488.552 515.304 542.056 572.152 595.56}
set sw_cells [sort_collection [get_flat_cells -filter "ref_name==HEAD2X16_HVT"] full_name]
set n_sw [sizeof_collection $sw_cells]
set i 0
foreach y $sw_y {
    foreach x $sw_x {
        if {$i >= $n_sw} break
        set c [index_collection $sw_cells $i]
        set_attribute $c orientation R0
        set_attribute $c origin [list $x $y]
        incr i
    }
}
set_fixed_objects $sw_cells
echo "SW_PLACED $i / $n_sw"

echo "=== 2. VUNG CAM RAIL: 16 macro (moi net) + moi switch (chi VDD_LOW_SW, duong giua switch)"
set ::pgs_rail_blockage {}
foreach_in_collection m [get_flat_cells -filter "is_hard_macro==true"] {
    set b [get_attribute $m bbox]
    set x1 [expr {[lindex $b 0 0]-0.5}]; set y1 [expr {[lindex $b 0 1]-0.5}]
    set x2 [expr {[lindex $b 1 0]+0.5}]; set y2 [expr {[lindex $b 1 1]+0.5}]
    lappend ::pgs_rail_blockage [list {layers: M1} [list polygon: [list [list $x1 $y1] [list $x2 $y1] [list $x2 $y2] [list $x1 $y2]]]]
}
foreach_in_collection c $sw_cells {
    set o [get_attribute $c origin]
    set x1 [expr {[lindex $o 0] - 0.2}]
    set x2 [expr {[lindex $o 0] + 4.56 + 0.2}]
    set y1 [expr {[lindex $o 1] + 1.672 - 0.5}]
    set y2 [expr {[lindex $o 1] + 1.672 + 0.5}]
    lappend ::pgs_rail_blockage [list {nets: VDD_LOW_SW} {layers: M1} [list polygon: [list [list $x1 $y1] [list $x2 $y1] [list $x2 $y2] [list $x1 $y2]]]]
}
echo "SO VUNG CAM RAIL: [llength $::pgs_rail_blockage]"

echo "=== 3. LUOI NGUON (giong 03)"
source scripts/power_plan/generate_pg_script.tcl
generate_pg_script -input scripts/power_plan/bslice_mesh_config2.txt -output pg_sw.tcl
source -echo pg_sw.tcl
create_pg_macro_conn_pattern P_SRAM_PG -pin_conn_type scattered_pin -nets {VDD_LOW_SW} -layers {M5 M6}
set_pg_strategy S_SRAM_PG -macros [get_flat_cells -filter "is_hard_macro==true"] -pattern {{name: P_SRAM_PG} {nets: {VDD_LOW_SW}}}
compile_pg -strategies {S_SRAM_PG}

echo "=== 4. STRAP M4 VDD_LOW THANG HANG CHAN VDD CUA SWITCH"
create_pg_special_pattern P_SW_ALIGN -insert_power_switch_alignment_straps {{lib_cells: HEAD2X16_HVT} {layer: M4} {direction: vertical} {width: 0.3}}
set_pg_strategy S_SW_ALIGN -core -pattern {{name: P_SW_ALIGN} {nets: {VDD_LOW}}}
compile_pg -strategies {S_SW_ALIGN}

echo "=== 5. O SWITCH DAU TIEN (329.712, 7.016): rail VDD_LOW_SW phai bi cat, co via VDD_LOW"
foreach_in_collection s [get_shapes -intersect {{329.7 7.0} {334.3 10.4}} -filter "layer_name==M1"] {puts "S [get_attribute $s shape_use] [get_object_name [get_nets -of_objects $s]] [get_attribute $s bbox]"}
foreach_in_collection v [get_vias -intersect {{329.7 7.0} {334.3 10.4}}] {puts "V [get_object_name $v] [get_object_name [get_nets -of_objects $v]] [get_attribute $v bbox]"}

echo "=== 6. KIEM TRA"
check_pg_connectivity
check_pg_connectivity -check_std_cell_pins none -check_macro_pins all
check_pg_missing_vias -ignore_small_intersections
check_pg_drc

save_block
close_lib -all
exit
