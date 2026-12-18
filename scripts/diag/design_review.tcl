### design_review.tcl - TONG QUAN DESIGN (CHI DOC, open_block -read, khong luu gi)
### chay: icc2_shell -f scripts/design_review.tcl | tee design_review.log
### ket qua chi tiet nam trong thu muc review/, tom tat nam trong log (cac dong "DR ...")
set blk "nlib/bslice_placement.nlib"
if {[info exists ::env(DR_NLIB)]} {set blk $::env(DR_NLIB)}
open_lib $blk
open_block -read bslice
link_block
sh mkdir -p review

proc dr_rep {file cmd} {
    if {[catch {redirect -file review/$file $cmd} e]} {puts "DR $file: LOI LENH ($e)"} else {puts "DR $file: xong"}
}

### 1. KICH THUOC: so cell, macro, flop, cell vat ly, port, net
set all [get_cells -quiet -hier -filter "is_hierarchical==false"]
puts "DR CELL tong (leaf)          : [sizeof_collection $all]"
puts "DR CELL hard macro           : [sizeof_collection [get_cells -quiet -hier -filter "is_hard_macro==true"]]"
catch {puts "DR CELL flip-flop/latch      : [sizeof_collection [all_registers]]"}
catch {puts "DR CELL clock gating (ICG)   : [sizeof_collection [get_cells -quiet -hier -filter "is_integrated_clock_gating_cell==true"]]"}
puts "DR CELL power switch         : [sizeof_collection [get_cells -quiet -hier -filter "ref_name=~HEAD*"]]"
puts "DR CELL isolation (*_UPF_ISO): [sizeof_collection [get_cells -quiet -hier *_UPF_ISO]]"
puts "DR CELL always-on (AOBUF*)   : [sizeof_collection [get_cells -quiet -hier -filter "ref_name=~AOBUF*"]]"
puts "DR CELL tie (TIE*)           : [sizeof_collection [get_cells -quiet -hier -filter "ref_name=~TIE*"]]"
puts "DR CELL physical-only        : [sizeof_collection [get_cells -quiet -physical_context -filter "is_physical_only==true"]]"
puts "DR PORT tong                 : [sizeof_collection [get_ports -quiet *]]"
puts "DR NET tong                  : [sizeof_collection [get_nets -quiet -hier *]]"

### 2. SO CELL THEO LOAI THU VIEN (VT) va 15 loai cell nhieu nhat
array set nref {}
foreach_in_collection c $all {
    set r [get_attribute $c ref_name]
    if {[info exists nref($r)]} {incr nref($r)} else {set nref($r) 1}
}
set lst {}
foreach r [array names nref] {lappend lst [list $r $nref($r)]}
set k 0
foreach p [lsort -integer -decreasing -index 1 $lst] {incr k; if {$k > 15} break; puts "DR TOP_CELL [lindex $p 0] = [lindex $p 1]"}
dr_rep vth.rpt {report_threshold_voltage_groups}

### 3. CLOCK
dr_rep clocks.rpt {report_clocks}
catch {puts "DR CLOCK so clock (scenario hien tai): [sizeof_collection [all_clocks]]"}
foreach_in_collection ck [all_clocks] {
    set src ""; catch {set src [get_object_name [get_attribute $ck sources]]}
    set per "?"; catch {set per [get_attribute $ck period]}
    puts "DR CLOCK [get_object_name $ck] period=$per src=$src"
}

### 4. MCMM
dr_rep scenarios.rpt {report_scenarios}
dr_rep modes.rpt {report_modes}
dr_rep corners.rpt {report_corners}

### 5. DA NGUON (UPF)
dr_rep power_domains.rpt {report_power_domains}
dr_rep voltage_areas.rpt {report_voltage_areas}
dr_rep supply_nets.rpt {report_supply_nets}
dr_rep mv.rpt {check_mv_design}

### 6. VAT LY: dien tich, mat do, chat luong
dr_rep utilization.rpt {report_utilization}
dr_rep qor.rpt {report_qor -summary}
dr_rep legality.rpt {check_legality}
dr_rep pg_conn.rpt {check_pg_connectivity}

close_lib -all
exit
