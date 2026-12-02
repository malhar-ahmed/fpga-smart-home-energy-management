`timescale 1ns/1ps

module tb_power_logic;

    reg [3:0] requests;
    reg [1:0] limit_sel;

    wire [10:0] requested_watts;
    wire [10:0] limit_watts;
    wire [3:0] allowed;
    wire [10:0] allowed_watts;
    wire overload;

    integer i, j, candidate;
    integer passed, failed;
    integer expected_requested;
    integer expected_limit;
    integer expected_allowed_watts;
    integer best_rank, candidate_rank;

    reg [3:0] expected_allowed;
    reg expected_overload;

    // Design Under Test
    power_logic dut (
        .requests(requests),
        .limit_sel(limit_sel),
        .requested_watts(requested_watts),
        .limit_watts(limit_watts),
        .allowed(allowed),
        .allowed_watts(allowed_watts),
        .overload(overload)
    );

    // Independent reference power calculation
    function integer calculate_power;
        input [3:0] mask;
        begin
            calculate_power = 0;

            if (mask[0])
                calculate_power = calculate_power + 100;

            if (mask[1])
                calculate_power = calculate_power + 200;

            if (mask[2])
                calculate_power = calculate_power + 300;

            if (mask[3])
                calculate_power = calculate_power + 500;
        end
    endfunction

    // Give higher priority to lower appliance bit numbers
    function integer priority_rank;
        input [3:0] mask;
        begin
            priority_rank = {
                mask[0], mask[1], mask[2], mask[3]
            };
        end
    endfunction

    initial begin

        // Generate waveform file
        $dumpfile("build/power_logic.vcd");
        $dumpvars(0, tb_power_logic);

        passed = 0;
        failed = 0;

        $display("========================================");
        $display(" SMART HOME POWER LOGIC TEST");
        $display("========================================");

        // Test all four power limits
        for (i = 0; i < 4; i = i + 1) begin

            // Test all sixteen appliance combinations
            for (j = 0; j < 16; j = j + 1) begin

                limit_sel = i;
                requests = j;

                // Calculate expected values
                expected_limit = 300 * (i + 1);
                expected_requested = calculate_power(requests);
                expected_overload =
                    (expected_requested > expected_limit);

                expected_allowed = 4'b0000;
                best_rank = -1;

                // Find the highest-priority feasible subset
                for (candidate = 0;
                     candidate < 16;
                     candidate = candidate + 1) begin

                    if (((candidate[3:0] & requests)
                          == candidate[3:0]) &&
                        (calculate_power(candidate[3:0])
                          <= expected_limit)) begin

                        candidate_rank =
                            priority_rank(candidate[3:0]);

                        if (candidate_rank > best_rank) begin
                            best_rank = candidate_rank;
                            expected_allowed = candidate[3:0];
                        end
                    end
                end

                expected_allowed_watts =
                    calculate_power(expected_allowed);

                // Allow combinational outputs to settle
                #10;

                // Automatically compare actual and expected values
                if (
                    (requested_watts !== expected_requested) ||
                    (limit_watts !== expected_limit) ||
                    (allowed !== expected_allowed) ||
                    (allowed_watts !== expected_allowed_watts) ||
                    (overload !== expected_overload) ||
                    (allowed_watts > limit_watts) ||
                    ((allowed & requests) !== allowed)
                ) begin

                    failed = failed + 1;

                    $display(
                        "FAIL: req=%b limit=%0d allowed=%b expected=%b",
                        requests, expected_limit,
                        allowed, expected_allowed
                    );

                end else begin

                    passed = passed + 1;

                    $display(
                        "PASS: req=%b limit=%0d requested=%0d allowed=%b watts=%0d overload=%b",
                        requests, limit_watts,
                        requested_watts, allowed,
                        allowed_watts, overload
                    );

                end
            end
        end

        $display("========================================");
        $display("Total tests : %0d", passed + failed);
        $display("Passed      : %0d", passed);
        $display("Failed      : %0d", failed);
        $display("========================================");

        if (failed == 0 && passed == 64) begin
            $display("ALL 64 TEST CASES PASSED");
            $finish;
        end else begin
            $fatal(1, "POWER LOGIC VERIFICATION FAILED");
        end

    end

endmodule
