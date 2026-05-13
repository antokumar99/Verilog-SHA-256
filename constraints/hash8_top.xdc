################################################################################
## File        : hash8_top.xdc
## Project     : 8-bit Gate-Level Hash Engine (hash8)
## Board       : Digilent Basys 3  --  Xilinx Artix-7 xc7a35tcpg236-1
##
## Constrains the ports of hash8_board_top (the synthesis top level).
##
## Every PACKAGE_PIN below is taken from the Basys 3 Reference Manual
## (Rev. B) and the Digilent Basys3_Master.xdc.
##
##   clk         W5              100 MHz oscillator
##   btn_rst     U18   BTNC      reset
##   btn_start   W19   BTNL      start
##   i_data[0]   V17   SW0  ...  i_data[15] R2  SW15
##   seg[0..6]   W7 W6 U8 V8 U5 V5 U7       cathodes a..g
##   dp          V7                          decimal point
##   an[0..3]    U2 U4 V4 W4                 digit anodes
##   led_valid   U16   LD0
##   led_busy    E19   LD1
##
## Unused board resources (BTNU/BTND/BTNR, LD2..LD15, PMOD, VGA, USB, UART)
## are deliberately left unconstrained -- they are not ports of this design.
################################################################################

################################################################################
## Configuration
################################################################################
set_property CFGBVS         VCCO      [current_design]
set_property CONFIG_VOLTAGE 3.3       [current_design]

################################################################################
## Clock -- 100 MHz on-board oscillator
################################################################################
set_property PACKAGE_PIN W5       [get_ports clk]
set_property IOSTANDARD  LVCMOS33 [get_ports clk]

create_clock -name sys_clk_pin -period 10.000 -waveform {0.000 5.000} [get_ports clk]

################################################################################
## Push buttons
##   BTNC (centre) = reset
##   BTNL (left)   = start
## Both read logic 1 while pressed.
################################################################################
set_property PACKAGE_PIN U18      [get_ports btn_rst]
set_property IOSTANDARD  LVCMOS33 [get_ports btn_rst]

set_property PACKAGE_PIN W19      [get_ports btn_start]
set_property IOSTANDARD  LVCMOS33 [get_ports btn_start]

################################################################################
## Slide switches -- 16-bit input value, SW15 is the MSB
################################################################################
set_property PACKAGE_PIN V17      [get_ports {i_data[0]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[0]}]

set_property PACKAGE_PIN V16      [get_ports {i_data[1]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[1]}]

set_property PACKAGE_PIN W16      [get_ports {i_data[2]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[2]}]

set_property PACKAGE_PIN W17      [get_ports {i_data[3]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[3]}]

set_property PACKAGE_PIN W15      [get_ports {i_data[4]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[4]}]

set_property PACKAGE_PIN V15      [get_ports {i_data[5]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[5]}]

set_property PACKAGE_PIN W14      [get_ports {i_data[6]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[6]}]

set_property PACKAGE_PIN W13      [get_ports {i_data[7]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[7]}]

set_property PACKAGE_PIN V2       [get_ports {i_data[8]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[8]}]

set_property PACKAGE_PIN T3       [get_ports {i_data[9]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[9]}]

set_property PACKAGE_PIN T2       [get_ports {i_data[10]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[10]}]

set_property PACKAGE_PIN R3       [get_ports {i_data[11]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[11]}]

set_property PACKAGE_PIN W2       [get_ports {i_data[12]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[12]}]

set_property PACKAGE_PIN U1       [get_ports {i_data[13]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[13]}]

set_property PACKAGE_PIN T1       [get_ports {i_data[14]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[14]}]

set_property PACKAGE_PIN R2       [get_ports {i_data[15]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {i_data[15]}]

################################################################################
## Status LEDs
################################################################################
set_property PACKAGE_PIN U16      [get_ports led_valid]
set_property IOSTANDARD  LVCMOS33 [get_ports led_valid]

set_property PACKAGE_PIN E19      [get_ports led_busy]
set_property IOSTANDARD  LVCMOS33 [get_ports led_busy]

################################################################################
## Seven-segment display -- cathodes seg[6:0] = {g,f,e,d,c,b,a}, active low
################################################################################
set_property PACKAGE_PIN W7       [get_ports {seg[0]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {seg[0]}]

set_property PACKAGE_PIN W6       [get_ports {seg[1]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {seg[1]}]

set_property PACKAGE_PIN U8       [get_ports {seg[2]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {seg[2]}]

set_property PACKAGE_PIN V8       [get_ports {seg[3]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {seg[3]}]

set_property PACKAGE_PIN U5       [get_ports {seg[4]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {seg[4]}]

set_property PACKAGE_PIN V5       [get_ports {seg[5]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {seg[5]}]

set_property PACKAGE_PIN U7       [get_ports {seg[6]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {seg[6]}]

## Decimal point (driven permanently off)
set_property PACKAGE_PIN V7       [get_ports dp]
set_property IOSTANDARD  LVCMOS33 [get_ports dp]

################################################################################
## Seven-segment display -- digit anodes, active low
################################################################################
set_property PACKAGE_PIN U2       [get_ports {an[0]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {an[0]}]

set_property PACKAGE_PIN U4       [get_ports {an[1]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {an[1]}]

set_property PACKAGE_PIN V4       [get_ports {an[2]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {an[2]}]

set_property PACKAGE_PIN W4       [get_ports {an[3]}]
set_property IOSTANDARD  LVCMOS33 [get_ports {an[3]}]

################################################################################
## Timing exceptions
##
## The switches and buttons are asynchronous to sys_clk and are captured by
## explicit synchronisers in hash8_board_top, so their input paths carry no
## meaningful timing requirement.  The seven-segment outputs and status LEDs
## drive human-visible devices refreshed at 763 Hz, so their output paths are
## likewise unconstrained.
################################################################################
set_false_path -from [get_ports btn_rst]
set_false_path -from [get_ports btn_start]
set_false_path -from [get_ports {i_data[*]}]

set_false_path -to [get_ports {seg[*]}]
set_false_path -to [get_ports dp]
set_false_path -to [get_ports {an[*]}]
set_false_path -to [get_ports led_valid]
set_false_path -to [get_ports led_busy]
