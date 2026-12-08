set root_dir [file normalize [file join [file dirname [info script]] ..]]
cd $root_dir

file mkdir build/final_bitstream
open_checkpoint build/vivado/post_route.dcp

puts "TARGET_PART=[get_property PART [current_design]]"
puts "CFGBVS=[get_property CFGBVS [current_design]]"
puts "CONFIG_VOLTAGE=[get_property CONFIG_VOLTAGE [current_design]]"

if {[get_property PART [current_design]] ne "xc7a100tcsg324-1"} {
    error "Incorrect FPGA part"
}

if {[get_property CFGBVS [current_design]] ne "VCCO"} {
    error "Incorrect CFGBVS configuration"
}

if {[get_property CONFIG_VOLTAGE [current_design]] != 3.3} {
    error "Incorrect configuration voltage"
}

report_drc -file build/final_bitstream/drc.rpt
report_timing_summary -file build/final_bitstream/timing_summary.rpt
report_route_status -file build/final_bitstream/route_status.rpt
report_utilization -file build/final_bitstream/utilization.rpt

if {[llength [get_drc_violations -quiet]] != 0} {
    error "DRC violations detected"
}

set setup_path [get_timing_paths -delay_type max -max_paths 1]
set hold_path [get_timing_paths -delay_type min -max_paths 1]

if {[llength $setup_path] == 0 || [llength $hold_path] == 0} {
    error "Timing paths unavailable"
}

set setup_slack [get_property SLACK $setup_path]
set hold_slack [get_property SLACK $hold_path]

puts "SETUP_SLACK=$setup_slack"
puts "HOLD_SLACK=$hold_slack"

if {$setup_slack < 0 || $hold_slack < 0} {
    error "Timing verification failed"
}

puts "FINAL_VERIFICATION_PASS"

write_bitstream -force build/final_bitstream/smart_home_energy.bit

puts "FINAL_BITSTREAM_GENERATION_PASS"

close_design
exit
