`timescale 1ns/1ps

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

    // Synchronized reset and debounced switch signals
    wire reset;
    wire [6:0] switches_clean;

    // Combinational power allocation signals
    wire [10:0] requested_watts;
    wire [10:0] limit_watts;
    wire [3:0] allowed;
    wire [10:0] allowed_watts;
    wire overload;

    // Load controller outputs
    wire [3:0] active;
    wire restoring;

    // Actual supplied power calculated strictly from active loads
    wire [10:0] supplied_watts;

    // One-second timing pulse and accumulated energy (watt-seconds)
    wire tick_1s;
    wire [26:0] energy_ws;
    wire [26:0] display_value;

    // Synchronize reset button and synchronize/debounce all seven switches
    input_filter #(
        .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)
    ) u_input_filter (
        .clk(clk),
        .reset_btn(btnC),
        .switches_raw(sw),
        .reset(reset),
        .switches_clean(switches_clean)
    );

    // Compute requested power, capacity limit, priority allocation, and overload
    power_logic u_power_logic (
        .requests(switches_clean[3:0]),
        .limit_sel(switches_clean[5:4]),
        .requested_watts(requested_watts),
        .limit_watts(limit_watts),
        .allowed(allowed),
        .allowed_watts(allowed_watts),
        .overload(overload)
    );

    // Supervise load shedding and delayed restoration
    load_controller #(
        .RESTORE_CYCLES(RESTORE_CYCLES)
    ) u_load_controller (
        .clk(clk),
        .reset(reset),
        .requests(switches_clean[3:0]),
        .allowed(allowed),
        .overload(overload),
        .active(active),
        .restoring(restoring)
    );

    // Calculate actual supplied power from active appliances (not allowed/requested)
    power_calc u_actual_power_calc (
        .loads(active),
        .watts(supplied_watts)
    );

    // Generate single-cycle 1-second clock-enable pulse
    clock_enable #(
        .CLK_HZ(CLK_HZ)
    ) u_clock_enable (
        .clk(clk),
        .reset(reset),
        .tick_1s(tick_1s)
    );

    // Accumulate estimated energy (Ws) from actual supplied power once per second
    energy_meter u_energy_meter (
        .clk(clk),
        .reset(reset),
        .tick_1s(tick_1s),
        .supplied_watts(supplied_watts),
        .energy_ws(energy_ws)
    );

    // Select actual supplied power (SW6=0) or accumulated energy (SW6=1)
    assign display_value = switches_clean[6] ? energy_ws : {16'b0, supplied_watts};

    // Drive eight-digit multiplexed seven-segment display
    seven_segment #(
        .SCAN_CYCLES(SCAN_CYCLES)
    ) u_seven_segment (
        .clk(clk),
        .reset(reset),
        .value(display_value),
        .seg(seg),
        .an(an),
        .dp(dp)
    );

    // Map actual active appliances, overload, and restoration status to board LEDs
    assign led[3:0] = active;
    assign led[4]   = overload;
    assign led[5]   = restoring;

endmodule
