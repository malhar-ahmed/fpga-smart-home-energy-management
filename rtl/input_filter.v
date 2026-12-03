`timescale 1ns/1ps

module input_filter #(
    parameter DEBOUNCE_CYCLES = 1_000_000
)(
    input wire clk,
    input wire reset_btn,
    input wire [6:0] switches_raw,
    output wire reset,
    output reg [6:0] switches_clean
);
    localparam COUNT_BITS = (DEBOUNCE_CYCLES > 1) ? $clog2(DEBOUNCE_CYCLES) : 1;
    localparam [COUNT_BITS-1:0] LAST_COUNT = DEBOUNCE_CYCLES - 1;

    // Artix-7 configuration initializes both reset stages to asserted.
    (* ASYNC_REG = "TRUE" *) reg reset_meta = 1'b1;
    (* ASYNC_REG = "TRUE" *) reg reset_sync = 1'b1;
    (* ASYNC_REG = "TRUE" *) reg [6:0] switches_meta = 7'b0;
    (* ASYNC_REG = "TRUE" *) reg [6:0] switches_sync = 7'b0;

    reg [6:0] candidate;
    reg [COUNT_BITS-1:0] stable_count;

    assign reset = reset_sync;

    always @(posedge clk) begin
        reset_meta <= reset_btn;
        reset_sync <= reset_meta;
        switches_meta <= switches_raw;
        switches_sync <= switches_meta;
    end

    always @(posedge clk) begin
        if (reset) begin
            switches_clean <= 7'b0;
            candidate <= 7'b0;
            stable_count <= 0;
        end else if (switches_sync == switches_clean) begin
            stable_count <= 0;
        end else if (DEBOUNCE_CYCLES == 1) begin
            switches_clean <= switches_sync;
        end else if (stable_count == 0 || switches_sync != candidate) begin
            // This edge is the first sample of a new run.
            candidate <= switches_sync;
            stable_count <= 1;
        end else if (stable_count == LAST_COUNT) begin
            switches_clean <= candidate;
            stable_count <= 0;
        end else begin
            stable_count <= stable_count + 1'b1;
        end
    end
endmodule
