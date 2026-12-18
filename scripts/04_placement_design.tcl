###################################
#     Placement Block design      #
###################################
# Cac cho da SUA so voi script goc cua thay danh dau "### [SUA n]".
# Moi dong khac giu nguyen.
#   [SUA 1] comment dong enhanced_auto_density_control (ICC2 2018 khong co option nay -> loi, source se dung)
#   [SUA 2] source fix_vddg.tcl truoc check_mv_design (noi VDDG cua 22 buffer, het MV-009/MV-050)
#   [SUA 3] (DA BO) set_max_transition: khong phai nguyen nhan chinh
#   [SUA 6] add_buffer tai chan O[*] cua SRAM: net tri-state -> ICC2 khong tu buffer (check_bufferability)
#   [THEM]  dong sizeof_collection truoc khoi ISO (ban them de xem so ISO, khong anh huong)
#   [SUA 4] save_block sau moi place_opt (phong may ao crash)
#   [SUA 5] gop lai dong comment "### output data:" bi tach dong

### Load design setting
set step "placement"
set previous_step "powerplan"

### Note: check and update variable in for ./rm_setup/design_info_setup.tcl for your block
source ./rm_setup/design_info_setup.tcl
source ./rm_setup/setup.tcl
### Copy nlib:
set NLIB "nlib/$DESIGN_LIBRARY"
if {[file exist $NLIB]} {sh rm -rf $NLIB}
if {[file exist nlib/$Previous_nlib]} {sh cp -rf  nlib/$Previous_nlib $NLIB} else {echo "Previous design does not exist, please check again"}

### Open design
open_lib $NLIB
open_block $DESIGN_NAME
link_block


#################################
## MCMM Setup
##################################
source ./rm_setup/icc2_pnr_setup.tcl

source -echo scripts/mmmc/create_mcmm.tcl

report_pvt
##
set_lib_cell_purpose -include optimization [get_lib_cells $TIE_LIB_CELL_PATTERN_LIST]
set_dont_touch [get_lib_cells $TIE_LIB_CELL_PATTERN_LIST] false
#      Limit the fanout of each tie cell to 8
set_app_options -name opt.tie_cell.max_fanout -value 8

##
### [SUA 1] ICC2 O-2018.06 bao "Invalid option name" cho option nay -> comment lai
#set_app_options -name place.coarse.enhanced_auto_density_control -value true
set_app_options -name opt.dft.optimize_scan_chain -value false
set_app_options -name place.coarse.continue_on_missing_scandef -value true
set_app_options -name place.legalize.enable_advanced_legalizer -value true
set_app_options -name opt.common.enable_rde -value true

### [SUA 2] noi VDDG cua 22 buffer always-on vao VDD_LOW (truoc check_mv_design)
source scripts/fix_vddg.tcl
##
check_mv_design


## place ISO cell first
### [THEM] chi in so ISO cell
sizeof_collection [get_cells -physical_context *_UPF_ISO -q]
if {[sizeof_collection [get_cells -physical_context *_UPF_ISO -q]]>0} {
  set iso_cell [get_cells -physical_context *_UPF_ISO]
  set iso_out_pin [get_pins -physical_context -of_objects $iso_cell -filter "direction==out"]
  set iso_net [get_nets -phy -of_object $iso_out_pin -f "net_type!= power && net_type!=ground"]
  set load_pin [get_pins -phy -of_object $iso_net -f "direction==in" -q]
  set load_port [get_ports -phy -of_object $iso_net -q]
  if {[sizeof_collection $load_pin] >0 } {
            magnet_placement -cells $iso_cell $load_pin
            set_attribute $iso_cell -name physical_status -value legalize_only
  }
  if {[sizeof_collection $load_port] >0 } {
           magnet_placement -cells $iso_cell $load_port
           set_attribute $iso_cell -name physical_status -value legalize_only
  }
}


### [SUA 6] chen 1 buffer ngay sau moi chan O[*] cua SRAM.
### Chan O cua SRAMLP1RW64x32 la tri-state -> place_opt khong tu buffer net nay.
### Chi chen cho net co DUNG 1 driver (khong phai bus dung chung) -> khong doi chuc nang.
set sram_o_pins {}
set sram_o_skip 0
foreach_in_collection p [get_pins bslice_sram/sram*_ram/O* -filter "direction==out"] {
  set n [get_nets -quiet -of_objects $p]
  if {[sizeof_collection $n] == 0} {incr sram_o_skip ; continue}
  if {[sizeof_collection [get_pins -leaf -of_objects $n -filter "direction==out"]] == 1} {
    append_to_collection sram_o_pins $p
  } else {
    incr sram_o_skip
  }
}
echo "SRAM O pins se chen buffer: [sizeof_collection $sram_o_pins]   bo qua (khong net / nhieu driver): $sram_o_skip"
add_buffer $sram_o_pins -lib_cell NBUFFX8_LVT -new_cell_names sram_out_buf -new_net_names sram_out_net

##
place_opt -from initial_place -to initial_place
### [SUA 4]
save_block
place_opt -from initial_drc -to initial_drc
### [SUA 4]
save_block
place_opt -from initial_opto -to final_opto
### [SUA 4]
save_block
##
route_global  -congestion_map_only true
save_block

#####
report_qor -summary  > reports/${step}.timing_qor_summary.rpt
report_threshold_voltage_groups > reports/${step}.vth_ratio.rpt
report_timing  > reports/${step}.timing.rpt
report_timing -report_by group > reports/${step}.timing_group_summary.rpt


#### Save block
save_block

### [SUA 5] output data:
## write lef of block, will be used later when needed
sh mkdir -p outputs/$step
write_def outputs/$step/$DESIGN_NAME.def

## Create Abstract model, use for Top PnR
create_abstract -read_only -timing_level full_interface

close_lib -all
exit
