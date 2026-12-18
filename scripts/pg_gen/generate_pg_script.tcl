##############################################################################
# generate_pg_script.tcl
# Thay the lenh generate_pg_script cua ICC2 ban moi (ICC2 O-2018.06 chua co).
# Doc file cau hinh dang StrapConfig / ViaConfig va GHI RA mot file Tcl gom
# cac lenh create_pg_mesh_pattern, create_pg_std_cell_conn_pattern,
# set_pg_strategy, compile_pg (va via). Proc khong tu chay gi tren block,
# tru khi dung -run.
#
# Cach dung (giong lenh goc cua khoa hoc):
#   source scripts/power_plan/generate_pg_script.tcl
#   generate_pg_script -input scripts/power_plan/bslice_mesh_config2.txt -output pg_command.tcl
#   source -echo pg_command.tcl
#
# Tuy chon:
#   -input  file   file cau hinh (bat buoc). Viet -config cung duoc.
#   -output file   file Tcl ket qua (bat buoc)
#   -via_mode m    cach dung cac khoi ViaConfig:
#      quiet   (mac dinh) compile_pg dung via rule mac dinh cua tool, sau do
#              moi ViaRule chay 1 lan create_pg_vias de va via con thieu.
#              Ket qua via GIONG ban cu, nhung log khong con 8 dong
#              Error PGR-050/051: moi lenh in 1 dong PGVIA tom tat.
#      default chi compile_pg voi via rule mac dinh, khong create_pg_vias.
#      rule    THU NGHIEM: doi ViaConfig thanh set_pg_strategy_via_rule va
#              compile_pg -via_rule. Phai doi chieu help -verbose truoc.
#   -prefix s      tien to cho ten pattern/strategy (mac dinh rong)
#   -run           source file ket qua ngay sau khi tao
#
# Rail (category rail): neu bien ::pgs_rail_blockage ton tai luc source file
# ket qua thi set_pg_strategy cua rail duoc them -blockage $::pgs_rail_blockage.
# Dau "-" trong nets (vd VDD_LOW_SW - VDD_LOW - VSS) luon bi bo di.
# Khoi chua ho tro (ring, macro ...) duoc ghi thanh dong "# TODO" trong file
# ket qua, khong bo qua im lang.
# Chi dung chu ASCII. Khong co ngoac nhon le trong comment.
##############################################################################

# Tool ban moi da co lenh that thi khong dinh nghia lai
if {[llength [info commands generate_pg_script]] && ![llength [info procs generate_pg_script]]} {
    puts "generate_pg_script.tcl: tool da co lenh generate_pg_script that, khong dinh nghia lai"
    return
}

proc pgs_get {d key default} {
    if {[dict exists $d $key]} { return [dict get $d $key] }
    return $default
}

# bo dau "-" trong danh sach net
proc pgs_nets {val} {
    set out {}
    foreach n $val {
        if {$n eq "-"} { continue }
        lappend out $n
    }
    return $out
}

# Doc file cau hinh. Tra ve {straps vias}, moi phan tu la mot dict.
# Khoi con nam trong khoa _children. (Giong parser da chay duoc tren may.)
proc pgs_parse {file} {
    if {![file exists $file]} { error "generate_pg_script: khong tim thay file $file" }
    set fh [open $file r]
    set straps {}
    set vias {}
    set stack {}
    set lineno 0
    while {[gets $fh line] >= 0} {
        incr lineno
        regsub {#.*$} $line {} line
        set line [string trim $line]
        if {$line eq ""} { continue }
        # mo khoi: "Loai: ten" ket thuc bang dau mo ngoac
        if {[regexp {^(\w+)\s*:\s*(\S+)\s*\{$} $line -> btype bname]} {
            lappend stack [list $btype $bname [dict create _type $btype _name $bname _line $lineno]]
            continue
        }
        # dong khoi
        if {$line eq "\}"} {
            if {[llength $stack] == 0} {
                close $fh
                error "generate_pg_script: dong $lineno: dau dong khoi thua"
            }
            set d [lindex [lindex $stack end] 2]
            set stack [lrange $stack 0 end-1]
            if {[llength $stack] == 0} {
                switch -- [dict get $d _type] {
                    StrapConfig { lappend straps $d }
                    ViaConfig   { lappend vias $d }
                    default {
                        lappend straps [dict set d _unsupported 1]
                    }
                }
            } else {
                set parent [lindex $stack end]
                set pd [lindex $parent 2]
                dict lappend pd _children $d
                lset stack end 2 $pd
            }
            continue
        }
        # khoa: gia tri
        if {[regexp {^(\w+)\s*:\s*(.*)$} $line -> key val]} {
            if {[llength $stack] == 0} {
                close $fh
                error "generate_pg_script: dong $lineno nam ngoai moi khoi: $line"
            }
            set val [string trim $val]
            if {[regexp {^\{(.*)\}$} $val -> inner]} { set val [string trim $inner] }
            if {[regexp {^"(.*)"$} $val -> inner]} { set val [string trim $inner] }
            set pd [lindex [lindex $stack end] 2]
            dict set pd $key $val
            lset stack end 2 $pd
            continue
        }
        close $fh
        error "generate_pg_script: dong $lineno khong hieu: $line"
    }
    close $fh
    if {[llength $stack]} {
        error "generate_pg_script: thieu dau dong khoi (con [llength $stack] khoi dang mo)"
    }
    return [list $straps $vias]
}

# Mot StrapConfig -> {danh_sach_dong ten_strategy ten_pattern danh_sach_layer}
proc pgs_emit_strap {d prefix} {
    set name [dict get $d _name]
    if {[dict exists $d _unsupported]} {
        return [list [list "# TODO: khoi [dict get $d _type] $name (dong [dict get $d _line]) chua ho tro, bo qua"] "" "" {}]
    }
    set tag  [pgs_get $d tag $name]
    set cat  [pgs_get $d category mesh]
    set area [pgs_get $d target_area core]
    set pat  "${prefix}P_$tag"
    set str  "${prefix}S_$tag"
    set out  [list "# ---- StrapConfig $name (dong [dict get $d _line]) tag=$tag category=$cat target_area=$area ----"]
    if {![dict exists $d nets]} {
        lappend out "# TODO: StrapConfig $name khong co nets, bo qua"
        return [list $out "" "" {}]
    }
    set nets [pgs_nets [dict get $d nets]]
    set layers {}
    foreach c [pgs_get $d _children {}] {
        if {[dict get $c _type] eq "layer"} { lappend layers $c }
    }
    if {[llength $layers] == 0} {
        lappend out "# TODO: StrapConfig $name khong co layer nao, bo qua"
        return [list $out "" "" {}]
    }
    set lnames {}
    switch -- $cat {
        mesh {
            set specs {}
            foreach l $layers {
                set lname [dict get $l _name]
                lappend lnames $lname
                set dir [string tolower [pgs_get $l direction ""]]
                if {$dir ne "horizontal" && $dir ne "vertical"} {
                    lappend out "# TODO: layer $lname cua $name thieu direction hop le, bo qua StrapConfig nay"
                    return [list $out "" "" {}]
                }
                set s "\{${dir}_layer: $lname\}"
                foreach {k key} {widths width spacings spacing pitch pitch offset offset trim trim} {
                    if {[dict exists $l $k]} { append s " \{$key: [dict get $l $k]\}" }
                }
                lappend specs "\{$s\}"
            }
            lappend out "create_pg_mesh_pattern $pat -layers \{[join $specs { }]\}"
        }
        rail {
            set widths {}
            foreach l $layers {
                lappend lnames [dict get $l _name]
                if {[dict exists $l widths]} { lappend widths [dict get $l widths] }
            }
            set cmd "create_pg_std_cell_conn_pattern $pat -layers \{$lnames\}"
            if {[llength $widths]} { append cmd " -rail_width \{$widths\}" }
            lappend out $cmd
        }
        default {
            lappend out "# TODO: category '$cat' chua ho tro, bo qua StrapConfig $name"
            return [list $out "" "" {}]
        }
    }
    if {$area eq "core"} {
        set areaopt "-core"
    } else {
        set areaopt "-voltage_areas \{$area\}"
        lappend out "# CANH BAO: target_area '$area' duoc hieu la ten voltage area, kiem tra lai"
    }
    set sline "set_pg_strategy $str $areaopt -pattern \{\{name: $pat\} \{nets: \{$nets\}\}\}"
    if {$cat eq "rail"} {
        # neu 03 da tao bien ::pgs_rail_blockage thi rail tranh cac vung do
        lappend out "if \{\[info exists ::pgs_rail_blockage\] && \[llength \$::pgs_rail_blockage\]\} \{"
        lappend out "    $sline -blockage \$::pgs_rail_blockage"
        lappend out "\} else \{"
        lappend out "    $sline"
        lappend out "\}"
    } else {
        lappend out $sline
    }
    return [list $out $str $pat $lnames]
}

# Doc cac ViaRule hop le. Tra ve list cac dict: name cfg line nets upper lower masters
proc pgs_via_rules {vias} {
    set rules {}
    set todo {}
    foreach d $vias {
        set cfg [dict get $d _name]
        foreach r [pgs_get $d _children {}] {
            set rname [dict get $r _name]
            if {[dict get $r _type] ne "ViaRule"} {
                lappend todo "# TODO: khoi [dict get $r _type] $rname trong ViaConfig $cfg chua ho tro"
                continue
            }
            set cat [pgs_get $r category wire_to_wire]
            if {$cat ne "wire_to_wire"} {
                lappend todo "# TODO: ViaRule $rname category '$cat' chua ho tro"
                continue
            }
            if {![dict exists $r upper_layer] || ![dict exists $r lower_layer]} {
                lappend todo "# TODO: ViaRule $rname thieu upper_layer/lower_layer"
                continue
            }
            lappend rules [dict create name $rname cfg $cfg line [dict get $r _line] \
                nets [pgs_nets [pgs_get $r nets ""]] \
                upper [dict get $r upper_layer] lower [dict get $r lower_layer] \
                masters [pgs_get $r via_def ""]]
        }
    }
    return [list $rules $todo]
}

# Proc phu duoc CHEP vao dau file ket qua (de file ket qua tu chay duoc).
# Chay create_pg_vias, bat log, in 1 dong tom tat thay cho dong Error
# PGR-050/051. Loi khac thi in nguyen log ra.
set ::pgs_helper_src {
proc pgs_vias {nets from to masters} {
    set cmd [list create_pg_vias -nets $nets -from_layers $from -to_layers $to]
    if {[llength $masters]} { lappend cmd -via_masters $masters }
    set ::pgs_out ""
    set st [catch {redirect -variable ::pgs_out $cmd} res]
    set out $::pgs_out
    if {$st && $out eq ""} {
        puts "PGVIA $from->$to: redirect khong dung duoc ($res), chay truc tiep"
        eval $cmd
        return -1
    }
    set n 0
    foreach {all c} [regexp -all -inline {Committed ([0-9]+) vias} $out] { incr n $c }
    set code ""
    regexp {\((PGR-[0-9]+)\)} $out -> code
    if {$st} {
        puts "PGVIA $from->$to: LOI Tcl: $res"
        puts $out
    } elseif {$n > 0} {
        puts "PGVIA $from->$to nets=$nets: them $n via"
    } elseif {$code eq "PGR-050"} {
        puts "PGVIA $from->$to nets=$nets: 0 via moi, compile_pg da dat du via o day (PGR-050, binh thuong)"
    } elseif {$code eq "PGR-051"} {
        puts "PGVIA $from->$to nets=$nets: 0 via moi, cho con lai vi pham DRC (PGR-051) -> se hien trong check_pg_missing_vias"
    } else {
        puts "PGVIA $from->$to nets=$nets: 0 via moi, log cua tool:"
        puts $out
    }
    return $n
}
}

proc generate_pg_script {args} {
    set cfg ""
    set outf ""
    set prefix ""
    set mode quiet
    set run 0
    set usage "Dung: generate_pg_script -input <file> -output <file> \[-via_mode quiet|default|rule\] \[-prefix str\] \[-run\]"
    while {[llength $args]} {
        set a [lindex $args 0]
        set args [lrange $args 1 end]
        switch -- $a {
            -input - -config { set cfg    [lindex $args 0]; set args [lrange $args 1 end] }
            -output          { set outf   [lindex $args 0]; set args [lrange $args 1 end] }
            -prefix          { set prefix [lindex $args 0]; set args [lrange $args 1 end] }
            -via_mode        { set mode   [lindex $args 0]; set args [lrange $args 1 end] }
            -run             { set run 1 }
            default          { error "generate_pg_script: tuy chon khong biet '$a'. $usage" }
        }
    }
    if {$cfg eq "" || $outf eq ""} { error "generate_pg_script: thieu -input hoac -output. $usage" }
    if {[lsearch -exact {quiet default rule} $mode] < 0} { error "generate_pg_script: -via_mode phai la quiet, default hoac rule. $usage" }

    lassign [pgs_parse $cfg] straps vias
    lassign [pgs_via_rules $vias] rules todo

    # ---- strap ----
    set body {}
    set strategies {}
    set patterns {}
    set strat_layers {}
    set strap_nets {}
    foreach d $straps {
        lassign [pgs_emit_strap $d $prefix] l s p ln
        lappend body {*}$l ""
        if {$s ne ""} {
            lappend strategies $s
            lappend patterns $p
            dict set strat_layers $s $ln
            foreach n [pgs_nets [pgs_get $d nets ""]] { dict lappend strap_nets $n [dict get $d _name] }
        }
    }
    if {[llength $strategies] == 0} { error "generate_pg_script: khong co StrapConfig hop le nao trong $cfg" }

    # ---- via ----
    set vrname "${prefix}VR_CONFIG"
    set via_lines {}
    if {$mode eq "rule"} {
        set entries {}
        foreach r $rules {
            set su {}
            set sl {}
            dict for {s ln} $strat_layers {
                if {[lsearch -exact $ln [dict get $r upper]] >= 0} { lappend su $s }
                if {[lsearch -exact $ln [dict get $r lower]] >= 0} { lappend sl $s }
            }
            if {[llength $su] == 0 || [llength $sl] == 0} {
                lappend via_lines "# TODO: ViaRule [dict get $r name]: khong co strategy nao chua layer [dict get $r upper] hoac [dict get $r lower]"
                continue
            }
            set vm [dict get $r masters]
            if {$vm eq ""} { set vm default }
            lappend entries "  \{\{\{strategies: \{$su\}\} \{layers: \{[dict get $r upper]\}\}\} \{\{strategies: \{$sl\}\} \{layers: \{[dict get $r lower]\}\}\} \{via_master: \{$vm\}\}\}   "
        }
        if {[llength $entries]} {
            lappend via_lines "# via rule tu ViaConfig (THU NGHIEM: doi chieu help -verbose set_pg_strategy_via_rule)"
            lappend via_lines "set_pg_strategy_via_rule $vrname -via_rule \{"
            foreach e $entries { lappend via_lines [string trimright $e] }
            lappend via_lines "\}"
            lappend via_lines "compile_pg -strategies \{$strategies\} -via_rule $vrname"
        } else {
            lappend via_lines "compile_pg -strategies \{$strategies\}"
        }
    } else {
        lappend via_lines "compile_pg -strategies \{$strategies\}"
    }
    lappend via_lines ""
    if {$mode eq "quiet"} {
        lappend via_lines "# ---- ViaConfig: va via con thieu (moi lenh in 1 dong PGVIA) ----"
        foreach r $rules {
            lappend via_lines "pgs_vias \{[dict get $r nets]\} [dict get $r upper] [dict get $r lower] \{[dict get $r masters]\}   ;# [dict get $r cfg]/[dict get $r name] (dong [dict get $r line])"
        }
    } elseif {$mode eq "default"} {
        lappend via_lines "# ---- ViaConfig: -via_mode default, khong chay create_pg_vias ----"
        foreach r $rules {
            lappend via_lines "#   bo qua [dict get $r cfg]/[dict get $r name]: [dict get $r upper]->[dict get $r lower] nets [dict get $r nets]"
        }
    }
    lappend via_lines {*}$todo

    # ---- dau file ----
    set head [list "# Tao boi generate_pg_script (proc thay the cho ICC2 2018) tu $cfg" \
                   "# luc [clock format [clock seconds] -format {%Y-%m-%d %H:%M:%S}], -via_mode $mode" \
                   "# File nay duoc sinh lai moi lan chay 03. KHONG sua tay: sua file cau hinh hoac proc." \
                   "# File nay KHONG chay check. Check dat trong 03, sau thao tac PG cuoi cung." "" \
                   "# xoa strategy/pattern cung ten neu da tao trong phien nay (khong co thi bo qua)" \
                   "catch \{remove_pg_strategies \{$strategies\}\}" \
                   "catch \{remove_pg_patterns \{$patterns\}\}"]
    if {$mode eq "rule"} { lappend head "catch \{remove_pg_strategy_via_rules $vrname\}" }
    lappend head ""
    if {$mode eq "quiet"} {
        lappend head "# proc phu: chay create_pg_vias va in 1 dong tom tat" [string trim $::pgs_helper_src] ""
    }

    set fh [open $outf w]
    puts $fh [join [concat $head $body $via_lines] "\n"]
    close $fh

    # ---- thong bao ----
    puts "generate_pg_script: doc $cfg -> [llength $straps] StrapConfig, [llength $vias] ViaConfig, [llength $rules] ViaRule"
    puts "generate_pg_script: da ghi $outf ([llength $strategies] strategy, -via_mode $mode)"
    set via_nets {}
    foreach r $rules { foreach n [dict get $r nets] { if {[lsearch -exact $via_nets $n] < 0} { lappend via_nets $n } } }
    foreach n [dict keys $strap_nets] {
        if {[lsearch -exact $via_nets $n] < 0} {
            if {$mode eq "rule"} {
                puts "generate_pg_script: GHI CHU net $n khong co trong ViaRule nao; via rule xet theo layer/strategy nen giao diem cua $n van co via o cac cap layer da khai bao"
            } else {
                puts "generate_pg_script: GHI CHU net $n khong co trong ViaRule nao; compile_pg van dat via mac dinh cho $n, chi la khong chay create_pg_vias cho $n"
            }
        }
    }
    if {[llength [info commands get_nets]] && ![catch {sizeof_collection [get_nets -quiet *]} nn] && $nn > 0} {
        foreach n [lsort -unique [concat [dict keys $strap_nets] $via_nets]] {
            if {[sizeof_collection [get_nets -quiet $n]] == 0} {
                puts "generate_pg_script: CANH BAO net $n khong ton tai trong block hien tai"
            }
        }
    }
    if {$run} {
        puts "generate_pg_script: source $outf"
        uplevel #0 [list source -echo $outf]
    }
    return $outf
}

# Ten cu, de 03 dang dung pg_gen_script -config van chay
proc pg_gen_script {args} {
    set a {}
    foreach x $args {
        if {$x eq "-keep_dash"} {
            puts "pg_gen_script: bo qua -keep_dash (lam hong ket qua, xem ho so muc 10.2 G)"
        } else {
            lappend a $x
        }
    }
    return [uplevel 1 [list generate_pg_script {*}$a]]
}
