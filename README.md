# AXI4-Lite to APB Bridge

This repository contains a synthesizable, parameterized AXI4-Lite to APB bridge written in SystemVerilog. It translates AXI4-Lite memory-mapped transactions into standard APB transfers, allowing high-speed bus masters to interface with simpler, lower-speed peripheral registers.

## Features
- **Protocol Translation:** Converts 5-channel AXI4-Lite handshakes to the standard 3-state APB sequence (IDLE, SETUP, ACCESS).
- **Wait-State Handling:** Stalls the AXI bus correctly if the APB slave drops `PREADY`.
- **Address Decoding:** Maps memory addresses to specific APB slaves. Generates a `DECERR` (Decode Error) response if an unmapped address is accessed.
- **Configurable:** Address width, data width, and number of slaves are parameterized.

## Repository Structure
- `axi_apb_bridge.sv`: The main bridge RTL.
- `tb_axi_apb_bridge.sv`: SystemVerilog testbench containing a dummy APB slave to verify transactions.
- `Makefile`: Basic build script for Icarus Verilog.
- `waveform.png`: Simulation trace.

## Simulation & Waveforms

The design is verified using Icarus Verilog and GTKWave. The testbench executes a standard write followed by a read, confirming protocol compliance and correct data latching.

![GTKWave Simulation](waveform.png)
*Waveform trace showing a 32-bit write of `0xA5A51234` followed by a read returning `0xDEADBEEF`.*

## How to Run

You will need **Icarus Verilog** (`iverilog`) and **GTKWave** installed.

Clone the repository and build the simulation:
```bash
git clone [https://github.com/YOUR_USERNAME/axi4-apb-bridge.git](https://github.com/YOUR_USERNAME/axi4-apb-bridge.git)
cd axi4-apb-bridge
make
