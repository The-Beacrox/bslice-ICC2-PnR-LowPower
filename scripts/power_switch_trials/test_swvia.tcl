### test_swvia.tcl - THU noi chan VDD (VDD_LOW) cua 1197 switch bang "bac thang":
###   strap M4 VDD_LOW -> VIA3 -> manh M3 ngan -> VIA2 -> manh M2 ngan -> VIA1 -> thanh VDD cua switch
###   3 via dat o 3 vi tri khac nhau (khong chong thang).
### Chay SAU test_sw2.tcl, tren BAN COPY: icc2_shell -f scripts/test_swvia.tcl | tee test_swvia.log
sh rm -rf nlib/bslice_swfix.nlib
sh cp -r nlib/bslice_swtest.nlib nlib/bslice_swfix.nlib
open_lib nlib/bslice_swfix.nlib
open_block bslice
link_block

echo "=== 1. LOAI VIA TOOL DANG DUNG"
foreach cl {VIA1 VIA2 VIA3} {
    set vv [get_vias -quiet -filter "cut_layer_names==$cl"]
    if {[sizeof_collection $vv] == 0} {echo "KHONG TIM THAY VIA LOP $cl"; set vd($cl) ""; continue}
    set vv [index_collection $vv 0]
    set vd($cl) [get_attribute $vv via_def_name]
    echo "VIADEF $cl = $vd($cl)   mau [get_object_name $vv] [get_attribute $vv bbox]"
}

echo "=== 2. VE BAC THANG CHO TUNG SWITCH"
set sw_cells [get_flat_cells -filter "ref_name==HEAD2X16_HVT"]
set n_ok 0; set n_no4 0; set n_no2 0; set n_err 0; set k 0; set err1 ""
foreach_in_collection c $sw_cells {
    set o [get_attribute $c origin]
    set xs [lindex $o 0]; set ys [lindex $o 1]
    set yb [expr {$ys + 1.672}]
    set y3 [expr {$ys + 2.272}]
    set box [list [list $xs $ys] [list [expr {$xs+4.56}] [expr {$ys+3.344}]]]
    # tam strap M4 VDD_LOW di qua switch
    set x4 ""
    foreach_in_collection s [get_shapes -quiet -intersect $box -filter "layer_name==M4"] {
        if {[get_object_name [get_nets -quiet -of_objects $s]] eq "VDD_LOW"} {
            set b [get_attribute $s bbox]
            set x4 [expr {([lindex $b 0 0]+[lindex $b 1 0])/2.0}]
        }
    }
    if {$x4 eq ""} {incr n_no4; continue}
    # cac strap M2 quanh switch
    set m2 {}
    foreach_in_collection s [get_shapes -quiet -intersect [list [list [expr {$xs-0.5}] $ys] [list [expr {$xs+5.06}] [expr {$ys+3.344}]]] -filter "layer_name==M2"] {
        set b [get_attribute $s bbox]
        lappend m2 [list [lindex $b 0 0] [lindex $b 1 0]]
    }
    # chon tam manh M2 (x2): nam tren thanh VDD, cach moi strap M2 >= 0.3, cach x4 >= 0.4, gan x4 nhat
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
    if {[catch {
        create_shape -shape_type rect -layer M3 -net VDD_LOW -shape_use stripe -boundary [list [list [expr {min($x2,$x4)-0.06}] [expr {$y3-0.05}]] [list [expr {max($x2,$x4)+0.06}] [expr {$y3+0.05}]]]
        create_shape -shape_type rect -layer M2 -net VDD_LOW -shape_use stripe -boundary [list [list [expr {$x2-0.058}] [expr {$yb-0.04}]] [list [expr {$x2+0.058}] [expr {$y3+0.06}]]]
        create_via -via_def $vd(VIA3) -origin [list $x4 $y3] -net VDD_LOW -shape_use stripe
        create_via -via_def $vd(VIA2) -origin [list $x2 $y3] -net VDD_LOW -shape_use stripe
        create_via -via_def $vd(VIA1) -origin [list $x2 $yb] -net VDD_LOW -shape_use stripe
    } msg]} {
        incr n_err
        if {$err1 eq ""} {set err1 "[get_object_name $c]: $msg"}
        continue
    }
    incr n_ok
    if {$k < 3} {echo "SW [get_object_name $c] xs=$xs ys=$ys x4=$x4 x2=$x2 y3=$y3 yb=$yb"}
    incr k
}
echo "BAC_THANG: noi=$n_ok  khong_co_strap_M4=$n_no4  khong_cho_dat_M2=$n_no2  loi_lenh=$n_err"
if {$err1 ne ""} {echo "LOI DAU TIEN: $err1"}

echo "=== 3. O SWITCH DAU TIEN SAU KHI VE"
foreach_in_collection s [get_shapes -intersect {{329.7 7.0} {334.3 10.4}}] {puts "S [get_attribute $s layer_name] [get_attribute $s shape_use] [get_object_name [get_nets -of_objects $s]] [get_attribute $s bbox]"}
foreach_in_collection v [get_vias -intersect {{329.7 7.0} {334.3 10.4}}] {puts "V [get_attribute $v cut_layer_names] [get_object_name [get_nets -of_objects $v]] [get_attribute $v bbox]"}

echo "=== 4. KIEM TRA"
check_pg_connectivity
check_pg_drc
check_pg_missing_vias -ignore_small_intersections

save_block
close_lib -all
exit
