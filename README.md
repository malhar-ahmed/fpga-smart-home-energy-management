# FPGA-Based Smart Home Energy & Load Management System

## Academic Information

- University: University of Ruhuna
- Faculty: Faculty of Engineering
- Department: Electrical and Information Engineering
- Module: EC5202 - Digital Systems Design with HDL
- Project: FPGA Mini Project
- Team Size: 4
- FPGA Board: Digilent Nexys A7-100T (Artix-7)
- Hardware Description Language: Verilog HDL

## Project Overview

This project implements a smart home energy and load
management system using an FPGA.

The system manages four simulated household appliances
according to their power requirements, priorities and
the available power limit.

When the requested power exceeds the available limit,
lower-priority appliances that cannot be supported are
disconnected automatically.

Previously shed appliances are restored after a two-second
delay when sufficient power becomes available.

The system also estimates accumulated energy consumption.

Household appliances are represented using onboard
switches and LEDs. No actual household electrical
appliances or external sensors are connected.

## Main Features

- Appliance power calculation
- Selectable available power limit
- Overload detection
- Priority-based power allocation
- Automatic load shedding
- Automatic delayed load restoration
- Estimated energy accumulation
- Power and energy display
- Input synchronization and debouncing
- System reset

## Appliance Ratings

| Bit | Appliance | Power | Priority |
|---|---|---|---|
| 0 | Light | 100 W | Highest |
| 1 | Refrigerator | 200 W | Second |
| 2 | Television | 300 W | Third |
| 3 | Heater | 500 W | Lowest |

Maximum requested power: 1100 W.

The appliance ratings are predefined demonstration values.

## Available Power Limits

| SW5 | SW4 | Available Power |
|---|---|---|
| 0 | 0 | 300 W |
| 0 | 1 | 600 W |
| 1 | 0 | 900 W |
| 1 | 1 | 1200 W |

## FPGA Controls

| Component | Function |
|---|---|
| SW0 | Light request |
| SW1 | Refrigerator request |
| SW2 | Television request |
| SW3 | Heater request |
| SW4-SW5 | Power limit selection |
| SW6 | Power or energy display selection |
| LED0-LED3 | Active appliances |
| LED4 | Overload indicator |
| LED5 | Restoration indicator |
| BTNC | System reset |
| Seven-segment display | Power or energy |
| Clock | 100 MHz |

SW6 = 0 displays actual supplied power in watts.

SW6 = 1 displays estimated accumulated energy in watt-seconds.

## Development Tools

- Visual Studio Code
- Icarus Verilog
- VVP
- GTKWave
- Git and GitHub
- AMD Vivado for final FPGA implementation

Vivado is used for XSim simulation, synthesis,
implementation, timing verification, bitstream generation and FPGA programming.

## Repository Structure

- rtl/ - Synthesizable Verilog modules
- testbench/ - Simulation and verification modules
- constraints/ - FPGA pin constraints
- docs/ - Project documentation
- build/ - Local generated simulation files

## Team Responsibilities

| Member | Responsibility |
|---|---|
| Member 1 | Architecture, power calculation, allocation, overload and core verification |
| Member 2 | Load controller FSM and delayed restoration |
| Member 3 | Input filtering, timing and energy accumulation |
| Member 4 | Display, top-level integration and FPGA implementation |

## Core Logic Verification

The core logic is tested using a self-checking testbench
covering all sixteen appliance request combinations
under all four available power limits.

Total combinations: 16 x 4 = 64.

Run the following commands from the repository root:

    mkdir -p build
    iverilog -g2012 -Wall -s tb_power_logic -o build/tb_power_logic.vvp rtl/power_calc.v rtl/power_logic.v testbench/tb_power_logic.v
    vvp build/tb_power_logic.vvp

View the waveform:

    gtkwave build/power_logic.vcd

### Verified Results

Test date: 2026-12-02

- Simulator: Icarus Verilog 12.0
- Total test cases: 64
- Passed: 64
- Failed: 0
- Core implementation commit: fad2239

All seven testbenches have been verified using Icarus Verilog and Vivado XSim. Each simulator completed 4,810 passing checks with zero failures.

Vivado synthesis, implementation, 100 MHz timing closure, bitstream generation and physical FPGA programming have been completed successfully. Physical functionality testing has been completed according to the project team's confirmation.

## Documentation

- [System Architecture](docs/architecture.md)
- [Shared Module Interfaces](docs/module_interfaces.md)
- [Load Controller](docs/member2_controller.md)
- [Energy and Timing](docs/member3_energy_timing.md)
- [System Integration](docs/member4_integration.md)
- [Hardware Demonstration Guide](docs/hardware_demo.md)

## Project Status

- [x] Repository foundation
- [x] Power calculation
- [x] Power limit selection
- [x] Priority-based allocation
- [x] Overload detection
- [x] Exhaustive core simulation
- [x] Load controller
- [x] Input filtering and timing
- [x] Energy meter
- [x] Seven-segment display
- [x] Top-level integration
- [x] Complete system simulation
- [x] FPGA synthesis and implementation
- [x] Physical hardware testing (team-confirmed)
- [ ] Final project report


## Final FPGA Implementation Results

Verification date: 2026-12-08

| Metric | Result |
|---|---|
| FPGA board | Digilent Nexys A7-100T |
| Target device | xc7a100tcsg324-1 |
| Vivado version | 2026.2 |
| Operating frequency | 100 MHz |
| Clock period | 10 ns |
| Icarus Verilog checks | 4810 passed, 0 failed |
| Vivado XSim checks | 4810 passed, 0 failed |
| Physical pin mappings | 31/31 verified |
| Original setup slack | -10.776 ns |
| Final setup slack | +0.953 ns |
| Timing improvement | 11.729 ns |
| Final hold slack | +0.122 ns |
| Total negative setup slack | 0 ns |
| Total negative hold slack | 0 ns |
| LUT utilization | 219 / 63400 |
| Flip-flop utilization | 308 / 126800 |
| Final DRC violations | 0 |
| Bitstream generation | Successful |
| JTAG programming | Successful |
| Physical functionality | Team-confirmed |

The simulation check totals include repeated safety assertions.
They do not represent 4810 independent test scenarios.

## Timing Optimization

The original seven-segment display used a combinational
binary-to-BCD conversion circuit that created a long
critical timing path.

The optimized implementation uses sequential double-dabble
conversion with registered intermediate results.

The completed display value is published at the display
frame boundary to maintain consistent digit presentation.

This optimization achieved timing closure at 100 MHz
without changing the external module interface.

## Hardware Configuration

- Configuration voltage: 3.3 V
- CFGBVS: VCCO
- Switch debounce duration: 10 ms
- Load restoration delay: 2 seconds
- Energy accumulation interval: 1 second
- Seven-segment digit scan interval: 1 ms

## Build and Implementation (Windows PowerShell)

Run from the repository root.

```powershell
$Vivado = "D:\AMD_FPGA\2026.2\Vivado\bin\vivado.bat"

New-Item -ItemType Directory -Force build/vivado | Out-Null

& $Vivado -mode batch -source scripts/verify_fpga.tcl
```

Adjust the Vivado installation path for the local computer.

Inspect the generated timing, utilization, methodology
and DRC reports before generating a bitstream.

## Project Limitations

- Appliances are represented using switches and LEDs.
- Power ratings are predefined demonstration values.
- Energy consumption is estimated rather than measured.
- No external electrical appliances or sensors are connected.
- JTAG programming is volatile and must be repeated after power loss.
- Physical functionality results are based on team confirmation.


## Complete FPGA Deployment

Run the following commands in Windows PowerShell from
the repository root. Adjust the Vivado installation
path for your computer.

```powershell
$Vivado = "D:\AMD_FPGA\2026.2\Vivado\bin\vivado.bat"

# Step 1: Synthesis and implementation
& $Vivado -mode batch -source scripts/verify_fpga.tcl

# Step 2: Generate the verified bitstream
& $Vivado -mode batch -source scripts/generate_bitstream.tcl

# Step 3: Program the connected Nexys A7-100T
& $Vivado -mode batch -source scripts/program_fpga.tcl
```

Check the exit code and verification reports after each
stage before proceeding to the next stage.

The final bitstream is generated at:

    build/final_bitstream/smart_home_energy.bit

Generated files are excluded from Git. Each developer
can reproduce them using the supplied Tcl scripts.

