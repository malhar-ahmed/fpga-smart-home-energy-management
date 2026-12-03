# Member 4 — Seven-Segment Display, Pin Constraints, and FPGA Integration

## 1. Project Overview

The **FPGA-Based Smart Home Energy & Load Management System** (EC5202 – Digital Systems Design with HDL, University of Ruhuna) manages four simulated household appliances on a **Digilent Nexys A7-100T** (Artix-7) FPGA board using onboard slide switches, push buttons, LEDs, and the eight-digit seven-segment display.

- **Appliances and Priorities:**
  - Bit 0: Light — `100 W` (Highest priority)
  - Bit 1: Refrigerator — `200 W` (Second priority)
  - Bit 2: Television — `300 W` (Third priority)
  - Bit 3: Heater — `500 W` (Lowest priority)
- **Available Power Limits (`SW5:SW4`):** `300 W` (`00`), `600 W` (`01`), `900 W` (`10`), `1200 W` (`11`).

## 2. Member 4 Responsibilities

1. Eight-digit seven-segment display driver (`rtl/seven_segment.v`).
2. Synthesizable binary-to-decimal conversion (double-dabble).
3. Self-checking display verification (`testbench/tb_seven_segment.v`).
4. Power and energy display selection (`SW6`).
5. Top-level Verilog integration of all four members' modules (`rtl/top.v`).
6. LED indicator mapping (`LED0`–`LED5`).
7. Digilent Nexys A7-100T FPGA pin and clock constraints (`constraints/nexys_a7.xdc`).
8. Complete system verification (`testbench/tb_top.v`).
9. Hardware demonstration guide (`docs/hardware_demo.md`) and integration documentation (`docs/member4_integration.md`).

## 3. Implementation Status & Files

> [!IMPORTANT]
> **Integration Dependency Status:** As of the latest repository check (`origin/main` at `cb386a2`), Member 2's `rtl/load_controller.v` and `testbench/tb_load_controller.v` have **not** yet been merged into `main`. All independent Member 4 modules, constraints, display tests, and documentation are complete and verified. Top-level integration (`rtl/top.v`) and full-system simulation (`testbench/tb_top.v`) are **blocked/pending** until `rtl/load_controller.v` is available on `main`.

| File | Purpose | Status |
|---|---|---|
| `rtl/seven_segment.v` | 8-digit multiplexed seven-segment driver with double-dabble BCD conversion | **Completed** |
| `testbench/tb_seven_segment.v` | Self-checking testbench covering `SCAN_CYCLES=4` and `SCAN_CYCLES=1` | **Completed (24/24 passed)** |
| `constraints/nexys_a7.xdc` | Official Nexys A7-100T pin and 100 MHz clock constraints (31 I/Os) | **Completed (script-validated; Vivado check pending)** |
| `docs/member4_integration.md` | Member 4 technical documentation and test summary | **Completed (integration results pending)** |
| `docs/hardware_demo.md` | Vivado laboratory setup and Nexys A7-100T demonstration guide | **Completed (lab checks pending)** |
| `rtl/top.v` | Top-level integration module | **Blocked — waiting for `rtl/load_controller.v`** |
| `testbench/tb_top.v` | Full-system integration testbench | **Blocked — waiting for `rtl/load_controller.v`** |

---

## 4. Seven-Segment Display Architecture (`rtl/seven_segment.v`)

### Module Interface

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

- **Input Range & Overflow Decision:** The `value` port is 27 bits wide (unsigned `0` to `134,217,727`). Because the eight-digit display supports `0` to `99,999,999`, `seven_segment` clamps any input above `27'd99_999_999` to `99,999,999`. This matches `energy_meter.v`'s saturation convention and prevents invalid BCD nibbles or wrap-around.
- **Leading Zeros:** All eight digits are always driven, displaying leading zeros (e.g., `0` -> `00000000`, `100` -> `00000100`, `1250` -> `00001250`).

### Binary-to-Decimal Conversion (Double-Dabble Algorithm)

To convert the 27-bit unsigned binary `clamped_value` into eight 4-bit decimal (BCD) digits without division or modulo hardware, `seven_segment.v` uses the synthesizable **double-dabble (shift-and-add-3)** algorithm:

1. Initialize a 32-bit BCD register (`bcd_digits[31:0]`, holding eight 4-bit digits) to `0`.
2. Repeat 27 times (from MSB `bit_idx = 26` down to LSB `bit_idx = 0`):
   - Check each of the 8 BCD nibbles (`digit_idx = 0..7`). If any nibble is `>= 5`, add `3` to that nibble (so that multiplying by 2 on the upcoming left-shift produces the proper base-10 carry into the next digit).
   - Shift `bcd_digits` left by 1 bit and shift in `clamped_value[bit_idx]` at the LSB.
3. After 27 iterations, `bcd_digits[3:0]` holds the ones digit (rightmost, `AN0`) and `bcd_digits[31:28]` holds the ten-millions digit (leftmost, `AN7`).

### Active-Low Signal Operation

On the Nexys A7-100T, both digit anodes (`an[7:0]`) and segment cathodes (`seg[6:0]`, `dp`) are **active-low** (`0` = ON, `1` = OFF):

- **Segment mapping:** `seg[0]=a`, `seg[1]=b`, `seg[2]=c`, `seg[3]=d`, `seg[4]=e`, `seg[5]=f`, `seg[6]=g`.
- **Decimal point:** Unused and permanently disabled via `assign dp = 1'b1;`.
- **Reset behavior:** When `reset` is asserted (`1`), `scan_count` and `digit_index` clear to `0`, and all anodes and segments are driven high (`an = 8'b1111_1111`, `seg = 7'b111_1111`) to blank the display cleanly.

### Display Multiplexing & Scan Timing Calculations

Only one digit is enabled at a time, cycling `AN0` -> `AN1` -> ... -> `AN7` -> `AN0` using the main 100 MHz clock (no derived clocks are generated):

- **Clock frequency:** `100 MHz` (`T_clk = 10 ns`)
- **Default `SCAN_CYCLES`:** `100,000` cycles per digit
- **Time per digit:** `100,000 * 10 ns = 1.0 ms`
- **Full 8-digit scan period:** `8 * 1.0 ms = 8.0 ms`
- **Display refresh rate:** `1 / 8.0 ms = 125 Hz` (flicker-free to the human eye)
- **Simulation support:** `COUNT_BITS = (SCAN_CYCLES > 1) ? $clog2(SCAN_CYCLES) : 1` and `LAST_SCAN_COUNT = SCAN_CYCLES - 1`, ensuring safe operation down to `SCAN_CYCLES = 1` (1 clock cycle per digit).

---

## 5. Planned Top-Level Integration Architecture (`rtl/top.v` — Pending Member 2)

> [!NOTE]
> The design below documents the agreed architecture from `docs/architecture.md` and `docs/module_interfaces.md`. Implementation in `rtl/top.v` awaits `rtl/load_controller.v` on `main`.

### Agreed Public Interface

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

### Signal Flow and Module Connections

1. **`input_filter` (Member 3):** Synchronizes `btnC` -> `reset` (2-FF synchronizer) and synchronizes/debounces `sw[6:0]` -> `switches_clean[6:0]` (`DEBOUNCE_CYCLES` forwarded). Distributes `reset` to all sequential modules.
2. **`power_logic` (Member 1):** Takes `switches_clean[3:0]` (`requests`) and `switches_clean[5:4]` (`limit_sel`), producing `allowed[3:0]` and `overload`.
3. **`load_controller` (Member 2 — Pending):** Takes `clk`, `reset`, `switches_clean[3:0]`, `allowed[3:0]`, and `overload` (`RESTORE_CYCLES` forwarded), producing `active[3:0]` and `restoring`.
4. **Actual Supplied Power (`power_calc` — Member 1):** A separate `power_calc` instance takes `loads = active[3:0]` (never `requests` or `allowed`) and outputs `supplied_watts[10:0]`. This guarantees that during delayed restoration, both the display and energy meter reflect only appliances that are actually powered on.
5. **`clock_enable` (Member 3):** Generates single-cycle `tick_1s` every `CLK_HZ` cycles.
6. **`energy_meter` (Member 3):** Accumulates `supplied_watts` on each `tick_1s` into `energy_ws[26:0]` (saturating at `99,999,999 Ws`).
7. **Power / Energy Display Selection (`SW6`):**
   ```verilog
   assign display_value = switches_clean[6] ? energy_ws : {16'b0, supplied_watts};
   ```
8. **`seven_segment` (Member 4):** Displays `display_value[26:0]` on `seg[6:0]`, `an[7:0]`, `dp` (`SCAN_CYCLES` forwarded).
9. **LED Mapping:**
   - `led[3:0] = active[3:0]` (actual active appliances)
   - `led[4]   = overload` (requested power > selected limit)
   - `led[5]   = restoring` (delayed restoration in progress)

---

## 6. FPGA Pin Constraints Verification (`constraints/nexys_a7.xdc`)

- **Target Board:** Digilent Nexys A7-100T (`XC7A100T-1CSG324C`)
- **Official Source:** `Digilent/digilent-xdc` — `Nexys-A7-100T-Master.xdc`
- **Clock Constraint:** `PACKAGE_PIN E3`, `IOSTANDARD LVCMOS33`, `create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports { clk }];`
- **Total Mapped I/O Pins:** `31` (`clk`: 1, `sw[6:0]`: 7, `btnC`: 1, `led[5:0]`: 6, `seg[6:0]`: 7, `an[7:0]`: 8, `dp`: 1).
- **Local Script Validation:** Verified 31 unique `PACKAGE_PIN` values, 31 unique exact case-sensitive port names matching the agreed `top` interface, `LVCMOS33` I/O standard on all pins, and 1 clock constraint.
- **Vivado Verification:** Pending laboratory Vivado run.

---

## 7. Simulation Commands and Actual Results

### PowerShell Simulation Commands

```powershell
New-Item -ItemType Directory -Force build | Out-Null

# Member 1
iverilog -g2012 -Wall -s tb_power_logic -o build/tb_power_logic.vvp rtl/power_calc.v rtl/power_logic.v testbench/tb_power_logic.v
vvp build/tb_power_logic.vvp

# Member 3
iverilog -g2012 -Wall -s tb_input_filter -o build/tb_input_filter.vvp rtl/input_filter.v testbench/tb_input_filter.v
vvp build/tb_input_filter.vvp

iverilog -g2012 -Wall -s tb_clock_enable -o build/tb_clock_enable.vvp rtl/clock_enable.v testbench/tb_clock_enable.v
vvp build/tb_clock_enable.vvp

iverilog -g2012 -Wall -s tb_energy_meter -o build/tb_energy_meter.vvp rtl/energy_meter.v testbench/tb_energy_meter.v
vvp build/tb_energy_meter.vvp

# Member 4
iverilog -g2012 -Wall -s tb_seven_segment -o build/tb_seven_segment.vvp rtl/seven_segment.v testbench/tb_seven_segment.v
vvp build/tb_seven_segment.vvp
```

### Actual Observed Test Results (Icarus Verilog 12.0)

| Testbench | Owner | Passed | Failed | Status |
|---|---|---:|---:|---|
| `tb_power_logic` | Member 1 | 64 | 0 | **PASS** |
| `tb_input_filter` | Member 3 | 18 | 0 | **PASS** |
| `tb_clock_enable` | Member 3 | 116 | 0 | **PASS** |
| `tb_energy_meter` | Member 3 | 13 | 0 | **PASS** |
| `tb_seven_segment` | Member 4 | 24 | 0 | **PASS** |
| `tb_load_controller` | Member 2 | — | — | **Not Available (missing on `main`)** |
| `tb_top` | Member 4 | — | — | **Blocked (waiting for `load_controller.v`)** |

### Waveform Verification Status

- `build/seven_segment.vcd` was generated by `vvp build/tb_seven_segment.vvp` (`77,927` bytes) and programmatically inspected (`71` `$var` declarations, `1,521` timestamps from `#0` to `#5110000`).
- Interactive GTKWave GUI inspection has not been performed in this headless session and remains available locally via `gtkwave build/seven_segment.vcd`.

---

## 8. Known Limitations & Remaining Dependencies

1. **Blocked Integration Dependency:** `rtl/load_controller.v` and `testbench/tb_load_controller.v` are not yet present on `origin/main`. Once merged by Member 2, Member 4 must merge `main`, implement `rtl/top.v` and `testbench/tb_top.v`, run full-system simulation, and update this document.
2. **Combinational Double-Dabble Timing:** The 27-stage combinational double-dabble loop is clean and has zero pipeline latency (required for `SCAN_CYCLES = 1` tests), but Vivado static timing analysis at 100 MHz (`10 ns`) must confirm whether setup slack is met on Artix-7 or if a mid-loop pipeline register should be added.
3. **Reset Button Debouncing:** Per `docs/member3_energy_timing.md`, `btnC` uses a two-flip-flop synchronizer without debounce filtering, so mechanical button bounce can produce multiple reset edges; `sw[6:0]` uses full debounce filtering.
4. **Hardware Verification Pending:** Vivado synthesis, implementation, timing closure, DRC checks, bitstream generation, and physical testing on the Nexys A7-100T must be performed in the university laboratory.
