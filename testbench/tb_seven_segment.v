`timescale 1ns/1ps

module tb_seven_segment;

    reg clk = 1'b0;
    reg reset = 1'b1;
    reg [26:0] value = 27'd0;

    wire [6:0] seg_scan4;
    wire [7:0] an_scan4;
    wire dp_scan4;

    wire [6:0] seg_scan1;
    wire [7:0] an_scan1;
    wire dp_scan1;

    integer passed = 0;
    integer failed = 0;

    // Multi-cycle scan DUT for multiplexing hold-time and full functional verification
    seven_segment #(.SCAN_CYCLES(4)) dut_scan4 (
        .clk(clk),
        .reset(reset),
        .value(value),
        .seg(seg_scan4),
        .an(an_scan4),
        .dp(dp_scan4)
    );

    // Minimum SCAN_CYCLES=1 DUT to verify boundary parameter behavior
    seven_segment #(.SCAN_CYCLES(1)) dut_scan1 (
        .clk(clk),
        .reset(reset),
        .value(value),
        .seg(seg_scan1),
        .an(an_scan1),
        .dp(dp_scan1)
    );

    // 100 MHz clock (10 ns period)
    always #5 clk = ~clk;

    // Reference active-low seven-segment encoder: seg[6:0] = {g, f, e, d, c, b, a}
    function [6:0] expected_seg;
        input integer digit;
        begin
            case (digit)
                0: expected_seg = 7'b100_0000;
                1: expected_seg = 7'b111_1001;
                2: expected_seg = 7'b010_0100;
                3: expected_seg = 7'b011_0000;
                4: expected_seg = 7'b001_1001;
                5: expected_seg = 7'b001_0010;
                6: expected_seg = 7'b000_0010;
                7: expected_seg = 7'b111_1000;
                8: expected_seg = 7'b000_0000;
                9: expected_seg = 7'b001_0000;
                default: expected_seg = 7'b111_1111;
            endcase
        end
    endfunction

    // Extract decimal digit at position pos (0 = rightmost, 7 = leftmost)
    function integer decimal_digit_at;
        input integer num;
        input integer pos;
        integer k;
        integer tmp;
        begin
            tmp = (num > 99_999_999) ? 99_999_999 : num;
            for (k = 0; k < pos; k = k + 1) begin
                tmp = tmp / 10;
            end
            decimal_digit_at = tmp % 10;
        end
    endfunction

    task check;
        input condition;
        input [8*80-1:0] label_text;
        begin
            if (condition === 1'b1) begin
                passed = passed + 1;
            end else begin
                failed = failed + 1;
                $display("FAIL at %0t: %0s", $time, label_text);
            end
        end
    endtask

    // Verify one complete 8-digit scan on dut_scan4 starting at AN0.
    // Caller must invoke this task at negedge clk right before the first AN0 posedge.
    task verify_full_scan_4;
        input [26:0] test_val;
        input integer expected_num;
        input [8*40-1:0] scenario_name;
        integer d;
        integer c;
        integer exp_digit;
        reg [7:0] exp_an;
        reg [6:0] exp_seg;
        integer local_fail;
        begin
            local_fail = 0;
            value = test_val;

            // Allow the current conversion and the next conversion
            // to complete, then allow the scan-frame update.
            repeat (96) @(negedge clk);

            for (d = 0; d < 8; d = d + 1) begin
                exp_an = ~(8'b0000_0001 << d);
                exp_digit = decimal_digit_at(expected_num, d);
                exp_seg = expected_seg(exp_digit);

                for (c = 0; c < 4; c = c + 1) begin
                    @(posedge clk);
                    #1;
                    if (an_scan4 !== exp_an || seg_scan4 !== exp_seg || dp_scan4 !== 1'b1) begin
                        local_fail = local_fail + 1;
                        $display("  Mismatch [%0s] digit=%0d subcycle=%0d: an=%b (exp %b) seg=%b (exp %b) dp=%b",
                                 scenario_name, d, c, an_scan4, exp_an, seg_scan4, exp_seg, dp_scan4);
                    end
                end
            end

            if (local_fail == 0) begin
                passed = passed + 1;
                $display("PASS: scan4 %-16s (val=%0d -> %08d)", scenario_name, test_val,
                         (expected_num > 99_999_999) ? 99_999_999 : expected_num);
            end else begin
                failed = failed + 1;
                $display("FAIL: scan4 %-16s (%0d mismatches)", scenario_name, local_fail);
            end

            @(negedge clk);
        end
    endtask

    // Verify one complete 8-digit scan on dut_scan1 starting at AN0.
    // Caller must invoke this task at negedge clk right before the first AN0 posedge.
    task verify_full_scan_1;
        input [26:0] test_val;
        input integer expected_num;
        input [8*40-1:0] scenario_name;
        integer d;
        integer exp_digit;
        reg [7:0] exp_an;
        reg [6:0] exp_seg;
        integer local_fail;
        begin
            local_fail = 0;
            value = test_val;

            // Allow the current conversion and the next conversion
            // to complete, then allow the scan-frame update.
            repeat (96) @(negedge clk);

            for (d = 0; d < 8; d = d + 1) begin
                exp_an = ~(8'b0000_0001 << d);
                exp_digit = decimal_digit_at(expected_num, d);
                exp_seg = expected_seg(exp_digit);

                @(posedge clk);
                #1;
                if (an_scan1 !== exp_an || seg_scan1 !== exp_seg || dp_scan1 !== 1'b1) begin
                    local_fail = local_fail + 1;
                    $display("  Mismatch scan1 [%0s] digit=%0d: an=%b (exp %b) seg=%b (exp %b) dp=%b",
                             scenario_name, d, an_scan1, exp_an, seg_scan1, exp_seg, dp_scan1);
                end
            end

            if (local_fail == 0) begin
                passed = passed + 1;
                $display("PASS: scan1 %-16s (val=%0d -> %08d)", scenario_name, test_val,
                         (expected_num > 99_999_999) ? 99_999_999 : expected_num);
            end else begin
                failed = failed + 1;
                $display("FAIL: scan1 %-16s (%0d mismatches)", scenario_name, local_fail);
            end

            @(negedge clk);
        end
    endtask

    initial begin
        $dumpfile("build/seven_segment.vcd");
        $dumpvars(0, tb_seven_segment);

        $display("========================================");
        $display(" SEVEN-SEGMENT DISPLAY TESTBENCH");
        $display("========================================");

        // 1. Verify reset behavior on both instances
        @(posedge clk);
        #1;
        check(an_scan4 === 8'b1111_1111 && seg_scan4 === 7'b111_1111 && dp_scan4 === 1'b1,
              "scan4 reset blanks digits and disables dp");
        check(an_scan1 === 8'b1111_1111 && seg_scan1 === 7'b111_1111 && dp_scan1 === 1'b1,
              "scan1 reset blanks digits and disables dp");

        // Release reset cleanly before starting scan4 checks
        @(negedge clk);
        reset = 1'b0;

        // 2. Required power and energy display values + all digits 0-9 + leading zeros + overflow
        verify_full_scan_4(27'd0,           0,          "zero");
        verify_full_scan_4(27'd100,         100,        "power_100W");
        verify_full_scan_4(27'd300,         300,        "power_300W");
        verify_full_scan_4(27'd600,         600,        "power_600W");
        verify_full_scan_4(27'd900,         900,        "power_900W");
        verify_full_scan_4(27'd1100,        1100,       "power_1100W");
        verify_full_scan_4(27'd1250,        1250,       "energy_1250Ws");
        verify_full_scan_4(27'd12345678,    12345678,   "seq_12345678");
        verify_full_scan_4(27'd90765432,    90765432,   "digits_90765432");
        verify_full_scan_4(27'd99999999,    99999999,   "max_99999999");
        verify_full_scan_4(27'd100000000,   99999999,   "over_100M_clamp");
        verify_full_scan_4(27'd134217727,   99999999,   "over_27bit_max");

        // 3. Verify wrap-around back to AN0 after AN7 on continuous scan
        verify_full_scan_4(27'd42,          42,         "wrap_to_AN0");

        // 4. Verify mid-scan synchronous reset restarts cleanly from AN0
        @(negedge clk);
        value = 27'd87654321;
        repeat (10) @(posedge clk); // Advance into middle of scan (AN2)
        @(negedge clk);
        reset = 1'b1;
        @(posedge clk);
        #1;
        check(an_scan4 === 8'b1111_1111 && seg_scan4 === 7'b111_1111 && dp_scan4 === 1'b1,
              "mid-scan reset blanks display");
        check(an_scan1 === 8'b1111_1111 && seg_scan1 === 7'b111_1111 && dp_scan1 === 1'b1,
              "scan1 mid-scan reset blanks display");

        // Release reset and confirm both scan4 and scan1 restart at AN0
        @(negedge clk);
        reset = 1'b0;
        verify_full_scan_4(27'd13579246, 13579246, "post_reset_scan4");

        // 5. Verify SCAN_CYCLES=1 instance independently from AN0 after reset
        @(negedge clk);
        reset = 1'b1;
        @(posedge clk);
        @(negedge clk);
        reset = 1'b0;

        verify_full_scan_1(27'd0,           0,          "zero");
        verify_full_scan_1(27'd1100,        1100,       "power_1100W");
        verify_full_scan_1(27'd12345678,    12345678,   "seq_12345678");
        verify_full_scan_1(27'd98765430,    98765430,   "digits_98765430");
        verify_full_scan_1(27'd99999999,    99999999,   "max_99999999");
        verify_full_scan_1(27'd100000000,   99999999,   "over_100M_clamp");

        $display("========================================");
        $display("tb_seven_segment: %0d passed, %0d failed", passed, failed);
        $display("========================================");

        if (failed != 0 || passed == 0) begin
            $fatal(1, "SEVEN-SEGMENT VERIFICATION FAILED");
        end
        $finish;
    end

endmodule
