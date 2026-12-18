### diag_mvia.tcl - CHAN DOAN missing via (CHI DOC, open_block -read, khong luu gi)
### chay: icc2_shell -f scripts/diag_mvia.tcl | tee diag_mvia.log
open_lib nlib/bslice_powerplan.nlib
open_block -read bslice

### 1. doc missing_vias.rpt
set recs {}
set net ""; set lay ""
set f [open missing_vias.rpt r]
while {[gets $f l] >= 0} {
    if {[regexp {net (\S+) on layer (\S+)} $l -> net lay]} continue
    if {[regexp {bbox: \{([-0-9.]+), ([-0-9.]+)\}, \{([-0-9.]+), ([-0-9.]+)\}} $l -> x1 y1 x2 y2]} {
        lappend recs [list $net $lay $x1 $y1 $x2 $y2]
    }
}
close $f
puts "DOC_DUOC [llength $recs] missing via"

### 2. moi missing via: tam co nam TRONG o switch HEAD2X16_HVT khong
array set tot {}; array set insw {}
foreach r $recs {
    lassign $r net lay x1 y1 x2 y2
    set k "$net/$lay"
    if {![info exists tot($k)]} {set tot($k) 0; set insw($k) 0}
    incr tot($k)
    set cx [expr {($x1+$x2)/2.0}]; set cy [expr {($y1+$y2)/2.0}]
    set big [list [list [expr {$cx-6}] [expr {$cy-6}]] [list [expr {$cx+6}] [expr {$cy+6}]]]
    set cs [get_cells -quiet -intersect $big -filter "ref_name==HEAD2X16_HVT"]
    append_to_collection -unique cs [get_cells -quiet -within $big -filter "ref_name==HEAD2X16_HVT"]
    foreach_in_collection c $cs {
        set b [get_attribute $c bbox]
        if {$cx >= [lindex $b 0 0] && $cx <= [lindex $b 1 0] && $cy >= [lindex $b 0 1] && $cy <= [lindex $b 1 1]} {incr insw($k); break}
    }
}
foreach k [lsort [array names tot]] {puts "TRONG_SWITCH $k: $insw($k) / $tot($k)"}

### 3. 2 mau dau tien (x > 300) cho moi loai: liet ke MOI vat the quanh do (+-0.8 um)
array set nmau {}
foreach r $recs {
    lassign $r net lay x1 y1 x2 y2
    set k "$net/$lay"
    if {$x1 < 300} continue
    if {![info exists nmau($k)]} {set nmau($k) 0}
    if {$nmau($k) >= 2} continue
    incr nmau($k)
    puts "=== MAU $k #$nmau($k): {$x1 $y1} {$x2 $y2}"
    set b [list [list [expr {$x1-0.8}] [expr {$y1-0.8}]] [list [expr {$x2+0.8}] [expr {$y2+0.8}]]]
    set ss [get_shapes -quiet -within $b]
    append_to_collection -unique ss [get_shapes -quiet -intersect $b]
    foreach_in_collection s $ss {
        puts "  S [get_attribute $s layer_name] [get_object_name [get_nets -quiet -of_objects $s]] [get_attribute $s shape_use] [get_attribute $s bbox]"
    }
    set vs [get_vias -quiet -within $b]
    append_to_collection -unique vs [get_vias -quiet -intersect $b]
    foreach_in_collection v $vs {
        set vd "?"; catch {set vd [get_attribute $v via_def_name]}
        puts "  V [get_attribute $v cut_layer_names] $vd [get_object_name [get_nets -quiet -of_objects $v]] [get_attribute $v shape_use] [get_attribute $v bbox]"
    }
    set cs [get_cells -quiet -intersect $b]
    append_to_collection -unique cs [get_cells -quiet -within $b]
    foreach_in_collection c $cs {
        puts "  C [get_object_name $c] [get_attribute $c ref_name] [get_attribute $c bbox]"
    }
}

### 4. via def dang dung cho tung lop via (lay 1 via stripe bat ky)
foreach cl {VIA1 VIA3 VIA5 VIA7} {
    set v [index_collection [get_vias -quiet -filter "cut_layer_names==$cl && shape_use==stripe"] 0]
    set vd "?"; catch {set vd [get_attribute $v via_def_name]}
    puts "VIADEF $cl = $vd"
}
close_lib -all
exit
