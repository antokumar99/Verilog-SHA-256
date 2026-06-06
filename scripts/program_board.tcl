################################################################################
## File        : program_board.tcl
## Project     : 8-bit Gate-Level Hash Engine (hash8)
##
## Programs the Basys 3 over USB-JTAG with the bitstream produced by
## create_project.tcl.  The configuration is volatile -- it is lost when the
## board is power cycled.
##
## Usage:
##     vivado -mode batch -source scripts/program_board.tcl
##
## Connect the Basys 3 to USB, set the power switch on, and make sure JP1 is
## set to JTAG before running this.
################################################################################

set script_dir [file dirname [file normalize [info script]]]
set proj_root  [file dirname $script_dir]
set bit_file   [file join $proj_root project_files hash8.runs impl_1 hash8_board_top.bit]

if {![file exists $bit_file]} {
    error "Bitstream not found: $bit_file\nRun scripts/create_project.tcl first."
}

puts "\nProgramming Basys 3 with: $bit_file\n"

open_hw_manager
connect_hw_server
open_hw_target

current_hw_device [lindex [get_hw_devices] 0]
refresh_hw_device -update_hw_probes false [current_hw_device]

set_property PROGRAM.FILE $bit_file [current_hw_device]
program_hw_devices [current_hw_device]

puts "\nDone. The seven-segment display should show ---- until BTNL is pressed.\n"

close_hw_manager
