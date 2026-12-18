### test_sram.tcl - THU DUNG buoc 4 cua 03 tren BAN COPY cua bslice_swtest (khong dung block that)
### Muc dich: xem truoc buoc 4 xoa gi, tao day ho gi, DRC gi, 3 SRAM co noi duoc khong
### chay: icc2_shell -f scripts/test_sram.tcl | tee test_sram.log
sh rm -rf nlib/bslice_sramtest.nlib
sh cp -r nlib/bslice_swtest.nlib nlib/bslice_sramtest.nlib
open_lib nlib/bslice_sramtest.nlib
open_block bslice
link_block

proc ts_float {tag} {
    foreach net {VSS VDD_LOW_SW} {
        set fl [check_pg_connectivity -nets $net]
        set fs $fl
        catch {set fs [filter_collection $fl "object_class==shape"]}
        foreach_in_collection s $fs {
            puts "$tag $net [get_attribute $s layer_name] [get_attribute $s shape_use] [get_attribute $s bbox]"
        }
        puts "${tag}_TONG $net [sizeof_collection $fs]"
    }
}

proc ts_mac {tag} {
    foreach_in_collection m [get_flat_cells -filter "is_hard_macro==true"] {
        set line "$tag [get_object_name $m]"
        foreach_in_collection p [get_pins -of_objects $m] {
            set n [get_object_name [get_nets -quiet -of_objects $p]]
            if {$n ne "VDD_LOW_SW"} continue
            set b [get_attribute $p bbox]
            set nv 0
            foreach mode {-within -intersect} {
                foreach_in_collection v [get_vias -quiet $mode $b] {
                    if {[get_object_name [get_nets -quiet -of_objects $v]] eq $n} {incr nv}
                }
            }
            append line " [get_attribute $p name]=${nv}v"
        }
        puts $line
    }
}

echo "=== A. DAY HO TRUOC KHI XOA"
ts_float TRUOC

echo "=== B. CHON VAT XOA (chep nguyen code buoc 4 cua 03)"
set kill_s ""
set kill_v ""
foreach_in_collection m [get_flat_cells -filter "is_hard_macro==true"] {
    set o [get_attribute $m origin]
    set mx [lindex $o 0]; set my [lindex $o 1]
    set gy1 [expr {$my + 143.041}]
    set gy2 [expr {$gy1 + 12.7}]
    foreach {pa pb} {64.57 64.87 63.67 63.97 58.272 58.572 57.37 57.67} {
        set px1 [expr {$mx + $pa - 0.15}]; set px2 [expr {$mx + $pb + 0.15}]
        foreach_in_collection s [get_shapes -quiet -within [list [list [expr {$px1-0.5}] $gy1] [list [expr {$px2+0.5}] $gy2]] -filter "layer_name==M2 || layer_name==M4"] {
            if {[get_object_name [get_nets -quiet -of_objects $s]] ne "VSS"} continue
            set b [get_attribute $s bbox]
            if {[lindex $b 1 0] > $px1 && [lindex $b 0 0] < $px2} {
                append_to_collection -unique kill_s $s
                puts "XOA_S [get_object_name $m] $pa [get_attribute $s layer_name] [get_attribute $s shape_use] $b"
            }
        }
        foreach mode {-within -intersect} {
            foreach_in_collection v [get_vias -quiet $mode [list [list $px1 $gy1] [list $px2 $gy2]]] {
                if {[get_object_name [get_nets -quiet -of_objects $v]] eq "VSS"} {
                    append_to_collection -unique kill_v $v
                    puts "XOA_V [get_object_name $m] $pa $mode [get_attribute $v cut_layer_names] [get_attribute $v shape_use] [get_attribute $v bbox]"
                }
            }
        }
    }
}
echo "TONG_XOA: [sizeof_collection $kill_s] shape, [sizeof_collection $kill_v] via"
if {[sizeof_collection $kill_v]} {
    if {[catch {remove_vias $kill_v} e]} {echo "remove_vias loi: $e"}
}
if {[sizeof_collection $kill_s]} {
    if {[catch {remove_shapes $kill_s} e]} {echo "remove_shapes loi: $e"}
}

echo "=== C. DAY HO SAU KHI XOA (dong nao khong co o muc A = do buoc 4 tao ra)"
ts_float SAU

echo "=== D. NOI LAI CHAN SRAM (nhu 03: xoa noi chan cu, compile lai cho 16 macro)"
ts_mac TRUOC_NOI
if {[catch {remove_routes -net_types {power} -macro_pin_connect} e]} {echo "remove_routes loi: $e"}
catch {create_pg_macro_conn_pattern P_SRAM_PG -pin_conn_type scattered_pin -nets {VDD_LOW_SW} -layers {M5 M6}} e
echo "pattern: $e"
catch {set_pg_strategy S_SRAM_PG -macros [get_flat_cells -filter "is_hard_macro==true"] -pattern {{name: P_SRAM_PG} {nets: {VDD_LOW_SW}}}} e
echo "strategy: $e"
if {[catch {compile_pg -strategies {S_SRAM_PG}} e]} {echo "compile_pg loi: $e"}
ts_mac SAU_NOI
check_pg_connectivity -check_std_cell_pins none -check_macro_pins all

echo "=== E. DAY HO CUOI (day la nhung gi XOA_HO cua 03 se xoa)"
ts_float CUOI

echo "=== F. DRC (in HET, khong gioi han 10)"
check_pg_drc
catch {open_drc_error_data DRC_report_by_check_pg_drc}
set k 0
foreach_in_collection e [get_drc_errors -quiet -error_data DRC_report_by_check_pg_drc] {
    incr k
    set ob ""; catch {foreach_in_collection o [get_attribute $e objects] {append ob " [get_object_name $o]"}}
    echo "LOI [get_attribute $e type_name] [get_attribute $e bbox] :$ob"
}
echo "TONG_LOI_DRC: $k"

save_block
close_lib -all
exit
