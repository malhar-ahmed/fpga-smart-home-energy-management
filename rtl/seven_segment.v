`timescale 1ns/1ps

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

    // Maximum 8-digit decimal value that can be displayed
    localparam [26:0] MAX_DISPLAY_VALUE = 27'd99_999_999;

    // Counter sizing that remains safe even when SCAN_CYCLES is 1
    localparam COUNT_BITS = (SCAN_CYCLES > 1) ? $clog2(SCAN_CYCLES) : 1;
    localparam [COUNT_BITS-1:0] LAST_SCAN_COUNT = SCAN_CYCLES - 1;

    reg [26:0] binary_snapshot;
    reg [31:0] bcd_work;
    reg [31:0] bcd_adjusted;
    reg [31:0] completed_bcd;
    reg [4:0] conversion_count;
    reg conversion_busy;
    reg [31:0] bcd_digits;
    reg [2:0] digit_index;
    reg [COUNT_BITS-1:0] scan_count;
    reg [3:0] active_nibble;
    reg [6:0] next_seg;


    integer digit_idx;

    // Decimal point is unused and disabled (active-low)
    assign dp = 1'b1;

    // One Double Dabble correction stage per clock cycle.
    always @(*) begin
        bcd_adjusted = bcd_work;

        for (digit_idx = 0; digit_idx < 8;
             digit_idx = digit_idx + 1) begin

            if (bcd_work[digit_idx*4 +: 4] >= 4'd5)
                bcd_adjusted[digit_idx*4 +: 4] =
                    bcd_work[digit_idx*4 +: 4] + 4'd3;
        end
    end

    // Capture a stable binary value and convert over 27 cycles.
    always @(posedge clk) begin
        if (reset) begin
            binary_snapshot <= 27'd0;
            bcd_work <= 32'd0;
            completed_bcd <= 32'd0;
            conversion_count <= 5'd0;
            conversion_busy <= 1'b0;
        end else if (!conversion_busy) begin

            binary_snapshot <=
                (value > MAX_DISPLAY_VALUE)
                ? MAX_DISPLAY_VALUE : value;

            bcd_work <= 32'd0;
            conversion_count <= 5'd0;
            conversion_busy <= 1'b1;

        end else begin

            bcd_work <= {
                bcd_adjusted[30:0],
                binary_snapshot[26]
            };

            binary_snapshot <= {
                binary_snapshot[25:0], 1'b0
            };

            if (conversion_count == 5'd26) begin

                completed_bcd <= {
                    bcd_adjusted[30:0],
                    binary_snapshot[26]
                };

                conversion_busy <= 1'b0;

            end else begin
                conversion_count <= conversion_count + 5'd1;
            end
        end
    end

    // Update the displayed value only between complete scan frames.
    // This prevents mixing digits from different converted values.
    always @(posedge clk) begin
        if (reset)
            bcd_digits <= 32'd0;
        else if (digit_index == 3'd7 &&
                 scan_count == LAST_SCAN_COUNT)
            bcd_digits <= completed_bcd;
    end

    // Select the BCD nibble corresponding to the active digit (0 = rightmost, 7 = leftmost)
    always @(*) begin
        case (digit_index)
            3'd0: active_nibble = bcd_digits[3:0];
            3'd1: active_nibble = bcd_digits[7:4];
            3'd2: active_nibble = bcd_digits[11:8];
            3'd3: active_nibble = bcd_digits[15:12];
            3'd4: active_nibble = bcd_digits[19:16];
            3'd5: active_nibble = bcd_digits[23:20];
            3'd6: active_nibble = bcd_digits[27:24];
            3'd7: active_nibble = bcd_digits[31:28];
            default: active_nibble = 4'd0;
        endcase

        // Active-low seven-segment encoding: seg[6:0] = {g, f, e, d, c, b, a}
        case (active_nibble)
            4'd0: next_seg = 7'b100_0000;
            4'd1: next_seg = 7'b111_1001;
            4'd2: next_seg = 7'b010_0100;
            4'd3: next_seg = 7'b011_0000;
            4'd4: next_seg = 7'b001_1001;
            4'd5: next_seg = 7'b001_0010;
            4'd6: next_seg = 7'b000_0010;
            4'd7: next_seg = 7'b111_1000;
            4'd8: next_seg = 7'b000_0000;
            4'd9: next_seg = 7'b001_0000;
            default: next_seg = 7'b111_1111;
        endcase
    end

    // Multiplex the eight digits at a steady scan rate using the main 100 MHz clock
    always @(posedge clk) begin
        if (reset) begin
            scan_count <= {COUNT_BITS{1'b0}};
            digit_index <= 3'd0;
            an <= 8'b1111_1111;
            seg <= 7'b111_1111;
        end else begin
            an <= ~(8'b0000_0001 << digit_index);
            seg <= next_seg;

            if (scan_count == LAST_SCAN_COUNT) begin
                scan_count <= {COUNT_BITS{1'b0}};
                digit_index <= digit_index + 3'd1;
            end else begin
                scan_count <= scan_count + 1'b1;
            end
        end
    end

endmodule
