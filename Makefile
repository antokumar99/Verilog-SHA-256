################################################################################
# Makefile -- 8-bit Gate-Level Hash Engine (hash8)
#
# Convenience targets for Linux/macOS. Windows users can use scripts\build.bat
# instead, or run the Tcl scripts directly.
#
#   make            same as 'make bitstream'
#   make bitstream  full Vivado flow: synthesis, implementation, bitstream
#   make sim        run the self-checking testbench in Vivado xsim
#   make iverilog   run the same testbench under Icarus Verilog
#   make golden     regenerate the expected digests from the Python model
#   make program    program the Basys 3 over USB-JTAG
#   make lint       syntax-only elaboration check with Icarus Verilog
#   make clean      remove generated project, reports and simulation output
################################################################################

VIVADO   ?= vivado
IVERILOG ?= iverilog
VVP      ?= vvp
PYTHON   ?= python3

RTL_SRCS := \
	rtl/hash8_xor.v \
	rtl/hash8_adder.v \
	rtl/hash8_rotr.v \
	rtl/hash8_mod.v \
	rtl/hash8_constants.v \
	rtl/hash8_alu.v \
	rtl/hash8_schedule.v \
	rtl/hash8_control.v \
	rtl/hash8_top.v \
	rtl/hash8_seg7.v \
	rtl/hash8_board_top.v

TB_SRC   := sim/hash8_tb.v
SIM_OUT  := hash8.vvp

.PHONY: all bitstream sim iverilog golden program lint clean

all: bitstream

bitstream:
	$(VIVADO) -mode batch -notrace -source scripts/create_project.tcl

sim:
	$(VIVADO) -mode batch -notrace -source scripts/run_sim.tcl

program:
	$(VIVADO) -mode batch -notrace -source scripts/program_board.tcl

golden:
	$(PYTHON) docs/golden_model.py

# Full simulation under the open-source toolchain.
iverilog: $(SIM_OUT)
	$(VVP) $(SIM_OUT)

$(SIM_OUT): $(RTL_SRCS) $(TB_SRC)
	$(IVERILOG) -g2001 -Wall -o $@ -s hash8_tb $(RTL_SRCS) $(TB_SRC)

# Elaborate the synthesis top level without running anything -- catches syntax
# and port-connection errors quickly.
lint:
	$(IVERILOG) -g2001 -Wall -o /dev/null -s hash8_board_top $(RTL_SRCS)
	@echo "lint: OK"

clean:
	rm -rf project_files/hash8* project_files/sim_only reports
	rm -rf .Xil xsim.dir webtalk*.jou webtalk*.log
	rm -f  $(SIM_OUT) *.jou *.log *.str *.vcd *.wdb
	@echo "clean: done"
