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

Vivado is required only for final synthesis,
implementation, timing verification and FPGA programming.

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

All seven testbenches have been completed, with 1,050 documented passing checks and zero failures.

Vivado synthesis, implementation, timing closure, bitstream generation and physical FPGA testing remain pending.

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
- [ ] FPGA synthesis and implementation
- [ ] Physical hardware demonstration
- [ ] Final project report

