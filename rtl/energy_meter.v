`timescale 1ns/1ps

module energy_meter (
    input wire clk,
    input wire reset,
    input wire tick_1s,
    input wire [10:0] supplied_watts,
    output reg [26:0] energy_ws
);
    localparam [26:0] MAX_ENERGY = 27'd99_999_999;
    wire [27:0] next_energy = {1'b0, energy_ws} + {17'b0, supplied_watts};

    always @(posedge clk) begin
        if (reset)
            energy_ws <= 0;
        else if (tick_1s) begin
            if (next_energy >= {1'b0, MAX_ENERGY})
                energy_ws <= MAX_ENERGY;
            else
                energy_ws <= next_energy[26:0];
        end
    end
endmodule
