`timescale 1ns/1ps

module load_controller #(
    parameter RESTORE_CYCLES = 200_000_000
)(
    input wire clk,
    input wire reset,
    input wire [3:0] requests,
    input wire [3:0] allowed,
    input wire overload,
    output reg [3:0] active,
    output wire restoring
);

    localparam IDLE = 1'b0;
    localparam WAIT_RESTORE = 1'b1;
    // RESTORE_CYCLES is positive. Even a one-cycle delay needs a register bit.
    localparam COUNTER_WIDTH = (RESTORE_CYCLES > 1) ? $clog2(RESTORE_CYCLES) : 1;
    localparam [COUNTER_WIDTH-1:0] LAST_COUNT = RESTORE_CYCLES - 1;

    reg state;
    reg [3:0] shed;
    reg [3:0] pending;
    reg [COUNTER_WIDTH-1:0] elapsed;

    wire [3:0] permitted;
    wire [3:0] candidates;
    wire delay_done;
    wire [3:0] restore_mask;

    // The allowed mask is the safe allocation even while overload is high.
    assign permitted = requests & allowed;
    assign candidates = shed & permitted;
    assign restoring = (state == WAIT_RESTORE);
    assign delay_done = restoring && (candidates == pending) &&
                        (elapsed == LAST_COUNT);
    assign restore_mask = delay_done ? candidates : 4'b0000;

    always @(posedge clk) begin
        if (reset) begin
            active <= 4'b0000;
            shed <= 4'b0000;
            state <= IDLE;
            pending <= 4'b0000;
            elapsed <= 0;
        end else begin
            active <= (permitted & ~shed) | restore_mask;

            // Remember only loads that were active and still have a request.
            shed <= (shed | (active & ~allowed)) & requests & ~restore_mask;

            if (candidates == 4'b0000 || delay_done) begin
                state <= IDLE;
                pending <= 4'b0000;
                elapsed <= 0;
            end else if (state == IDLE || candidates != pending) begin
                // This edge starts a fresh interval for the current group.
                state <= WAIT_RESTORE;
                pending <= candidates;
                elapsed <= 0;
            end else begin
                elapsed <= elapsed + 1'b1;
            end
        end
    end

endmodule
