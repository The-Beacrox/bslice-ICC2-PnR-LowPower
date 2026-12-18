### diag_timing.tcl - TIM NGUYEN NHAN TIMING / TRANSITION XAU SAU 04 (CHI DOC, khong luu gi)
### chay: icc2_shell -f scripts/diag_timing.tcl | tee diag_timing.log
### ket qua chi tiet: thu muc diag_t/   ; tom tat: cac dong "DT ..." trong log
open_lib nlib/bslice_placement.nlib
open_block -read bslice
link_block
sh mkdir -p diag_t

proc dt_rep {file cmd} {
    if {[catch {redirect -file diag_t/$file $cmd} e]} {puts "DT $file: LOI LENH ($e)"} else {puts "DT $file: xong"}
}

### 1. Tong quan va clock
dt_rep qor.rpt      {report_qor -summary}
dt_rep clocks.rpt   {report_clocks}

### 2. Duong xau nhat: transition, tai, fanout, vi tri tung chang
catch {current_scenario ss_Cmax_m40c_func}
dt_rep worst_path.rpt {report_timing -max_paths 1 -transition_time -nets -input_pins -capacitance}
dt_rep worst_path_phys.rpt {report_timing -max_paths 1 -physical}
dt_rep worst10.rpt {report_timing -max_paths 10 -nworst 1 -path_type summary}

### 3. Gioi han va vi pham transition / capacitance
dt_rep trans_viol.rpt {report_constraints -all_violators -max_transition}
dt_rep cap_viol.rpt   {report_constraints -all_violators -max_capacitance}
dt_rep constraints.rpt {report_constraints}
catch {puts "DT max_transition (design): [get_attribute [current_design] max_transition]"}
catch {puts "DT max_fanout (design): [get_attribute [current_design] max_fanout]"}

### 4. Fanout lon, net / cell bi khoa (tool khong duoc sua)
dt_rep fanout.rpt {report_net_fanout -high_fanout}
catch {puts "DT net dont_touch : [sizeof_collection [get_nets -quiet -hier -filter "dont_touch==true"]]"}
catch {puts "DT cell dont_touch: [sizeof_collection [get_cells -quiet -hier -filter "dont_touch==true"]]"}
catch {puts "DT net ideal      : [sizeof_collection [get_nets -quiet -hier -filter "ideal_net==true"]]"}
dt_rep ideal.rpt {report_ideal_network}

### 5. Chan ra SRAM tren duong xau nhat (sram[4] O[21])
dt_rep sram_out.rpt {report_timing -through [get_pins {bslice_sram/sram[4]_ram/O[21]}] -transition_time -nets -capacitance -input_pins}
catch {
    set n [get_nets -of_objects [get_pins {bslice_sram/sram[4]_ram/O[21]}]]
    puts "DT SRAM O[21] net=[get_object_name $n] so_tai=[sizeof_collection [get_pins -quiet -of_objects $n -filter "direction==in"]]"
}

### 6. Vi tri: SRAM va diem cuoi duong xau nhat (xem day dai bao nhieu)
catch {puts "DT VI_TRI sram[4]: [get_attribute [get_cells {bslice_sram/sram[4]_ram}] bbox]"}
catch {puts "DT VI_TRI s1_op2_reg[1][62]: [get_attribute [get_cells {bslice_pre/s1_op2_reg[1][62]}] bbox]"}

close_lib -all
exit
