### diag_place.tcl - KIEM TRA SAU 04 (CHI DOC, open_block -read, khong luu gi)
### chay: icc2_shell -f scripts/diag_place.tcl | tee diag_place.log
open_lib nlib/bslice_placement.nlib
open_block -read bslice
link_block

### 1. trang thai dat cell (placed / unplaced / fixed ...)
array set st {}
foreach_in_collection c [get_cells -quiet -physical_context] {
    set s "?"; catch {set s [get_attribute $c physical_status]}
    if {[info exists st($s)]} {incr st($s)} else {set st($s) 1}
}
foreach s [lsort [array names st]] {puts "TRANGTHAI $s = $st($s)"}

### 2. cell nam trong dai khong co rail (rail da bi XOA_HO xoa o buoc 03)
###    dai trai x 2.0-6.516 va 3 khe giua cot macro
set dai {{2.0 6.516} {74.127 83.127} {150.738 159.738} {227.349 236.349}}
foreach d $dai {
    lassign $d xa xb
    set box [list [list $xa 2.0] [list $xb 626.764]]
    set cs [get_cells -quiet -within $box -filter "is_hard_macro==false"]
    append_to_collection -unique cs [get_cells -quiet -intersect $box -filter "is_hard_macro==false"]
    puts "TRONG_DAI x=$xa-$xb: [sizeof_collection $cs] cell"
    set k 0
    foreach_in_collection c $cs {
        incr k; if {$k > 5} break
        puts "  DAI_CELL [get_object_name $c] [get_attribute $c ref_name] [get_attribute $c bbox]"
    }
}

### 3. ket noi nguon sau khi dat cell (floating std cells theo tung net)
foreach net {VDD_LOW VDD_LOW_SW VSS} {
    redirect -variable r {check_pg_connectivity -nets $net}
    foreach l [split $r "\n"] {
        if {[regexp {floating (wires|std cells|hard macros)} $l]} {puts "PGCONN $net:[string trim $l]"}
    }
}

### 4. hop le vi tri (chong lan, lech hang)
catch {redirect -file diag_legality.rpt {check_legality -verbose}}
### 5. utilization, qor, congestion, multi-voltage
catch {redirect -file diag_util.rpt {report_utilization}}
catch {redirect -file diag_qor.rpt {report_qor -summary}}
catch {redirect -file diag_cong.rpt {report_congestion}}
catch {redirect -file diag_mv.rpt {check_mv_design}}
### 6. TIE cell co bi dont_use khong (script cu dung set_attribute dont_use false, script hien tai dung set_dont_touch)
foreach_in_collection l [get_lib_cells -quiet */TIE*] {
    set du "?"; catch {set du [get_attribute $l dont_use]}
    puts "TIE [get_object_name $l] dont_use=$du"
}
puts "TIE_DA_CHEN: [sizeof_collection [get_cells -quiet -physical_context -filter "ref_name=~TIE*"]]"
### 7. lop route dang bi gioi han
catch {puts "IGNORED_LAYERS: [get_ignored_layers -max_routing_layer] / [get_ignored_layers -min_routing_layer]"}
close_lib -all
exit
