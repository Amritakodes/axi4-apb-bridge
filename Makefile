# Variables
VERILOG_FILES = axi_apb_bridge.sv tb_axi_apb_bridge.sv
OUT_FILE = sim.out
VCD_FILE = dump.vcd

# Default target: compile and run simulation
all: compile run

# Compile SystemVerilog using Icarus Verilog (-g2012 enables IEEE 1800-2012)
compile:
	iverilog -g2012 -o $(OUT_FILE) $(VERILOG_FILES)

# Run simulation executable via VVP
run:
	vvp $(OUT_FILE)

# Launch GTKWave to view waveforms
wave:
	gtkwave $(VCD_FILE) &

# Clean build artifacts
clean:
	rm -f $(OUT_FILE) $(VCD_FILE)