`timescale 1ns/1ps

module power_calc (
    input wire [3:0] loads,
    output wire [10:0] watts
);

    // Calculate power using fixed appliance ratings
    assign watts =
        (loads[0] ? 11'd100 : 11'd0) +
        (loads[1] ? 11'd200 : 11'd0) +
        (loads[2] ? 11'd300 : 11'd0) +
        (loads[3] ? 11'd500 : 11'd0);

endmodule
