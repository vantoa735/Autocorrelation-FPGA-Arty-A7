source [file join [file dirname [info script]] create_project.tcl]
launch_runs synth_1 -jobs 4
wait_on_run synth_1
set synth_status [get_property STATUS [get_runs synth_1]]
if {![string match "*Complete*" $synth_status]} {
    error "Synthesis did not complete. Inspect Vivado run logs."
}
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
set run_status [get_property STATUS [get_runs impl_1]]
puts "Implementation status: $run_status"
if {![string match "*Complete*" $run_status]} {
    error "Bitstream generation did not complete. Inspect Vivado run logs."
}
open_run impl_1
report_utilization -file [file join $root_dir build utilization.txt]
report_timing_summary -file [file join $root_dir build timing_summary.txt]
puts "Bitstream: [file join [get_property DIRECTORY [get_runs impl_1]] autocorr_top.bit]"
