`timescale 1ns/1ps

module clock_enable #(
    parameter CLK_HZ = 100_000_000
)(
    input wire clk,
    input wire reset,
    output reg tick_1s
);
    localparam COUNT_BITS = (CLK_HZ > 1) ? $clog2(CLK_HZ) : 1;
    localparam [COUNT_BITS-1:0] LAST_COUNT = CLK_HZ - 1;

    reg [COUNT_BITS-1:0] count;

    always @(posedge clk) begin
        if (reset) begin
            count <= 0;
            tick_1s <= 1'b0;
        end else if (count == LAST_COUNT) begin
            count <= 0;
            tick_1s <= 1'b1;
        end else begin
            count <= count + 1'b1;
            tick_1s <= 1'b0;
        end
    end
endmodule
