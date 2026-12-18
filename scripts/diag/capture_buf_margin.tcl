################################################################################
# capture_buf_margin.tcl -- CHI DOC. Voi moi leaf clock buffer: so sink, slack setup nho nhat
#   cua path DI RA tu sink (min_out_setup) va slack hold nho nhat cua path DI VAO sink (min_in_hold).
#   Dung truoc khi day tre clock phia capture (useful skew).
################################################################################
foreach drv {bslice_post/buf_drc_cln22808 bslice_post/cts_buf_270322650 bslice_post/cts_buf_270222649} {
    set c [get_cells $drv]
    set n [get_nets -of_objects [get_pins -of_objects $c -filter "direction==out"]]
    set sinks [get_pins -leaf -of_objects $n -filter "direction==in"]
    set regs [get_cells -of_objects $sinks]
    set dpins [get_pins -quiet -of_objects $regs -filter "direction==in && is_clock_pin==false && port_type==signal"]
    set out_s [get_timing_paths -scenarios [all_scenarios] -from $sinks -max_paths 1]
    set in_h  [get_timing_paths -scenarios [all_scenarios] -to $dpins -delay_type min -max_paths 1]
    echo "$drv ([get_attribute $c ref_name]) sinks=[sizeof_collection $sinks] | min_out_setup=[get_attribute -quiet $out_s slack] | min_in_hold=[get_attribute -quiet $in_h slack]"
}
