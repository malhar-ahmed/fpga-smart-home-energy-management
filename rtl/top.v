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

    // One-second timing pulse for energy accumulation
    wire tick_1s;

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

    // Intermediate stage: hold board outputs inactive until energy/display/LED stage
    assign led = 6'b000000;
    assign seg = 7'b111_1111;
    assign an  = 8'b1111_1111;
    assign dp  = 1'b1;

endmodule
