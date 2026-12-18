################################################################################
# 05_save_bslice_abstract.tcl -- Luu ban cuoi thanh block bslice va tao abstract
# Luu y: save_block -as KHONG doi current_block -> phai dong roi open_block ban moi.
#        save_block -as bslice GHI DE block bslice goc cua buoc 08 (nen co ban du phong truoc,
#        vi du save_block -as routeOpt_timing_met).
################################################################################
connect_pg_net -automatic
save_block -as bslice
close_blocks -force
open_block bslice.design
report_qor -summary          ;# mo lai -> full extraction, so lieu co the dich vai ps
create_abstract -read_only -timing_level full_interface
save_block
save_lib -all
