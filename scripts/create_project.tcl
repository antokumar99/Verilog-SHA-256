################################################################################
## File        : create_project.tcl
## Project     : 8-bit Gate-Level Hash Engine (hash8)
## Board       : Digilent Basys 3  --  Xilinx Artix-7 xc7a35tcpg236-1
##
## Creates the Vivado project from scratch, adds every source file, then runs
## synthesis, implementation and bitstream generation, and writes the
## utilisation and timing reports.
##
## Usage (batch, recommended):
##     vivado -mode batch -source scripts/create_project.tcl
##
## Usage (from an open Vivado Tcl console):
##     cd <repo root>
##     source scripts/create_project.tcl
##
## The generated project lives in project_files/ and is fully disposable --
## delete that directory and re-run this script to rebuild from a clean state.
################################################################################

set script_dir [file dirname [file normalize [info script]]]
set proj_root  [file dirname $script_dir]
set proj_name  "hash8"
set proj_dir   [file join $proj_root project_files]
set part_name  "xc7a35tcpg236-1"
set top_module "hash8_board_top"

puts ""
puts "================================================================"
puts "  8-bit Gate-Level Hash Engine -- Vivado project builder"
puts "  Part      : $part_name"
puts "  Top       : $top_module"
puts "  Repo root : $proj_root"
puts "================================================================"

################################################################################
## Step 1 -- create the project
##
## -force deletes any previous project_files/ content.  This matters: a stale
## incremental checkpoint from an earlier build is a classic source of
## "my fix did not take effect" confusion.
################################################################################
puts "\n\[1/8\] Creating project $proj_name"

create_project $proj_name $proj_dir -part $part_name -force

# Setting board_part enables the Digilent board files if they are installed.
# It is optional -- the part number alone is enough to build.
if {[llength [get_board_parts -quiet digilentinc.com:basys3:part0:1.1]] > 0} {
    set_property board_part digilentinc.com:basys3:part0:1.1 [current_project]
    puts "      Basys 3 board part applied"
} else {
    puts "      Basys 3 board files not installed -- building by part number only"
}

set_property target_language    Verilog [current_project]
set_property simulator_language Verilog [current_project]

################################################################################
## Step 2 -- add RTL sources
##
## Listed bottom-up so the hierarchy reads naturally in the GUI.
################################################################################
puts "\n\[2/8\] Adding RTL sources"

set rtl_files [list \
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

foreach f $rtl_files {
    if {![file exists $f]} {
        error "Missing RTL source: $f"
    }
}

add_files -norecurse -fileset sources_1 $rtl_files

# The board wrapper is the synthesis top level, NOT hash8_top and NOT the
# testbench.  Setting this explicitly stops Vivado from inferring a leaf module
# as top when the hierarchy is ambiguous.
set_property top $top_module [get_filesets sources_1]

update_compile_order -fileset sources_1

puts "      [llength $rtl_files] RTL files added, top = $top_module"

################################################################################
## Step 3 -- add constraints
################################################################################
puts "\n\[3/8\] Adding XDC constraints"

set xdc_file [file join $proj_root constraints hash8_top.xdc]
if {![file exists $xdc_file]} {
    error "Missing constraints file: $xdc_file"
}

add_files -norecurse -fileset constrs_1 $xdc_file
set_property target_constrs_file $xdc_file [current_fileset -constrset]

################################################################################
## Step 4 -- add the simulation testbench
##
## Marked simulation-only so it can never leak into the synthesis netlist.
################################################################################
puts "\n\[4/8\] Adding simulation sources"

set tb_file [file join $proj_root sim hash8_tb.v]
if {![file exists $tb_file]} {
    error "Missing testbench: $tb_file"
}

add_files -norecurse -fileset sim_1 $tb_file
set_property used_in_synthesis      false [get_files $tb_file]
set_property used_in_implementation false [get_files $tb_file]
set_property top hash8_tb [get_filesets sim_1]

update_compile_order -fileset sim_1

################################################################################
## Step 5 -- synthesis
################################################################################
puts "\n\[5/8\] Running synthesis"

# Keep the module hierarchy intact so every gate-level primitive stays visible
# in the synthesised netlist and in the schematic viewer.
set_property -name {STEPS.SYNTH_DESIGN.ARGS.FLATTEN_HIERARCHY} \
             -value {none} -objects [get_runs synth_1]

reset_run synth_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1

if {[get_property PROGRESS [get_runs synth_1]] != "100%"} {
    error "SYNTHESIS FAILED -- see $proj_dir/${proj_name}.runs/synth_1"
}
puts "      Synthesis complete"

################################################################################
## Step 6 -- implementation
################################################################################
puts "\n\[6/8\] Running implementation"

launch_runs impl_1 -jobs 4
wait_on_run impl_1

if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
    error "IMPLEMENTATION FAILED -- see $proj_dir/${proj_name}.runs/impl_1"
}
puts "      Implementation complete"

################################################################################
## Step 7 -- bitstream
################################################################################
puts "\n\[7/8\] Generating bitstream"

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

set bit_file [file join $proj_dir ${proj_name}.runs impl_1 ${top_module}.bit]
if {![file exists $bit_file]} {
    error "BITSTREAM NOT FOUND at $bit_file"
}
puts "      Bitstream written"

################################################################################
## Step 8 -- reports
################################################################################
puts "\n\[8/8\] Writing reports"

set report_dir [file join $proj_root reports]
file mkdir $report_dir

open_run impl_1

report_utilization       -file [file join $report_dir utilization.rpt]
report_timing_summary    -file [file join $report_dir timing_summary.rpt]
report_drc               -file [file join $report_dir drc.rpt]
report_clock_utilization -file [file join $report_dir clock_utilization.rpt]

# Pull the headline timing number out for the console summary.
set wns [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]

puts ""
puts "================================================================"
puts "  BUILD COMPLETE"
puts "  Bitstream : $bit_file"
puts "  Reports   : $report_dir"
puts "  Setup WNS : $wns ns"
puts ""
puts "  To program the board:"
puts "    open_hw_manager"
puts "    connect_hw_server"
puts "    open_hw_target"
puts "    set_property PROGRAM.FILE {$bit_file} \[current_hw_device\]"
puts "    program_hw_devices \[current_hw_device\]"
puts "================================================================"
puts ""
