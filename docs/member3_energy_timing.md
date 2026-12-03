# Member 3 — Input filtering, timing and energy

## Input filter

Board switches can change between clock edges. Each switch passes through
two flip-flops before the logic uses it. This gives the first flip-flop
another clock period to settle if the switch changes close to a clock edge.
The `ASYNC_REG` attribute identifies the synchronizer stages to Vivado.

A mechanical switch can change several times during a single operation.
The filter counts consecutive samples of the same seven-bit candidate.
A different candidate restarts the count. A return to the current clean
value cancels the pending change. The fifth sample is accepted in the
testbench. In hardware, 1,000,000 cycles at 100 MHz give 10 ms of debounce.
All seven bits update together. Bits 3:0 carry appliance requests, bits
5:4 select the power limit, and bit 6 selects the display mode.

The center button has its own two-flip-flop synchronizer. Vivado maps
the declaration initializers to the Artix-7 flip-flop startup values.
Both reset stages start high, so the downstream registers get a
synchronous reset at startup even with the button released. After
startup, a button change takes two sampled edges to reach the
synchronized reset output. Downstream registers act on that output at
the following edge. The button is synchronized only, so mechanical
bounce can cause additional reset transitions.

## Clock enable

At 100 MHz, one cycle takes 10 ns and 100,000,000 cycles take one
second. The counter starts at zero and raises the registered enable for
one clock cycle when it reaches `CLK_HZ - 1`. The counter then starts
again. With `CLK_HZ = 1`, every active clock edge is enabled. Reset
clears both the count and the enable. The energy meter samples the
enable on the next rising edge of the common clock.

## Estimated energy

One watt supplied for one second adds one watt-second (Ws). On each
tick, the meter adds the sampled supplied watts to its 27-bit total.
Connect `supplied_watts` to the `power_calc` instance that uses the
load controller's active appliance mask. Changes in power between
samples are reflected when the next sample is taken.

The addition uses 28 bits so the cap comparison sees the full sum.
Any sum at or above 99,999,999 Ws is stored as 99,999,999 Ws. Reset
clears the total even when a tick is present.

## Simulation

Run these commands in Git Bash from the repository root.

```bash
mkdir -p build
for module in input_filter clock_enable energy_meter; do
    iverilog -g2012 -Wall -s "tb_$module" -o "build/tb_$module.vvp" \
        "rtl/$module.v" "testbench/tb_$module.v" || break
    vvp "build/tb_$module.vvp" || break
done
```

Each testbench prints its passed and failed check counts and exits with
an error if any check fails.

| Testbench | Coverage | Waveform |
|---|---|---|
| Input filter | Startup reset, button latency, short transitions, bouncing, multi-bit updates, and debounce after reset | `build/input_filter.vcd` |
| Clock enable | Reset, pulse width, repeated intervals, restart mid-period, and divisors 10, 2 and 1 | `build/clock_enable.vcd` |
| Energy meter | Tick gating, different wattages, reset priority, saturation via normal inputs, and recovery after reset | `build/energy_meter.vcd` |

### Results

Icarus Verilog 12.0 ran these simulations on 2026-12-03.

| Testbench | Passed | Failed |
|---|---:|---:|
| Input filter | 18 | 0 |
| Clock enable | 116 | 0 |
| Energy meter | 13 | 0 |
| Existing power logic | 64 | 0 |

GTKWave's command-line utilities read all three Member 3 waveform
files. The traces show that the filter rejected intermediate switch
values, the divisor-10 enable stayed high for 10 ns on each pulse,
and the meter clamped at 99,999,999 Ws before clearing to zero on
reset. The testbenches use reduced timing parameters.
