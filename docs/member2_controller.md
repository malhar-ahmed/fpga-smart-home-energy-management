# Member 2 Load Controller

The load controller drives appliance LEDs 0–3 and restoration LED 5. It reads the switch request mask and the safe allocation from Member 1's `power_logic`. Its `active` output records which appliances are actually on. In the integrated system, a separate `power_calc` uses `active` to calculate the supplied power for the display and energy meter. The shared signal definitions are in [Module Interfaces](module_interfaces.md).

## What happens at each clock edge

Each appliance uses one bit. From right to left the bits represent the light, refrigerator, television and heater. For example, `active = 0011` means the light and refrigerator are on.

1. `permitted` is the bitwise AND of `requests` and `allowed`. An active appliance switches off on the next rising edge if either input bit goes low. A permitted appliance with no shedding history can switch on at that edge.
2. `shed` remembers appliances that were active, lost permission and are still requested. A load that has never run can start as soon as it is allowed. Clearing an appliance's request clears its shedding history. Turning the request back on later starts a new request.
3. `candidates` is the intersection of `shed` and `permitted`. These are the previously shed appliances eligible to start a delay. `pending` holds the candidate group being timed.

Both `active` and the state are clocked with nonblocking assignments (`<=`). This lets the shedding logic read the previous `active` value on the same edge that the appliance is switched off. After each processing edge, `active` is a subset of both sampled input masks.

## Supervisory FSM

| State | `restoring` | What happens |
|---|---:|---|
| `IDLE` | 0 | No delay is running. A nonempty candidate group starts the timer and enters `WAIT_RESTORE`. |
| `WAIT_RESTORE` | 1 | The timer advances while the same group stays eligible. An empty group cancels the wait and returns to `IDLE`. A different nonempty group starts a fresh delay. At the deadline, the unchanged group restores and the FSM returns to `IDLE`. |

The two states track whether a restoration timer is running. The appliance masks track which loads are on, shed or pending. This gives the FSM a Moore-style status output, since `restoring` depends only on the registered state. The controller uses one timer for the eligible group. A change to that group discards its elapsed time, even on the old deadline edge. Changes that leave the group identical preserve elapsed time. Normal starts and shutdowns keep working while the timer runs.

The `overload` port follows the shared interface. The allocator asserts overload when total requested power exceeds capacity. The controller uses the allocator's `allowed` mask to decide which appliances can run. With all four requests on, raising capacity from 300 W to 600 W permits the TV to return after the delay. The heater remains off and overload stays high because the requests still total 1100 W.

## Restoration timing and reset

At 100 MHz the period is 10 ns, so two seconds is `2 s × 100,000,000 cycles/s = 200,000,000 cycles`. The default uses a 28-bit counter. `RESTORE_CYCLES` accepts positive values, including a one-cycle setting.

The edge that first samples an eligible group starts the timer at zero. Each subsequent edge represents one completed clock period. On the edge where the old counter equals `RESTORE_CYCLES - 1`, one final clock period has elapsed, so the unchanged group is restored. With the simulation value of five, the group stays off on the detection edge and through the next four edges, then turns on at the fifth subsequent edge.

An asserted high `reset` clears all active and shed bits, the pending group and the counter at the next rising edge. The FSM returns to `IDLE` and drops `restoring`. On the first processing edge after reset, currently permitted requests can start immediately.

## Run the self-checking testbench

Run from the repository root in Git Bash:

```bash
mkdir -p build
iverilog -g2012 -Wall -s tb_load_controller -o build/tb_load_controller.vvp \
  rtl/power_calc.v rtl/power_logic.v rtl/load_controller.v testbench/tb_load_controller.v
vvp build/tb_load_controller.vvp
gtkwave build/load_controller.vcd
```

If `gtkwave` reports a Tcl startup error with the local Icarus installation, use `/c/iverilog/gtkwave/bin/gtkwave.exe build/load_controller.vcd` in Git Bash. In GTKWave, add `clk`, `reset`, `limit_watts`, `requests`, `allowed`, `overload`, `active` and `restoring`. Expand `dut` to see `shed`, `pending` and `elapsed`, then use **Zoom Fit**.

The bench uses the existing allocator and power calculator. It covers initial reset, immediate single- and multiple-load startup, shedding, exact delay boundaries at five cycles and one cycle, cancellation when eligibility is lost, restart when the group grows or shrinks, request withdrawal and re-request, partial restoration during overload, unrelated request changes during the wait, and reset during a wait. Each clock-edge safety check verifies that both controller instances stay inside their request and allowed masks and that the five-cycle instance stays within the selected wattage. Any failed check exits with a simulation error.

## Verified simulation results

Icarus Verilog 12.0, 2026-12-03.

| Checks | Passed | Failed |
|---|---:|---:|
| Expected controller outputs | 65 | 0 |
| Clock-edge safety and power limit | 61 | 0 |
| Existing allocator regression | 64 | 0 |

The VCD was generated at `build/load_controller.vcd` and inspected in GTKWave 3.3.100. The following values are sampled after the stated rising edge in the five-cycle instance.

| Time | Event | `allowed` | `active` | `restoring` | `overload` |
|---:|---|---|---|---:|---:|
| 45 ns | Capacity falls to 300 W and the TV and heater are shed | `0011` | `0011` | 0 | 1 |
| 55 ns | At 600 W the TV becomes eligible and the timer starts | `0111` | `0011` | 1 | 1 |
| 95 ns | Four full periods have elapsed | `0111` | `0011` | 1 | 1 |
| 105 ns | After five full periods the TV returns | `0111` | `0111` | 0 | 1 |
| 135 ns | Capacity drops again while the heater waits and its timer is cancelled | `0111` | `0111` | 0 | 1 |
| 315 ns | The heater joins the TV on the old deadline and the group restarts timing | `1111` | `0011` | 1 | 0 |
| 365 ns | Both appliances return after the fresh delay | `1111` | `1111` | 0 | 0 |
| 595 ns | Reset clears the outputs and the pending delay | `1111` | `0000` | 0 | 0 |

FPGA synthesis, static timing analysis against the 10 ns clock period, and board verification are part of top-level integration.

## Lecture references

- `course_notes.pdf`, sections 2.4, 6.2, 7.1–7.2 and 8.6, covers testbenches, edge-triggered registers, FSMs and timing.
- `FSM in verilog.pdf`, pp. 5–6, 13 and 18, covers Moore outputs, timing diagrams, registered outputs and parameterized modules.
- `Verilog HDL - 1.pdf`, pp. 5–10, covers continuous assignments, bitwise operators and procedural assignments.
- `Verilog HDL - 2.pdf`, pp. 7–10 and 19–20, covers testbench structure and synthesizable RTL.
- `FPGA-Basics.pdf`, pp. 22 and 25–27, covers FPGA output registers, logic resources and synthesis.
- `Timing Analysis.pdf`, pp. 3–4, covers setup and hold requirements and static timing paths.
