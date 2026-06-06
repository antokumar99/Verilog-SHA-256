################################################################################
## File        : run_sim.tcl
## Project     : 8-bit Gate-Level Hash Engine (hash8)
##
## Runs the self-checking testbench in Vivado's xsim without needing the GUI or
## a pre-existing project.  Creates a scratch project in project_files/sim_only,
## elaborates hash8_tb and runs it to completion.
##
## Usage:
##     vivado -mode batch -source scripts/run_sim.tcl
##
## The run passes if the console prints "RESULT: ALL n CHECKS PASSED".
################################################################################

set script_dir [file dirname [file normalize [info script]]]
set proj_root  [file dirname $script_dir]
set sim_dir    [file join $proj_root project_files sim_only]

puts ""
puts "================================================================"
puts "  Running hash8_tb in xsim"
puts "================================================================"

create_project hash8_sim $sim_dir -part xc7a35tcpg236-1 -force

add_files -norecurse -fileset sources_1 [list \
    [file join $proj_root rtl hash8_xor.v]        \
    [file join $proj_root rtl hash8_adder.v]      \
    [file join $proj_root rtl hash8_rotr.v]       \
    [file join $proj_root rtl hash8_mod.v]        \
    [file join $proj_root rtl hash8_constants.v]  \
    [file join $proj_root rtl hash8_alu.v]        \
    [file join $proj_root rtl hash8_schedule.v]   \
    [file join $proj_root rtl hash8_control.v]    \
    [file join $proj_root rtl hash8_top.v]        \
    [file join $proj_root rtl hash8_seg7.v]       \
    [file join $proj_root rtl hash8_board_top.v]  \
]
set_property top hash8_board_top [get_filesets sources_1]
update_compile_order -fileset sources_1

add_files -norecurse -fileset sim_1 [file join $proj_root sim hash8_tb.v]
set_property top hash8_tb [get_filesets sim_1]
update_compile_order -fileset sim_1

# The testbench calls $finish itself, so no -runtime limit is needed.
launch_simulation
run all

puts ""
puts "================================================================"
puts "  Simulation finished -- check the console output above."
puts "================================================================"
puts ""
