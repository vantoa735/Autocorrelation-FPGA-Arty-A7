set root_dir [file normalize [file join [file dirname [info script]] ..]]
set project_dir [file join $root_dir build vivado_arty35]
file mkdir $project_dir
create_project autocorr_arty35 $project_dir -part xc7a35ticsg324-1L -force

add_files [list \
    [file join $root_dir rtl uart_rx.sv] \
    [file join $root_dir rtl uart_tx.sv] \
    [file join $root_dir rtl autocorr_top.sv]]
add_files -fileset constrs_1 [file join $root_dir constraints arty_a7_35.xdc]
add_files -fileset sim_1 [file join $root_dir tb tb_autocorr_top.sv]
set_property top autocorr_top [get_filesets sources_1]
set_property top tb_autocorr_top [get_filesets sim_1]
set_property target_language Verilog [current_project]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Project created: [file join $project_dir autocorr_arty35.xpr]"
