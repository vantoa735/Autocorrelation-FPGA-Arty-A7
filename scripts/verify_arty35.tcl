# Independent verification project; leaves the GUI project untouched.
set root_dir [file normalize [file join [file dirname [info script]] ..]]
set project_dir [file join $root_dir build verify_arty35]
file mkdir $project_dir
create_project autocorr_verify $project_dir -part xc7a35ticsg324-1L -force

add_files [list \
    [file join $root_dir rtl uart_rx.sv] \
    [file join $root_dir rtl uart_tx.sv] \
    [file join $root_dir rtl autocorr_top.sv]]
add_files -fileset constrs_1 [file join $root_dir constraints arty_a7_35.xdc]
add_files -fileset sim_1 [file join $root_dir tb tb_autocorr_top.sv]
set_property top autocorr_top [get_filesets sources_1]
set_property top tb_autocorr_top [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

launch_simulation
run all
close_sim

launch_runs synth_1 -jobs 4
wait_on_run synth_1
if {![string match "*Complete*" [get_property STATUS [get_runs synth_1]]]} {
    error "Synthesis failed"
}
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
if {![string match "*Complete*" [get_property STATUS [get_runs impl_1]]]} {
    error "Implementation or bitstream generation failed"
}
open_run impl_1
report_timing_summary -file [file join $root_dir build verify_timing.txt]
report_utilization -file [file join $root_dir build verify_utilization.txt]
set worst_path [get_timing_paths -setup -max_paths 1]
set worst_slack [get_property SLACK $worst_path]
puts "VERIFY_WNS_NS=$worst_slack"
if {$worst_slack < 0} {
    error "Timing still fails: $worst_slack ns"
}
puts "VERIFY_BITSTREAM=[file join [get_property DIRECTORY [get_runs impl_1]] autocorr_top.bit]"
