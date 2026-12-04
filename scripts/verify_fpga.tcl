set root_dir [file normalize [file join [file dirname [info script]] ..]]
cd $root_dir

file mkdir build/vivado

puts "Starting FPGA verification"

read_verilog [glob rtl/*.v]
read_xdc constraints/nexys_a7.xdc

puts "Running synthesis"

synth_design -top top -part xc7a100tcsg324-1

write_checkpoint -force build/vivado/post_synthesis.dcp

report_utilization -file build/vivado/synthesis_utilization.rpt

puts "Running implementation"

opt_design
place_design
route_design

write_checkpoint -force build/vivado/post_route.dcp

puts "Generating verification reports"

report_timing_summary -file build/vivado/timing_summary.rpt

report_timing -delay_type max -max_paths 20 \
    -file build/vivado/setup_paths.rpt

report_timing -delay_type min -max_paths 20 \
    -file build/vivado/hold_paths.rpt

report_utilization -file build/vivado/utilization.rpt

report_drc -file build/vivado/drc.rpt

report_methodology -file build/vivado/methodology.rpt

puts "FPGA verification completed"
puts "Inspect reports inside build/vivado"
