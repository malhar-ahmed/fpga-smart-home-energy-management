set root_dir [file normalize [file join [file dirname [info script]] ..]]
cd $root_dir

puts "========================================"
puts " SMART HOME ENERGY - FPGA PROGRAMMING"
puts "========================================"

set bitfile [file normalize build/final_bitstream/smart_home_energy.bit]

if {![file exists $bitfile]} {
    error "Final bitstream not found"
}

puts "BITSTREAM_FILE=$bitfile"

open_hw_manager
connect_hw_server
open_hw_target

set devices [get_hw_devices -quiet xc7a100t*]

if {[llength $devices] != 1} {
    error "Expected exactly one Artix-7 100T FPGA"
}

set fpga [lindex $devices 0]

current_hw_device $fpga
refresh_hw_device $fpga

puts "FPGA_DEVICE=$fpga"
puts "FPGA_PART=[get_property PART $fpga]"

if {[get_property PART $fpga] ne "xc7a100t"} {
    error "Incorrect FPGA detected"
}

set_property PROGRAM.FILE $bitfile $fpga

puts "PROGRAMMING_FPGA"

program_hw_devices $fpga
refresh_hw_device $fpga

puts "FPGA_PROGRAMMING_PASS"

close_hw_target
disconnect_hw_server
close_hw_manager

exit
