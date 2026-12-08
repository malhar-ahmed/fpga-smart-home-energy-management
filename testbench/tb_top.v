`timescale 1ns/1ps

module tb_top;

    localparam integer CLK_HZ          = 400;
    localparam integer DEBOUNCE_CYCLES = 4;
    localparam integer RESTORE_CYCLES  = 200;
    localparam integer SCAN_CYCLES     = 1;

    localparam [1:0] LIMIT_300W  = 2'b00;
    localparam [1:0] LIMIT_600W  = 2'b01;
    localparam [1:0] LIMIT_900W  = 2'b10;
    localparam [1:0] LIMIT_1200W = 2'b11;

    reg clk = 1'b0;
    reg [6:0] sw = 7'b000_0000;
    reg btnC = 1'b0;

    wire [5:0] led;
    wire [6:0] seg;
    wire [7:0] an;
    wire dp;

    integer passed = 0;
    integer failed = 0;
    integer safety_checks = 0;
    integer safety_failures = 0;

    // Independent energy shadow model and sampled-input safety monitor
    integer expected_energy = 0;
    reg [3:0] sampled_allowed;
    reg [3:0] sampled_req;
    reg [10:0] sampled_limit;
    reg sampled_reset;

    top #(
        .CLK_HZ(CLK_HZ),
        .DEBOUNCE_CYCLES(DEBOUNCE_CYCLES),
        .RESTORE_CYCLES(RESTORE_CYCLES),
        .SCAN_CYCLES(SCAN_CYCLES)
    ) dut (
        .clk(clk),
        .sw(sw),
        .btnC(btnC),
        .led(led),
        .seg(seg),
        .an(an),
        .dp(dp)
    );

    // 100 MHz clock (10 ns period)
    always #5 clk = ~clk;

    // Continuous safety and energy-tracking monitor
    always @(posedge clk) begin
        // Sample inputs seen by sequential modules at this rising clock edge
        sampled_reset   = dut.reset;
        sampled_allowed = dut.allowed;
        sampled_req     = dut.switches_clean[3:0];
        sampled_limit   = dut.limit_watts;

        if (sampled_reset) begin
            expected_energy <= 0;
        end else if (dut.tick_1s) begin
            if (expected_energy + dut.supplied_watts >= 99_999_999)
                expected_energy <= 99_999_999;
            else
                expected_energy <= expected_energy + dut.supplied_watts;
        end

        #1;
        safety_checks = safety_checks + 1;
        if (dp !== 1'b1) begin
            safety_failures = safety_failures + 1;
            $display("FAIL safety at %0t: dp=%b (expected 1)", $time, dp);
        end
        if (!sampled_reset) begin
            if (((led[3:0] & ~sampled_allowed) !== 4'b0000) ||
                ((led[3:0] & ~sampled_req) !== 4'b0000) ||
                (dut.supplied_watts > sampled_limit) ||
                (dut.energy_ws !== expected_energy[26:0])) begin
                safety_failures = safety_failures + 1;
                $display("FAIL safety at %0t: led=%b sampled_allowed=%b sampled_req=%b supplied=%0d sampled_limit=%0d energy=%0d exp_energy=%0d",
                         $time, led, sampled_allowed, sampled_req,
                         dut.supplied_watts, sampled_limit, dut.energy_ws, expected_energy);
            end
        end
    end

    // Decode an active-low 7-segment pattern into digit 0..9 (-1 on invalid)
    function integer decode_seg;
        input [6:0] seg_bits;
        begin
            case (seg_bits)
                7'b100_0000: decode_seg = 0;
                7'b111_1001: decode_seg = 1;
                7'b010_0100: decode_seg = 2;
                7'b011_0000: decode_seg = 3;
                7'b001_1001: decode_seg = 4;
                7'b001_0010: decode_seg = 5;
                7'b000_0010: decode_seg = 6;
                7'b111_1000: decode_seg = 7;
                7'b000_0000: decode_seg = 8;
                7'b001_0000: decode_seg = 9;
                default:     decode_seg = -1;
            endcase
        end
    endfunction

    task check;
        input condition;
        input [8*80-1:0] label_text;
        begin
            if (condition === 1'b1) begin
                passed = passed + 1;
                $display("PASS: %0s", label_text);
            end else begin
                failed = failed + 1;
                $display("FAIL at %0t: %0s", $time, label_text);
            end
        end
    endtask

    task step_cycles;
        input integer count;
        begin
            repeat (count) @(posedge clk);
            #2;
        end
    endtask

    // Drive switches on negedge and wait for 2-FF sync + debounce + 1 controller edge
    task apply_switches;
        input [6:0] next_sw;
        begin
            @(negedge clk);
            sw = next_sw;
            step_cycles(DEBOUNCE_CYCLES + 3);
        end
    endtask

    // Read all 8 multiplexed digits directly from an/seg/dp pins and check expected decimal value
    task verify_display_value;
        input integer expected_val;
        input [8*64-1:0] label_text;
        integer d;
        integer decoded_digit;
        integer decoded_total;
        integer place_mult;
        integer timeout;
        integer bad_scan;
        reg [7:0] exp_an;
        begin
            bad_scan = 0;
            decoded_total = 0;
            place_mult = 1;

            // Allow sequential BCD conversion and scan-frame publication.
            repeat (72) @(posedge clk);
            #2;

            // Align to AN0 (rightmost digit)
            timeout = 0;
            while (an !== 8'b1111_1110 && timeout < 16) begin
                @(posedge clk);
                #2;
                timeout = timeout + 1;
            end
            if (an !== 8'b1111_1110) begin
                bad_scan = bad_scan + 1;
            end else begin
                for (d = 0; d < 8; d = d + 1) begin
                    exp_an = ~(8'b0000_0001 << d);
                    decoded_digit = decode_seg(seg);
                    if (an !== exp_an || decoded_digit < 0 || dp !== 1'b1) begin
                        bad_scan = bad_scan + 1;
                        $display("  Display scan mismatch d=%0d: an=%b (exp %b) seg=%b decoded=%0d dp=%b",
                                 d, an, exp_an, seg, decoded_digit, dp);
                    end else begin
                        decoded_total = decoded_total + decoded_digit * place_mult;
                    end
                    place_mult = place_mult * 10;
                    if (d < 7) begin
                        @(posedge clk);
                        #2;
                    end
                end
            end

            if (bad_scan == 0 && decoded_total == expected_val) begin
                passed = passed + 1;
                $display("PASS: display=%08d (%0s)", decoded_total, label_text);
            end else begin
                failed = failed + 1;
                $display("FAIL at %0t: display=%0d expected=%0d bad_scan=%0d (%0s)",
                         $time, decoded_total, expected_val, bad_scan, label_text);
            end
        end
    endtask

    integer energy_before;
    integer energy_after;

    initial begin
        $timeformat(-9, 0, " ns", 0);
        $dumpfile("build/top.vcd");
        $dumpvars(0, tb_top);

        $display("========================================");
        $display(" COMPLETE SMART HOME SYSTEM TESTBENCH");
        $display("========================================");

        // 1. Startup synchronized reset verification
        step_cycles(1);
        check(dut.reset === 1'b1 && led === 6'b000000 && an === 8'hFF && seg === 7'h7F,
              "startup reset blanks display and clears LEDs");
        step_cycles(1);
        check(dut.reset === 1'b0, "startup reset releases after two clock edges");
        step_cycles(1);

        // 2. All appliances OFF
        apply_switches({1'b0, LIMIT_300W, 4'b0000});
        check(led === 6'b000000 && dut.supplied_watts === 11'd0,
              "all appliances OFF -> LEDs off, 0 W");
        verify_display_value(0, "all OFF displays 00000000");

        // 3. Individual appliances under 1200 W limit
        apply_switches({1'b0, LIMIT_1200W, 4'b0001});
        check(led === 6'b000001 && dut.supplied_watts === 11'd100, "Light only -> 100 W");
        verify_display_value(100, "Light displays 00000100");

        apply_switches({1'b0, LIMIT_1200W, 4'b0010});
        check(led === 6'b000010 && dut.supplied_watts === 11'd200, "Refrigerator only -> 200 W");
        verify_display_value(200, "Refrigerator displays 00000200");

        apply_switches({1'b0, LIMIT_1200W, 4'b0100});
        check(led === 6'b000100 && dut.supplied_watts === 11'd300, "Television only -> 300 W");
        verify_display_value(300, "Television displays 00000300");

        apply_switches({1'b0, LIMIT_1200W, 4'b1000});
        check(led === 6'b001000 && dut.supplied_watts === 11'd500, "Heater only -> 500 W");
        verify_display_value(500, "Heater displays 00000500");

        // 4. Multiple appliances + Switch bounce / short glitch rejection
        @(negedge clk);
        sw = {1'b0, LIMIT_1200W, 4'b0101}; // Glitch for 2 cycles (< DEBOUNCE_CYCLES=4)
        step_cycles(2);
        @(negedge clk);
        sw = {1'b0, LIMIT_1200W, 4'b1000}; // Return to previous stable value
        step_cycles(6);
        check(led === 6'b001000 && dut.supplied_watts === 11'd500,
              "debounce rejects short switch glitch");

        // Multiple appliances: Light + TV = 400 W
        apply_switches({1'b0, LIMIT_600W, 4'b0101});
        check(led === 6'b000101 && dut.supplied_watts === 11'd400, "Light + TV under 600 W -> 400 W");

        // 5. All appliances requested under all 4 power limits (priority allocation & overload)
        // 1200 W limit -> all 4 active (1100 W), no overload
        apply_switches({1'b0, LIMIT_1200W, 4'b1111});
        check(led === 6'b001111 && dut.supplied_watts === 11'd1100,
              "1200 W limit allows all 4 appliances (1100 W, no overload)");
        verify_display_value(1100, "all active displays 00001100");

        // 900 W limit -> Light(100)+Refrig(200)+TV(300)=600 W, Heater(500) shed, overload=1
        apply_switches({1'b0, LIMIT_900W, 4'b1111});
        check(led === 6'b010111 && dut.supplied_watts === 11'd600,
              "900 W limit sheds Heater (600 W active, overload=1)");

        // Priority skip check at 900 W: withdraw Heater first to clear shed history, then request Light+Refrig+Heater = 800 W
        apply_switches({1'b0, LIMIT_900W, 4'b0011});
        apply_switches({1'b0, LIMIT_900W, 4'b1011});
        check(led === 6'b001011 && dut.supplied_watts === 11'd800,
              "900 W limit supports Light+Refrig+Heater (800 W)");

        // Re-enable all 4 at 1200 W (TV turns on immediately; Heater was already on)
        apply_switches({1'b0, LIMIT_1200W, 4'b1111});
        check(led === 6'b001111 && dut.supplied_watts === 11'd1100,
              "all 4 active again at 1200 W");

        // 6. Automatic load shedding to 300 W (TV and Heater shed)
        apply_switches({1'b0, LIMIT_300W, 4'b1111});
        check(led === 6'b010011 && dut.supplied_watts === 11'd300,
              "300 W limit sheds TV and Heater (300 W active, overload=1)");
        verify_display_value(300, "shed state displays 00000300");

        // 7. Partial restoration (300 W -> 600 W): TV restores after RESTORE_CYCLES while Heater stays off and overload=1
        apply_switches({1'b0, LIMIT_600W, 4'b1111});
        check(led === 6'b110011 && dut.supplied_watts === 11'd300,
              "partial restoration starts: led[5]=1, led[4]=1, active stays 0011");

        // Wait up to one cycle before exact restoration deadline (RESTORE_CYCLES - 1 after detection edge)
        step_cycles(RESTORE_CYCLES - 1);
        check(led === 6'b110011 && dut.supplied_watts === 11'd300,
              "just before restoration deadline: still waiting");
        step_cycles(1);
        check(led === 6'b010111 && dut.supplied_watts === 11'd600,
              "partial restoration completes: TV active, overload remains 1, restoring=0");
        verify_display_value(600, "post partial restoration displays 00000600");

        // 8. Cancellation of pending restoration (600 W -> 1200 W -> back to 600 W mid-delay)
        apply_switches({1'b0, LIMIT_1200W, 4'b1111});
        check(led === 6'b100111 && dut.supplied_watts === 11'd600,
              "Heater restoration starts: led[5]=1, overload=0");
        step_cycles(5);
        check(led === 6'b100111, "Heater restoration still pending mid-delay");
        apply_switches({1'b0, LIMIT_600W, 4'b1111});
        check(led === 6'b010111 && dut.supplied_watts === 11'd600,
              "restoration cancelled when capacity drops back to 600 W");
        step_cycles(RESTORE_CYCLES);
        check(led === 6'b010111, "cancelled Heater stays OFF past old deadline");

        // 9. Complete restoration (600 W -> 1200 W) and verify energy tick during restoration uses 600 W
        apply_switches({1'b0, LIMIT_1200W, 4'b1111});
        check(led === 6'b100111, "Heater restoration restarts cleanly at 1200 W");
        step_cycles(RESTORE_CYCLES - 1);
        check(led === 6'b100111, "Heater still OFF one cycle before deadline");
        step_cycles(1);
        check(led === 6'b001111 && dut.supplied_watts === 11'd1100,
              "full restoration completes: all 4 loads active (1100 W)");

        // 10. Energy accumulation over multiple 1-second ticks and SW6 display mode selection
        energy_before = dut.energy_ws;
        step_cycles(CLK_HZ);
        energy_after = dut.energy_ws;
        check((energy_after - energy_before) == 1100,
              "energy increments by 1100 Ws after one CLK_HZ period");

        step_cycles(CLK_HZ * 2);
        check((dut.energy_ws - energy_after) == 2200,
              "energy increments by 2200 Ws over two more periods");

        // Switch SW6=1 to display energy in watt-seconds
        apply_switches({1'b1, LIMIT_1200W, 4'b1111});
        // Wait right after a tick_1s or align safely: check display matches current dut.energy_ws
        @(negedge dut.tick_1s);
        #2;
        verify_display_value(dut.energy_ws, "SW6=1 displays accumulated energy_ws on 7-seg");

        // Switch SW6=0 back to power display
        apply_switches({1'b0, LIMIT_1200W, 4'b1111});
        verify_display_value(1100, "SW6=0 returns to supplied power 00001100");

        // 11. Energy accumulation during load shedding (reduce to 300 W)
        apply_switches({1'b0, LIMIT_300W, 4'b1111});
        energy_before = dut.energy_ws;
        step_cycles(CLK_HZ);
        check((dut.energy_ws - energy_before) == 300,
              "energy accumulates 300 Ws/s during load shedding");

        // Verify energy accumulation during pending restoration (300 W -> 1200 W):
        // Align right after a tick_1s so the next tick occurs while restoration is pending,
        // wait: DEBOUNCE_CYCLES+3 = 7, RESTORE_CYCLES = 200, CLK_HZ = 400;
        // Let's wait until 15 cycles before next tick_1s so tick fires mid-restoration!
        while (dut.u_clock_enable.count !== (CLK_HZ - 15)) @(posedge clk);
        apply_switches({1'b0, LIMIT_1200W, 4'b1111}); // takes 7 cycles -> count at CLK_HZ-8, restoring=1
        energy_before = dut.energy_ws;
        step_cycles(10); // tick_1s fires during pending restoration while active=0011 (300 W)
        check(led[5] === 1'b1 && (dut.energy_ws - energy_before) == 300,
              "energy during pending restoration accumulates active 300 W (not allowed 1100 W)");
        // Wait for restoration to complete
        step_cycles(RESTORE_CYCLES - 10);
        check(led === 6'b001111, "restoration completes after tick check");

        // 12. Reset during pending restoration and recovery after reset
        apply_switches({1'b0, LIMIT_300W, 4'b1111}); // shed TV and Heater
        apply_switches({1'b0, LIMIT_1200W, 4'b1111}); // start restoration (active=0011, restoring=1)
        check(led === 6'b100011 && dut.energy_ws > 27'd0,
              "pre-reset: restoration pending and energy non-zero");
        verify_display_value(300, "during pending restoration power display stays 00000300");

        @(negedge clk);
        btnC = 1'b1;
        step_cycles(2); // 2-FF synchronizer asserts dut.reset
        check(dut.reset === 1'b1, "btnC synchronizes to reset after two edges");
        step_cycles(1);
        check(led === 6'b000000 && dut.energy_ws === 27'd0 && an === 8'hFF && seg === 7'h7F,
              "reset during restoration clears active loads, timer, energy, and display");

        // Release btnC while switches remain 1200W/1111 -> should re-debounce and start immediately (shed history cleared!)
        @(negedge clk);
        btnC = 1'b0;
        step_cycles(2); // release synchronizer
        check(dut.reset === 1'b0 && led === 6'b000000, "reset releases cleanly");
        step_cycles(DEBOUNCE_CYCLES + 1); // switches_clean updates + controller samples
        check(led === 6'b001111 && dut.supplied_watts === 11'd1100,
              "post-reset recovery clears shed history and enables allowed loads");
        verify_display_value(1100, "post-reset power display 00001100");

        // 13. Reset during normal operation with SW6=1 energy mode
        apply_switches({1'b1, LIMIT_600W, 4'b0111}); // 600 W active, energy display
        step_cycles(CLK_HZ);
        check(dut.energy_ws >= 27'd600, "energy accumulated before normal-operation reset");
        @(negedge clk);
        btnC = 1'b1;
        step_cycles(3);
        check(led === 6'b000000 && dut.energy_ws === 27'd0,
              "reset during normal operation clears energy and LEDs");
        @(negedge clk);
        btnC = 1'b0;
        step_cycles(DEBOUNCE_CYCLES + 3);
        check(led === 6'b000111 && dut.supplied_watts === 11'd600,
              "clean recovery after normal-operation reset");

        $display("========================================");
        $display("tb_top functional checks : %0d passed, %0d failed", passed, failed);
        $display("tb_top safety checks     : %0d passed, %0d failed",
                 safety_checks - safety_failures, safety_failures);
        $display("========================================");

        if (failed != 0 || safety_failures != 0 || passed == 0) begin
            $fatal(1, "COMPLETE SYSTEM VERIFICATION FAILED");
        end
        $finish;
    end

endmodule
