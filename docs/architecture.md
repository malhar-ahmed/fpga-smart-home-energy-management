# System Architecture

## 1. Overview

The system is a modular FPGA-based smart home energy
and load management controller.

All sequential modules use a common 100 MHz clock.
Clock-enable pulses are used instead of unnecessary
derived clocks.

The appliance loads are represented by predefined
power ratings and onboard LEDs.

## 2. System Block Diagram

```mermaid
flowchart TD
    A[Switches and Reset Button] --> B[Input Filter]
    B --> C[Power Logic]
    C --> D[Load Controller]
    C --> O[Overload LED]
    D --> E[Appliance LEDs]
    D --> R[Restoration LED]
    D --> F[Actual Power Calculation]
    F --> G[Energy Meter]
    H[Clock Enable] --> G
    F --> I[Display Selection]
    G --> I
    B --> I
    I --> J[Seven Segment Driver]
    J --> K[FPGA Display]
```

## 3. Input Processing

The input_filter module synchronizes external inputs
and removes unstable switch transitions.

The cleaned switch values are divided into:

- switches_clean[3:0]: Appliance requests
- switches_clean[5:4]: Power limit selection
- switches_clean[6]: Display mode selection

The centre push button provides the reset input.

## 4. Power Calculation

The power_calc module calculates total power using:

- Light: 100 W
- Refrigerator: 200 W
- Television: 300 W
- Heater: 500 W

The output width is 11 bits because the maximum
required value exceeds the 10-bit unsigned range.

## 5. Power Allocation

The power_logic module selects the available power
limit and calculates the requested power.

It checks appliances in descending priority order:

1. Light
2. Refrigerator
3. Television
4. Heater

Initially, the remaining capacity equals the selected
power limit.

Each requested appliance is allocated only if its
rating fits within the remaining capacity.

If an appliance cannot fit, it is skipped and the
next appliance is checked.

The allocated power must never exceed the selected
power limit.

Overload is asserted when requested power is greater
than the selected limit.

## 6. Load Controller

The load_controller module receives the requested
and allowed appliance masks.

It manages the actual active appliance outputs.

An active appliance that is no longer allowed must
be disconnected at the next processing clock edge.

Previously shed appliances must wait for two seconds
of stable eligibility before restoration.

Newly requested appliances may be enabled immediately
when allowed.

Pending restoration must be cancelled or restarted
when relevant request or allocation changes occur.

Partial restoration must be possible even when the
overload indicator remains active.

The active mask must be a subset of the allowed mask
after the controller processes the inputs.

## 7. Actual Supplied Power

A separate instance of power_calc calculates the
power represented by active appliances.

Requested power, allowed power and supplied power
are different values.

The power display and energy meter must use supplied
power calculated from the active appliance mask.

## 8. Timing

The hardware clock frequency is 100 MHz.

Clock period: 10 ns.

| Function | Duration | Clock Cycles |
|---|---|---|
| Switch debounce | 10 ms | 1000000 |
| Load restoration | 2 s | 200000000 |
| Energy sampling | 1 s | 100000000 |
| Display scan per digit | 1 ms | 100000 |

Timing parameters may be reduced during simulation.

## 9. Energy Accumulation

Estimated energy is calculated using:

Energy (Ws) = Energy (Ws) + Supplied Power (W) x 1 s

The energy meter adds supplied power once per
one-second clock-enable pulse.

The energy register is 27 bits wide and saturates
at 99999999 Ws.

This is an estimate using predefined appliance
ratings and periodic sampling, not a measurement
of real electrical consumption.

## 10. Display System

The display mode is selected using SW6.

- Mode 0: Actual supplied power in watts
- Mode 1: Estimated accumulated energy in watt-seconds

The seven-segment driver displays eight decimal
digits with leading zeros.

The segment and digit-enable outputs are active-low.

The decimal point remains disabled.

## 11. Reset

The centre push button is synchronized before
being distributed to the downstream modules.

Downstream sequential modules use active-high
synchronous reset.

Reset clears the controller state, active appliance
registers, restoration timer, energy register and
timing counters.

## 12. Implementation Scope

The project uses only onboard FPGA resources.

The exact Nexys A7 FPGA variant must be confirmed
before final Vivado implementation.

Functional simulation does not replace synthesis,
static timing analysis or physical hardware testing.

