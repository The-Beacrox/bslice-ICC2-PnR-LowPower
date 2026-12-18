### inspect_pg.tcl - CHI XEM, khong sua gi (open_block -read)
### chay: icc2_shell -f scripts/inspect_pg.tcl | tee inspect_pg.log
open_lib nlib/bslice_powerplan.nlib
open_block -read bslice

# in moi shape va via cat qua 1 vung
proc show_box {title box} {
    puts "---- $title   vung $box"
    foreach_in_collection s [get_shapes -quiet -intersect $box] {
        puts [format "  S %-4s %-22s %-11s %s" [get_attribute $s layer_name] [get_attribute $s shape_use] [get_object_name [get_nets -quiet -of_objects $s]] [get_attribute $s bbox]]
    }
    foreach_in_collection v [get_vias -quiet -intersect $box] {
        set vd "?"
        catch {set vd [get_attribute $v via_def]}
        puts [format "  V %-14s %-12s %-11s %s" [get_object_name $v] $vd [get_object_name [get_nets -quiet -of_objects $v]] [get_attribute $v bbox]]
    }
}

puts "==== 1. VI TRI 16 MACRO"
foreach_in_collection m [sort_collection [get_flat_cells -filter "is_hard_macro==true"] full_name] {
    puts "  [get_object_name $m] [get_attribute $m orientation] [get_attribute $m bbox]"
}

puts "==== 2. LOI DRC VA DAY XUNG QUANH"
check_pg_drc
catch {open_drc_error_data DRC_report_by_check_pg_drc}
foreach_in_collection e [get_drc_errors -error_data DRC_report_by_check_pg_drc] {
    set b [get_attribute $e bbox]
    set r [list [list [expr {[lindex $b 0 0]-0.5}] [expr {[lindex $b 0 1]-0.5}]] [list [expr {[lindex $b 1 0]+0.5}] [expr {[lindex $b 1 1]+0.5}]]]
    show_box "DRC [get_attribute $e type_name] loi tai $b" $r
}

puts "==== 3. CHAN VDD SRAM (3 hong + 2 tot de so sanh)"
show_box "sram13 VDD HONG pin 71.586-71.886 / 153.736-154.036" {{71.086 153.236} {72.386 158.036}}
show_box "sram2  VDD HONG pin 71.586-71.886 / 459.818-460.118" {{71.086 459.318} {72.386 464.118}}
show_box "sram11 VDD HONG pin 71.586-71.886 / 612.859-613.159" {{71.086 612.359} {72.386 617.159}}
show_box "sram2  VDD_1 TOT pin 70.686-70.986 / 459.818-460.118" {{70.186 459.318} {71.486 464.118}}
show_box "sram12 VDD TOT pin 148.197-148.497 / 459.818-460.118" {{147.697 459.318} {148.997 464.118}}

puts "==== 4. PORT VA TERMINAL"
foreach p {VSS VDD_LOW} {
    puts "  $p: [sizeof_collection [get_terminals -quiet -of_objects [get_ports $p]]] terminal"
}
array set n {trai 0 phai 0 tren 0 duoi 0 trong 0 chua_dat 0}
foreach_in_collection p [get_ports *] {
    if {[lsearch {VDD_LOW VSS} [get_object_name $p]] >= 0} continue
    set t [get_terminals -quiet -of_objects $p]
    if {[sizeof_collection $t] == 0} {incr n(chua_dat); continue}
    set b [get_attribute [index_collection $t 0] bbox]
    set x [expr {([lindex $b 0 0]+[lindex $b 1 0])/2.0}]
    set y [expr {([lindex $b 0 1]+[lindex $b 1 1])/2.0}]
    if {$x < 5} {incr n(trai)} elseif {$x > 1739} {incr n(phai)} elseif {$y < 5} {incr n(duoi)} elseif {$y > 623} {incr n(tren)} else {incr n(trong)}
}
puts "  port tin hieu: trai=$n(trai) phai=$n(phai) tren=$n(tren) duoi=$n(duoi) trong=$n(trong) chua_dat=$n(chua_dat)"

puts "==== 5. TUY CHON CUA check_pg_missing_vias"
help -verbose check_pg_missing_vias

close_lib -all
exit
