### test_sw3.tcl - THU power switch lan 3 (DUNG CHIEU CHAN), tren BAN COPY tu floorplan
###   UPF: switch VDD  = ngo ra  -> VDD_LOW_SW (thanh giua cell, cham rail -> KHONG cat rail)
###        switch VDDG = ngo vao -> VDD_LOW    (rang luoc ben trong, noi tu tren xuong bang bac thang)
### chay: icc2_shell -f scripts/test_sw3.tcl | tee test_sw3.log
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

echo "=== 1. DAT 1197 SWITCH"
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

echo "=== 2. VUNG CAM RAIL: CHI 16 MACRO (khong cam o switch)"
set ::pgs_rail_blockage {}
foreach_in_collection m [get_flat_cells -filter "is_hard_macro==true"] {
    set b [get_attribute $m bbox]
    set x1 [expr {[lindex $b 0 0]-0.5}]; set y1 [expr {[lindex $b 0 1]-0.5}]
    set x2 [expr {[lindex $b 1 0]+0.5}]; set y2 [expr {[lindex $b 1 1]+0.5}]
    lappend ::pgs_rail_blockage [list {layers: M1} [list polygon: [list [list $x1 $y1] [list $x2 $y1] [list $x2 $y2] [list $x1 $y2]]]]
}
echo "SO VUNG CAM RAIL: [llength $::pgs_rail_blockage]"

echo "=== 3. LUOI NGUON + SRAM + STRAP M4 VDD_LOW CANH VDDG"
source scripts/power_plan/generate_pg_script.tcl
generate_pg_script -input scripts/power_plan/bslice_mesh_config2.txt -output pg_sw.tcl
source -echo pg_sw.tcl
create_pg_macro_conn_pattern P_SRAM_PG -pin_conn_type scattered_pin -nets {VDD_LOW_SW} -layers {M5 M6}
set_pg_strategy S_SRAM_PG -macros [get_flat_cells -filter "is_hard_macro==true"] -pattern {{name: P_SRAM_PG} {nets: {VDD_LOW_SW}}}
compile_pg -strategies {S_SRAM_PG}
create_pg_special_pattern P_SW_ALIGN -insert_power_switch_alignment_straps {{lib_cells: HEAD2X16_HVT} {layer: M4} {direction: vertical} {width: 0.3}}
set_pg_strategy S_SW_ALIGN -core -pattern {{name: P_SW_ALIGN} {nets: {VDD_LOW}}}
compile_pg -strategies {S_SW_ALIGN}
echo "=== 3b. KET NOI TRUOC BAC THANG"
check_pg_connectivity

echo "=== 4. BAC THANG VDD_LOW: M4 -> VIA3 -> M3 -> VIA2 -> M2 -> VIA1 -> thanh tren VDDG"
foreach cl {VIA1 VIA2 VIA3} {
    set vv [index_collection [get_vias -quiet -filter "cut_layer_names==$cl"] 0]
    set vd($cl) [get_attribute $vv via_def_name]
    echo "VIADEF $cl = $vd($cl)"
}
set n_ok 0; set n_no4 0; set n_no2 0; set n_err 0; set err1 ""; set k 0
foreach_in_collection c $sw_cells {
    set o [get_attribute $c origin]
    set xs [lindex $o 0]; set ys [lindex $o 1]
    set y3 [expr {$ys + 2.000}]
    set yg [expr {$ys + 2.518}]
    set box [list [list $xs $ys] [list [expr {$xs+4.56}] [expr {$ys+3.344}]]]
    set x4 ""
    foreach_in_collection s [get_shapes -quiet -intersect $box -filter "layer_name==M4"] {
        if {[get_object_name [get_nets -quiet -of_objects $s]] eq "VDD_LOW"} {
            set b [get_attribute $s bbox]; set x4 [expr {([lindex $b 0 0]+[lindex $b 1 0])/2.0}]
        }
    }
    if {$x4 eq ""} {incr n_no4; continue}
    set m2 {}
    foreach_in_collection s [get_shapes -quiet -intersect [list [list [expr {$xs-0.5}] $ys] [list [expr {$xs+5.06}] [expr {$ys+3.344}]]] -filter "layer_name==M2"] {
        set b [get_attribute $s bbox]
        lappend m2 [list [lindex $b 0 0] [lindex $b 1 0]]
    }
    # x2 nam tren thanh tren VDDG (x tuong doi 1.138 .. 3.817), cach strap M2 >= 0.3, cach x4 >= 0.4, gan x4 nhat
    set best ""; set bdist 1e9
    for {set t 0} {$t <= 267} {incr t} {
        set x2 [expr {$xs + 1.138 + 0.01*$t}]
        if {abs($x2-$x4) < 0.4} continue
        set ok 1
        foreach r $m2 {
            if {$x2+0.058+0.3 > [lindex $r 0] && $x2-0.058-0.3 < [lindex $r 1]} {set ok 0; break}
        }
        if {!$ok} continue
        if {abs($x2-$x4) < $bdist} {set bdist [expr {abs($x2-$x4)}]; set best $x2}
    }
    if {$best eq ""} {incr n_no2; continue}
    set x2 $best
    set g1 [expr {max($xs+1.088, $x2-0.5)}]; set g2 [expr {min($xs+3.867, $x2+0.5)}]
    if {[catch {
        create_shape -shape_type rect -layer M3 -net VDD_LOW -shape_use stripe -boundary [list [list [expr {min($x2,$x4)-0.06}] [expr {$y3-0.05}]] [list [expr {max($x2,$x4)+0.06}] [expr {$y3+0.05}]]]
        create_shape -shape_type rect -layer M2 -net VDD_LOW -shape_use stripe -boundary [list [list [expr {$x2-0.058}] [expr {$y3-0.06}]] [list [expr {$x2+0.058}] [expr {$yg+0.06}]]]
        create_shape -shape_type rect -layer M1 -net VDD_LOW -shape_use stripe -boundary [list [list $g1 [expr {$ys+2.493}]] [list $g2 [expr {$ys+2.543}]]]
        create_via -via_def $vd(VIA3) -origin [list $x4 $y3] -net VDD_LOW -shape_use stripe
        create_via -via_def $vd(VIA2) -origin [list $x2 $y3] -net VDD_LOW -shape_use stripe
        create_via -via_def $vd(VIA1) -origin [list $x2 $yg] -net VDD_LOW -shape_use stripe
    } msg]} {
        incr n_err; if {$err1 eq ""} {set err1 "[get_object_name $c]: $msg"}; continue
    }
    incr n_ok
    if {$k < 3} {echo "SW [get_object_name $c] xs=$xs ys=$ys x4=$x4 x2=$x2"}
    incr k
}
echo "BAC_THANG: noi=$n_ok khong_M4=$n_no4 khong_cho_M2=$n_no2 loi_lenh=$n_err"
if {$err1 ne ""} {echo "LOI DAU TIEN: $err1"}

echo "=== 5. KIEM TRA CUOI"
check_pg_connectivity
check_pg_connectivity -check_std_cell_pins none -check_macro_pins all
check_pg_drc
catch {open_drc_error_data DRC_report_by_check_pg_drc}
set k 0
foreach_in_collection e [get_drc_errors -quiet -error_data DRC_report_by_check_pg_drc] {
    incr k; if {$k > 10} break
    set ob ""; catch {foreach_in_collection o [get_attribute $e objects] {append ob " [get_object_name $o]"}}
    echo "LOI [get_attribute $e type_name] [get_attribute $e bbox] :$ob"
}
check_pg_missing_vias -ignore_small_intersections

save_block
close_lib -all
exit
