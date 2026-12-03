# Nexys A7-100T Hardware Demonstration Guide

> [!IMPORTANT]
> **Current Verification Status:** Complete RTL integration (`rtl/top.v`) and all seven self-checking simulations—including `tb_load_controller` and full-system `tb_top`—have **passed** in Icarus Verilog 12.0, and all 31 pin assignments in `constraints/nexys_a7.xdc` have been independently verified against the official Digilent `Nexys-A7-100T-Master.xdc`. Vivado synthesis, implementation, `100 MHz` timing closure, DRC checks, bitstream generation, and physical FPGA testing must be performed in the university laboratory and remain **Pending** below.

---

## A. Hardware Platform & Control Mapping

- **FPGA Board:** Digilent Nexys A7-100T
- **FPGA Device:** AMD/Xilinx Artix-7 (`XC7A100T-1CSG324C`, Vivado part `xc7a100tcsg324-1`)
- **System Clock:** `100 MHz` onboard oscillator (`PACKAGE_PIN E3`, `10.00 ns` period)
- **Inputs:**
  - Slide switches `SW0`–`SW6` (7 switches, `LVCMOS33`)
  - Center push button `BTNC` (`PACKAGE_PIN N17`, active-high reset)
- **Outputs:**
  - User LEDs `LED0`–`LED5` (6 LEDs, `LVCMOS33`)
  - Eight-digit common-anode seven-segment display (`seg[6:0]`, `dp`, `an[7:0]`, active-low)

### Physical Control Mapping

| Board Control | Verilog Port | Pin | Function |
|---|---|---|---|
| `SW0` | `sw[0]` | `J15` | Light request (`100 W`, Priority 1 — Highest) |
| `SW1` | `sw[1]` | `L16` | Refrigerator request (`200 W`, Priority 2) |
| `SW2` | `sw[2]` | `M13` | Television request (`300 W`, Priority 3) |
| `SW3` | `sw[3]` | `R15` | Heater request (`500 W`, Priority 4 — Lowest) |
| `SW4` | `sw[4]` | `R17` | Power limit selection bit 0 |
| `SW5` | `sw[5]` | `T18` | Power limit selection bit 1 |
| `SW6` | `sw[6]` | `U18` | Display mode (`0` = Supplied Power in W, `1` = Energy in Ws) |
| `BTNC` | `btnC` | `N17` | System reset (active-high) |
| `LED0`–`LED3` | `led[3:0]` | `H17, K15, J13, N14` | Actual active appliances (`Light`, `Refrigerator`, `TV`, `Heater`) |
| `LED4` | `led[4]` | `R18` | Overload indicator (requested power > selected limit) |
| `LED5` | `led[5]` | `V17` | Delayed restoration in progress |
| 7-Seg Cathodes | `seg[6:0]` | `L18, T11, P15, K13, K16, R10, T10` | Active-low segments `{g, f, e, d, c, b, a}` (`seg[0]=CA`..`seg[6]=CG`) |
| 7-Seg Decimal Pt | `dp` | `H15` | Disabled (`1'b1`) |
| 7-Seg Anodes | `an[7:0]` | `U13, K2, T14, P14, J14, T9, J18, J17` | Active-low digit enables (`an[0]=J17` rightmost .. `an[7]=U13` leftmost) |

### Power Limit Selection (`SW5:SW4`)

| `SW5` | `SW4` | Power Limit |
|---|---|---|
| `0` | `0` | `300 W` |
| `0` | `1` | `600 W` |
| `1` | `0` | `900 W` |
| `1` | `1` | `1200 W` |

---

## B. Vivado Laboratory Setup & Programming Procedure

Perform the following steps on the university laboratory computer:

1. **Open Vivado:** Launch AMD Vivado Design Suite on the laboratory PC.
2. **Create a New RTL Project:** Select **Create Project** -> **Next**, name the project (e.g., `smart_home_fpga`), choose **RTL Project**, and check **Do not specify sources at this time** (or add them in the wizard).
3. **Select Target Hardware:** Choose the **Nexys A7-100T** board (if Digilent board files are installed) or select **Parts** -> `xc7a100tcsg324-1`.
4. **Add Synthesizable Design Sources:** Add **only** the eight synthesizable Verilog RTL files from `rtl/`:
   - `rtl/power_calc.v`
   - `rtl/power_logic.v`
   - `rtl/load_controller.v`
   - `rtl/input_filter.v`
   - `rtl/clock_enable.v`
   - `rtl/energy_meter.v`
   - `rtl/seven_segment.v`
   - `rtl/top.v`
   > [!WARNING]
   > Do **not** add `testbench/tb_*.v` files as Design Sources. Testbenches contain non-synthesizable simulation constructs (`$dumpfile`, `$fatal`, `#` delays) and belong only under Simulation Sources.
5. **Add Constraints File:** Under **Add Constraints**, add `constraints/nexys_a7.xdc`.
6. **Set Top Module:** In the **Sources** pane, verify `top` (`rtl/top.v`) is set as the top-level module (**Set as Top** if needed).
7. **Run Synthesis:** Click **Run Synthesis** in the Flow Navigator.
8. **Review Synthesis Results:** Open **Synthesized Design** / **Report Utilization** and **Messages**. Confirm zero inferred latches, zero unconnected top-level ports, and no critical warnings about missing XDC constraints.
9. **Run Implementation:** Click **Run Implementation** to run opt, place, and route.
10. **Review Implementation Results:** Check **Project Summary** and post-route **Utilization** to confirm all logic fits comfortably within the Artix-7 100T resources.
11. **Check Timing Constraints:** Open **Report Timing Summary** and confirm the `sys_clk_pin` (`10.000 ns` / `100 MHz`) constraint from `constraints/nexys_a7.xdc` is applied.
12. **Check Timing Closure (Including Double-Dabble Path):** Verify **Worst Negative Slack (WNS) >= 0.000 ns** and **Worst Hold Slack (WHS) >= 0.000 ns** across all intra-clock paths. Specifically inspect the 27-stage combinational double-dabble path inside `u_seven_segment` (`rtl/seven_segment.v`) to confirm it meets the `10.000 ns` period on `xc7a100tcsg324-1`.
13. **Review Design Rule Checks (DRCs):** Open **Report DRC** and confirm zero critical errors (especially `UCIO-1` unconstrained I/O or `NSTD-1` unspecified I/O standard).
14. **Generate Bitstream:** Click **Generate Bitstream** to produce `top.bit`.
15. **Connect FPGA Board:** Connect the Nexys A7-100T to the PC via the micro-USB **PROG/UART** port (`J6`), confirm the programming mode jumper (`JP1`) is set to `JTAG`, and slide the board power switch **ON**.
16. **Open Hardware Manager:** In Vivado Flow Navigator, click **Open Hardware Manager**.
17. **Detect FPGA:** Click **Open Target** -> **Auto Connect** and confirm `xc7a100t_0` appears under the local server.
18. **Program Device:** Right-click `xc7a100t_0` -> **Program Device...**, confirm the generated `.bit` file is selected, and click **Program**.
19. **Verify Board Functionality:** Run through all eight demonstration scenarios below and record observed results.

---

## C. Live Demonstration Scenarios

For each scenario, set `SW6 = 0` first to observe supplied power in watts, then test `SW6 = 1` where indicated to observe accumulated energy in watt-seconds.

### Scenario 1 — All Appliances OFF

- **Switch Setup:** `SW[3:0] = 0000`, `SW[5:4] = 00` (any limit), `SW6 = 0`
- **Expected Result:**
  - `LED[3:0] = 0000` (all appliances OFF)
  - `LED4 = 0` (no overload)
  - `LED5 = 0` (no restoration pending)
  - 7-Segment Display: `00000000`

### Scenario 2 — All Appliances Requested with 300 W Limit

- **Switch Setup:** `SW[3:0] = 1111` (all 4 ON, total `1100 W` requested), `SW[5:4] = 00` (`300 W` limit), `SW6 = 0`
- **Expected Steady-State Result:**
  - Priority allocation selects Light (`100 W`) + Refrigerator (`200 W`) = `300 W`; Television (`300 W`) and Heater (`500 W`) are denied.
  - `LED0 = 1`, `LED1 = 1`, `LED2 = 0`, `LED3 = 0`
  - `LED4 = 1` (overload: `1100 W > 300 W`)
  - `LED5 = 0`
  - 7-Segment Display: `00000300`

### Scenario 3 — All Appliances Requested with 600 W Limit

- **Switch Setup:** `SW[3:0] = 1111`, `SW[5:4] = 01` (`600 W` limit), `SW6 = 0`
- **Expected Steady-State Result:**
  - Priority allocation selects Light (`100 W`) + Refrigerator (`200 W`) + Television (`300 W`) = `600 W`; Heater (`500 W`) is denied.
  - `LED0 = 1`, `LED1 = 1`, `LED2 = 1`, `LED3 = 0`
  - `LED4 = 1` (overload: `1100 W > 600 W`)
  - `LED5 = 0`
  - 7-Segment Display: `00000600`

### Scenario 4 — All Appliances Requested with 1200 W Limit

- **Switch Setup:** `SW[3:0] = 1111`, `SW[5:4] = 11` (`1200 W` limit), `SW6 = 0`
- **Expected Steady-State Result (immediately if never shed, or after 2 s if previously shed):**
  - All 4 appliances fit (`1100 W <= 1200 W`).
  - `LED0 = 1`, `LED1 = 1`, `LED2 = 1`, `LED3 = 1`
  - `LED4 = 0` (no overload)
  - `LED5 = 0`
  - 7-Segment Display: `00001100`

### Scenario 5 — Automatic Load Shedding

- **Action:** Begin in Scenario 4 (`SW[3:0] = 1111`, `SW[5:4] = 11`, all 4 LEDs ON, display `00001100`). Reduce the power limit to `600 W` (`SW[5:4] = 01`) or `300 W` (`SW[5:4] = 00`).
- **Expected Result:**
  - Immediately after the ~10 ms switch debounce period, disallowed lower-priority appliances (`Heater`, or `Television` and `Heater`) turn OFF (`LED3` / `LED2` extinguish).
  - `LED4` turns ON (overload).
  - Supplied power display drops immediately to `00000600` (or `00000300`).

### Scenario 6 — Two-Second Delayed Load Restoration

- **Action:** From the shed state at `300 W` (`SW[3:0] = 1111`, `SW[5:4] = 00`, `LED[3:0] = 0011`), increase the power limit to `1200 W` (`SW[5:4] = 11`) — or to `600 W` (`SW[5:4] = 01`) to demonstrate partial restoration while `LED4` stays ON.
- **Expected Result:**
  - During the 2-second restoration delay (`RESTORE_CYCLES = 200,000,000` cycles at `100 MHz`):
    - `LED5` (`restoring`) turns **ON**.
    - Previously shed appliances (`LED2`, `LED3`) remain **OFF** until the full 2-second interval completes without changing the eligible candidate group. (Changing the candidate group mid-delay cancels or restarts the 2-second timer.)
    - The display continues showing the actual supplied power (`00000300`), and the energy meter accumulates at `300 W/s` — not the higher allowed power.
  - After 2 seconds of stable eligibility:
    - Eligible shed appliances turn ON (`LED[3:0] = 1111` at `1200 W`, or `0111` at `600 W` with `LED4 = 1`).
    - `LED5` turns **OFF**.
    - Display updates to `00001100` (or `00000600`).

### Scenario 7 — Estimated Energy Display

- **Action:** Keep one or more appliances active (e.g., `1100 W` or `300 W`) and switch `SW6 = 1`.
- **Expected Result:**
  - Display switches from instantaneous watts to accumulated energy in watt-seconds (`energy_ws`).
  - Value increases once every second by the currently supplied power (e.g., `+1100` per second when all four appliances are active, or `+300` per second when `300 W` is active).
  - Switching `SW6 = 0` returns immediately to instantaneous supplied watts without resetting the energy accumulator.

### Scenario 8 — System Reset (`BTNC`)

- **Action:** While appliances are active and energy is non-zero (or during a pending restoration), press and hold `BTNC`, then release it.
- **Expected Result:**
  - While `BTNC` is pressed: synchronized `reset` blanks the seven-segment display (`an = 8'hFF`, `seg = 7'h7F`), turns off active appliance LEDs (`LED[3:0] = 0000`), clears `LED5` and `shed` history, and resets accumulated `energy_ws` to `0`.
  - After releasing `BTNC`: `input_filter` re-debounces the current switch positions (~10 ms) and the system enables all currently allowed requests immediately from `energy_ws = 0`.

---

## D. Troubleshooting Guide

| Issue | Probable Cause | Solution |
|---|---|---|
| Incorrect FPGA device errors in Vivado | Wrong Artix-7 part selected (e.g., 50T instead of 100T) | Set project part to `xc7a100tcsg324-1` or board **Nexys A7-100T**. |
| Missing module errors during synthesis | Missing RTL file (e.g., `load_controller.v` or `power_calc.v`) | Verify all 8 `.v` files in `rtl/` are added as Design Sources. |
| Wrong top module synthesized | Vivado defaulted to another module or a testbench | Right-click `top` (`rtl/top.v`) in Sources -> **Set as Top**; remove testbenches from Design Sources. |
| Unmatched XDC port errors (`[Common 17-55]`) | Case mismatch (e.g., `SW` vs `sw`, `BTNC` vs `btnC`) or missing `top.v` port | Confirm exact port names in `rtl/top.v` match `constraints/nexys_a7.xdc`: `clk`, `sw[6:0]`, `btnC`, `led[5:0]`, `seg[6:0]`, `an[7:0]`, `dp`. |
| Timing failure / missing clock constraint | `create_clock` missing or 27-bit combinational double-dabble path > `10 ns` | Verify `create_clock -period 10.00 [get_ports { clk }]` in XDC; if double-dabble fails 10 ns setup slack, pipeline `bcd_digits` inside `seven_segment.v`. |
| Wrong LEDs illuminate | Wrong XDC pins (e.g., Nexys 4 non-DDR pins used) or `led[3:0]` wired to `requests`/`allowed` | Confirm `LED[0..5]` pins are `H17, K15, J13, N14, R18, V17` and `led[3:0] = active`. |
| Garbled seven-segment characters | Active-high vs active-low inversion or bit order `{g..a}` swapped | Confirm active-low (`0`=ON) and `seg[0]=CA` through `seg[6]=CG`. |
| Digits displayed backwards (left-to-right reversed) | `an[0]` and `an[7]` mapped in reverse order | Confirm `an[0]` (pin `J17`, rightmost digit) displays ones digit (`bcd_digits[3:0]`) and `an[7]` (pin `U13`) displays ten-millions. |
| Display flickers visibly | `SCAN_CYCLES` overridden to a large value or secondary clock used | Keep `SCAN_CYCLES = 100_000` (`1 ms/digit`, `125 Hz` refresh) using the 100 MHz `clk`. |
| System stuck in reset or never resets | `btnC` pin wrong or reset polarity inverted | Confirm `btnC` is `N17`, active-high synchronous reset in downstream modules. |
| Hardware Manager fails to detect or program FPGA | USB cable in wrong port, board powered off, missing cable drivers, or wrong jumper | Connect micro-USB to **PROG/UART**, power switch **ON**, check Vivado Digilent cable drivers, verify `JP1` JTAG mode. |

---

## E. Laboratory Hardware Verification Checklist

Mark hardware items only after actual verification on the university laboratory computer and physical Nexys A7-100T board:

- [x] **Software Prerequisite Resolved:** `rtl/load_controller.v` merged, `rtl/top.v` integrated, and all 7 testbenches (including `testbench/tb_top.v`) passed in Icarus Verilog 12.0.
- [ ] **Synthesis Successful:** Zero errors and no unintended latches in Vivado synthesis.
- [ ] **Implementation Successful:** Place and route completed without errors.
- [ ] **Timing Constraints Satisfied:** `10.00 ns` (`100 MHz`) clock constraint met with `WNS >= 0` and `WHS >= 0` (including the combinational double-dabble path in `seven_segment.v`).
- [ ] **Design Rule Checks Reviewed:** Zero critical DRC errors (`UCIO-1`, `NSTD-1`, etc.).
- [ ] **Bitstream Generated:** `top.bit` generated cleanly.
- [ ] **FPGA Programmed:** Nexys A7-100T (`xc7a100t_0`) programmed via Vivado Hardware Manager.
- [ ] **Switches Verified:** `SW0`–`SW6` read cleanly with debouncing.
- [ ] **LEDs Verified:** `LED0`–`LED3` reflect actual `active` loads; `LED4` overload; `LED5` restoration.
- [ ] **Seven-Segment Display Verified:** All 8 digits, leading zeros, decimal point off, crisp flicker-free scan.
- [ ] **Load Shedding Verified:** Lowering power limit sheds lower-priority loads immediately.
- [ ] **Restoration Delay Verified:** Raising power limit shows `LED5` ON for ~2 seconds before restoring loads.
- [ ] **Energy Display Verified:** `SW6 = 1` displays watt-seconds incrementing every 1 second by actual `supplied_watts`.
- [ ] **Reset Verified:** `BTNC` blanks display, clears loads/timer, and resets accumulated energy to `0`.
