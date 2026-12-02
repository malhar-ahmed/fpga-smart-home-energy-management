# Shared Module Interfaces

This document is the single source of truth for
the interfaces between project modules.

All members must preserve the module names,
port names, signal widths and parameter names.

Any proposed interface change must be coordinated
with the other members.

## 1. Common Specifications

- Clock: 100 MHz
- Clock period: 10 ns
- Downstream reset: Active-high synchronous
- Appliance masks: 4 bits
- Power values: 11 bits
- Power limit selection: 2 bits
- Energy values: 27 bits
- Energy unit: Watt-seconds
- Maximum energy: 99999999 Ws

## 2. Appliance Mapping

| Bit | Appliance | Power | Priority |
|---|---|---|---|
| 0 | Light | 100 W | Highest |
| 1 | Refrigerator | 200 W | Second |
| 2 | Television | 300 W | Third |
| 3 | Heater | 500 W | Lowest |

A bit value of 1 represents a requested,
allowed or active appliance, depending on the signal.

## 3. Power Limit Mapping

| limit_sel | Power Limit |
|---|---|
| 00 | 300 W |
| 01 | 600 W |
| 10 | 900 W |
| 11 | 1200 W |

## 4. power_calc - Member 1

File: rtl/power_calc.v

```verilog
module power_calc (
    input wire [3:0] loads,
    output wire [10:0] watts
);
```

Combinational module.

Calculates the total power of appliances represented
by the loads input.

Used for both requested power and actual supplied power.

## 5. power_logic - Member 1

File: rtl/power_logic.v

```verilog
module power_logic (
    input wire [3:0] requests,
    input wire [1:0] limit_sel,
    output wire [10:0] requested_watts,
    output reg [10:0] limit_watts,
    output reg [3:0] allowed,
    output reg [10:0] allowed_watts,
    output wire overload
);
```

Combinational module.

- requests: Requested appliance mask
- limit_sel: Available power selection
- requested_watts: Total requested power
- limit_watts: Selected power limit
- allowed: Priority-based allowed appliance mask
- allowed_watts: Total allowed appliance power
- overload: Requested power exceeds available limit

An appliance that cannot fit must be skipped while
remaining appliances are considered.

Allowed power must never exceed the selected limit.

## 6. load_controller - Member 2

File: rtl/load_controller.v

```verilog
module load_controller #(
    parameter RESTORE_CYCLES = 200_000_000
)(
    input wire clk,
    input wire reset,
    input wire [3:0] requests,
    input wire [3:0] allowed,
    input wire overload,
    output reg [3:0] active,
    output wire restoring
);
```

Sequential module with a supervisory FSM.

- active: Actual enabled appliances
- restoring: Delayed restoration in progress

Requirements:

- Disable disallowed appliances at the next
  applicable clock edge.
- Enable newly requested appliances immediately
  at a processing edge when allowed.
- Remember requested appliances that were shed.
- Restore previously shed appliances only after
  the required stable restoration delay.
- Cancel or restart pending restoration when
  relevant requests or allocations change.
- Support partial restoration while overload
  remains asserted.
- Do not use overload alone as a restoration gate.
- Clear state and timers on reset.

After each processing edge, the active mask must
be a subset of the sampled allowed mask.

RESTORE_CYCLES defaults to 200000000 for two seconds
at 100 MHz.

Use a smaller positive value during simulation.

## 7. input_filter - Member 3

File: rtl/input_filter.v

```verilog
module input_filter #(
    parameter DEBOUNCE_CYCLES = 1_000_000
)(
    input wire clk,
    input wire reset_btn,
    input wire [6:0] switches_raw,
    output wire reset,
    output reg [6:0] switches_clean
);
```

Use two-flip-flop synchronizers and a stability counter.

Synchronize the centre reset button independently.

The reset generation logic must not depend on its
own uninitialized reset output.

Accept switch changes after the configured stability
period.

DEBOUNCE_CYCLES defaults to 1000000 for 10 ms.

## 8. clock_enable - Member 3

File: rtl/clock_enable.v

```verilog
module clock_enable #(
    parameter CLK_HZ = 100_000_000
)(
    input wire clk,
    input wire reset,
    output reg tick_1s
);
```

Generate a one-clock-cycle-wide enable pulse
once every CLK_HZ clock cycles.

The pulse must not be used as a separate clock.

The timing counter resets when reset is asserted.

## 9. energy_meter - Member 3

File: rtl/energy_meter.v

```verilog
module energy_meter (
    input wire clk,
    input wire reset,
    input wire tick_1s,
    input wire [10:0] supplied_watts,
    output reg [26:0] energy_ws
);
```

Add supplied_watts to energy_ws once per tick_1s.

Use the actual supplied power, not requested power
or allowed power.

Saturate energy_ws at 99999999 instead of allowing
it to wrap around.

Reset clears the energy value.

## 10. seven_segment - Member 4

File: rtl/seven_segment.v

```verilog
module seven_segment #(
    parameter SCAN_CYCLES = 100_000
)(
    input wire clk,
    input wire reset,
    input wire [26:0] value,
    output reg [6:0] seg,
    output reg [7:0] an,
    output wire dp
);
```

Display eight decimal digits with leading zeros.

Segment outputs and digit enables are active-low.

Segment mapping:

- seg[0] = a
- seg[1] = b
- seg[2] = c
- seg[3] = d
- seg[4] = e
- seg[5] = f
- seg[6] = g

AN0 is the rightmost digit.

Disable the decimal point by setting dp to 1.

SCAN_CYCLES defaults to 100000 for approximately
one millisecond per digit at 100 MHz.

## 11. top - Member 4

File: rtl/top.v

```verilog
module top #(
    parameter CLK_HZ = 100_000_000,
    parameter DEBOUNCE_CYCLES = 1_000_000,
    parameter RESTORE_CYCLES = 200_000_000,
    parameter SCAN_CYCLES = 100_000
)(
    input wire clk,
    input wire [6:0] sw,
    input wire btnC,
    output wire [5:0] led,
    output wire [6:0] seg,
    output wire [7:0] an,
    output wire dp
);
```

Connect all modules using named port connections.

Forward timing parameters to the relevant modules.

## 12. Top-Level Signal Connections

| Source | Destination |
|---|---|
| sw | input_filter.switches_raw |
| btnC | input_filter.reset_btn |
| switches_clean[3:0] | power_logic.requests |
| switches_clean[3:0] | load_controller.requests |
| switches_clean[5:4] | power_logic.limit_sel |
| power_logic.allowed | load_controller.allowed |
| power_logic.overload | load_controller.overload |
| power_logic.overload | led[4] |
| load_controller.active | led[3:0] |
| load_controller.active | Actual power_calc.loads |
| load_controller.restoring | led[5] |
| Actual power_calc.watts | energy_meter.supplied_watts |
| clock_enable.tick_1s | energy_meter.tick_1s |
| Selected display value | seven_segment.value |
| seven_segment.seg | seg |
| seven_segment.an | an |
| seven_segment.dp | dp |

The synchronized reset is connected to all
downstream sequential modules.

The display selection is:

- switches_clean[6] = 0: Zero-extended supplied power
- switches_clean[6] = 1: Accumulated energy

## 13. Verification Rules

Every member must provide self-checking testbenches
for their assigned modules.

Use reduced timing parameters for simulation.

Verify reset behaviour and important boundary cases.

Do not claim hardware verification until the design
has been synthesized, implemented and tested on
the physical FPGA.

