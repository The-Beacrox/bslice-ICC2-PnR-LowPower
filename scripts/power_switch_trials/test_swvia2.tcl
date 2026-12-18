### test_swvia2.tcl - THU noi switch lan 2, tren BAN COPY (lay tu bslice_swtest.nlib)
###  a) xoa manh M1 + VIA1 VDD_LOW_SW nam tren thanh VDD cua switch (gay chap VDD_LOW_SW - VDD_LOW)
###  b) bac thang VDD_LOW: M4 -> VIA3 -> M3 -> VIA2 -> M2 -> VIA1 -> thanh VDD (+ manh M1 1 um chong min area)
###  c) noi VDDG: strap M2 VDD_LOW_SW -> VIA1 -> thanh tren cua VDDG (+ manh M1 1 um)
### chay: icc2_shell -f scripts/test_swvia2.tcl | tee test_swvia2.log
sh rm -rf nlib/bslice_swfix.nlib
sh cp -r nlib/bslice_swtest.nlib nlib/bslice_swfix.nlib
open_lib nlib/bslice_swfix.nlib
open_block bslice
link_block

foreach cl {VIA1 VIA2 VIA3} {
    set vv [index_collection [get_vias -quiet -filter "cut_layer_names==$cl"] 0]
    set vd($cl) [get_attribute $vv via_def_name]
    echo "VIADEF $cl = $vd($cl)"
}
set sw_cells [get_flat_cells -filter "ref_name==HEAD2X16_HVT"]

echo "=== 1. XOA M1/VIA1 VDD_LOW_SW TREN THANH VDD CUA SWITCH"
set kshape ""
set kvia ""
foreach_in_collection c $sw_cells {
    set o [get_attribute $c origin]
    set xs [lindex $o 0]; set ys [lindex $o 1]
    set bar [list [list [expr {$xs+0.01}] [expr {$ys+1.650}]] [list [expr {$xs+4.55}] [expr {$ys+1.694}]]]
    foreach_in_collection s [get_shapes -quiet -intersect $bar -filter "layer_name==M1"] {
        if {[get_object_name [get_nets -quiet -of_objects $s]] eq "VDD_LOW_SW"} {append_to_collection kshape $s}
    }
    foreach_in_collection v [get_vias -quiet -intersect $bar -filter "cut_layer_names==VIA1"] {
        if {[get_object_name [get_nets -quiet -of_objects $v]] eq "VDD_LOW_SW"} {append_to_collection kvia $v}
    }
}
echo "TIM THAY: [sizeof_collection $kshape] manh M1 VDD_LOW_SW, [sizeof_collection $kvia] VIA1 VDD_LOW_SW tren thanh VDD"
if {[sizeof_collection $kvia]} {
    if {[catch {remove_vias $kvia} e]} {echo "remove_vias loi: $e -> remove_objects"; catch {remove_objects $kvia} e2; echo "remove_objects: $e2"}
}
if {[sizeof_collection $kshape]} {
    if {[catch {remove_shapes $kshape} e]} {echo "remove_shapes loi: $e -> remove_objects"; catch {remove_objects $kshape} e2; echo "remove_objects: $e2"}
}
echo "=== 1b. KET NOI SAU KHI XOA (chua noi gi them)"
check_pg_connectivity

echo "=== 2. BAC THANG VDD_LOW + NOI VDDG"
set n_ok 0; set n_no4 0; set n_no2 0; set n_nosw 0; set n_err 0; set err1 ""; set k 0
foreach_in_collection c $sw_cells {
    set o [get_attribute $c origin]
    set xs [lindex $o 0]; set ys [lindex $o 1]
    set yb [expr {$ys + 1.672}]
    set y3 [expr {$ys + 2.272}]
    set yg [expr {$ys + 2.518}]
    set box [list [list $xs $ys] [list [expr {$xs+4.56}] [expr {$ys+3.344}]]]
    set x4 ""; set xg ""
    foreach_in_collection s [get_shapes -quiet -intersect $box -filter "layer_name==M4"] {
        if {[get_object_name [get_nets -quiet -of_objects $s]] eq "VDD_LOW"} {
            set b [get_attribute $s bbox]; set x4 [expr {([lindex $b 0 0]+[lindex $b 1 0])/2.0}]
        }
    }
    set m2 {}
    foreach_in_collection s [get_shapes -quiet -intersect [list [list [expr {$xs-0.5}] $ys] [list [expr {$xs+5.06}] [expr {$ys+3.344}]]] -filter "layer_name==M2"] {
        set b [get_attribute $s bbox]
        lappend m2 [list [lindex $b 0 0] [lindex $b 1 0]]
        set cx [expr {([lindex $b 0 0]+[lindex $b 1 0])/2.0}]
        if {[get_object_name [get_nets -quiet -of_objects $s]] eq "VDD_LOW_SW" && $cx > $xs+1.15 && $cx < $xs+3.80} {set xg $cx}
    }
    if {$x4 eq ""} {incr n_no4; continue}
    if {$xg eq ""} {incr n_nosw; continue}
    set best ""; set bdist 1e9
    for {set t 0} {$t <= 396} {incr t} {
        set x2 [expr {$xs + 0.3 + 0.01*$t}]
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
    # manh M1 1 um, gioi han trong be ngang cell / thanh tren VDDG
    set a1 [expr {max($xs+0.05, $x2-0.5)}]; set a2 [expr {min($xs+4.51, $x2+0.5)}]
    set g1 [expr {max($xs+1.088, $xg-0.5)}]; set g2 [expr {min($xs+3.867, $xg+0.5)}]
    if {[catch {
        create_shape -shape_type rect -layer M3 -net VDD_LOW -shape_use stripe -boundary [list [list [expr {min($x2,$x4)-0.06}] [expr {$y3-0.05}]] [list [expr {max($x2,$x4)+0.06}] [expr {$y3+0.05}]]]
        create_shape -shape_type rect -layer M2 -net VDD_LOW -shape_use stripe -boundary [list [list [expr {$x2-0.058}] [expr {$yb-0.04}]] [list [expr {$x2+0.058}] [expr {$y3+0.06}]]]
        create_shape -shape_type rect -layer M1 -net VDD_LOW -shape_use stripe -boundary [list [list $a1 [expr {$ys+1.642}]] [list $a2 [expr {$ys+1.702}]]]
        create_via -via_def $vd(VIA3) -origin [list $x4 $y3] -net VDD_LOW -shape_use stripe
        create_via -via_def $vd(VIA2) -origin [list $x2 $y3] -net VDD_LOW -shape_use stripe
        create_via -via_def $vd(VIA1) -origin [list $x2 $yb] -net VDD_LOW -shape_use stripe
        create_shape -shape_type rect -layer M1 -net VDD_LOW_SW -shape_use stripe -boundary [list [list $g1 [expr {$ys+2.493}]] [list $g2 [expr {$ys+2.543}]]]
        create_via -via_def $vd(VIA1) -origin [list $xg $yg] -net VDD_LOW_SW -shape_use stripe
    } msg]} {
        incr n_err; if {$err1 eq ""} {set err1 "[get_object_name $c]: $msg"}; continue
    }
    incr n_ok
    if {$k < 3} {echo "SW [get_object_name $c] xs=$xs ys=$ys x4=$x4 x2=$x2 xg=$xg"}
    incr k
}
echo "BAC_THANG: noi=$n_ok khong_M4=$n_no4 khong_M2_SW=$n_nosw khong_cho_M2=$n_no2 loi_lenh=$n_err"
if {$err1 ne ""} {echo "LOI DAU TIEN: $err1"}

echo "=== 3. O SWITCH DAU TIEN"
foreach_in_collection s [get_shapes -quiet -within {{329 6} {335 11}}] {puts "S [get_attribute $s layer_name] [get_object_name [get_nets -of_objects $s]] [get_attribute $s bbox]"}
foreach_in_collection v [get_vias -quiet -within {{329 6} {335 11}} -filter "cut_layer_names==VIA1 || cut_layer_names==VIA2 || cut_layer_names==VIA3"] {puts "V [get_attribute $v cut_layer_names] [get_object_name [get_nets -of_objects $v]] [get_attribute $v bbox]"}

echo "=== 4. KIEM TRA CUOI"
check_pg_connectivity
check_pg_drc
catch {open_drc_error_data DRC_report_by_check_pg_drc}
set k 0
foreach_in_collection e [get_drc_errors -quiet -error_data DRC_report_by_check_pg_drc] {incr k; if {$k > 10} break; echo "LOI [get_attribute $e type_name] [get_attribute $e bbox]"}
check_pg_missing_vias -ignore_small_intersections

save_block
close_lib -all
exit
