`timescale 1ns/1ps

module tb_load_controller;
    localparam RESTORE_CYCLES = 5;
    localparam LIMIT_300W = 2'b00;
    localparam LIMIT_600W = 2'b01;
    localparam LIMIT_1200W = 2'b11;

    reg clk = 1'b0;
    reg reset = 1'b1;
    reg [3:0] requests;
    reg [1:0] limit_sel;
    wire [3:0] allowed;
    wire overload;
    wire [10:0] limit_watts;
    wire [3:0] active;
    wire restoring;
    wire [10:0] supplied_watts;
    wire [3:0] active_one_cycle;
    wire restoring_one_cycle;

    integer passed = 0;
    integer failed = 0;
    integer safety_checks = 0;
    integer safety_failures = 0;

    always #5 clk = ~clk;

    power_logic allocator (
        .requests(requests),
        .limit_sel(limit_sel),
        .requested_watts(),
        .limit_watts(limit_watts),
        .allowed(allowed),
        .allowed_watts(),
        .overload(overload)
    );

    load_controller #(.RESTORE_CYCLES(RESTORE_CYCLES)) dut (
        .clk(clk), .reset(reset), .requests(requests), .allowed(allowed),
        .overload(overload), .active(active), .restoring(restoring)
    );

    load_controller #(.RESTORE_CYCLES(1)) dut_one_cycle (
        .clk(clk), .reset(reset), .requests(requests), .allowed(allowed),
        .overload(overload), .active(active_one_cycle),
        .restoring(restoring_one_cycle)
    );

    power_calc actual_power (.loads(active), .watts(supplied_watts));

    // Inputs are driven on falling edges and are stable here. Sample the
    // registered outputs after the nonblocking assignments have taken effect.
    always @(posedge clk) begin
        #1;
        safety_checks = safety_checks + 1;
        if (((active & ~allowed) !== 4'b0000) ||
            ((active & ~requests) !== 4'b0000) ||
            ((active_one_cycle & ~allowed) !== 4'b0000) ||
            ((active_one_cycle & ~requests) !== 4'b0000) ||
            ((supplied_watts <= limit_watts) !== 1'b1)) begin
            safety_failures = safety_failures + 1;
            $display("FAIL safety at %0t: active=%b one_cycle=%b requests=%b allowed=%b supplied=%0d W limit=%0d W",
                     $time, active, active_one_cycle, requests, allowed,
                     supplied_watts, limit_watts);
        end
    end

    task check_outputs;
        input string label;
        input [3:0] expected_active;
        input expected_restoring;
        input [3:0] actual_active;
        input actual_restoring;
        begin
            if ({actual_active, actual_restoring} ===
                {expected_active, expected_restoring}) begin
                passed = passed + 1;
                $display("PASS %s", label);
            end else begin
                failed = failed + 1;
                $display("FAIL %s at %0t: active=%b restoring=%b, expected %b/%b",
                         label, $time, actual_active, actual_restoring,
                         expected_active, expected_restoring);
            end
        end
    endtask

    task check_next_edge;
        input string label;
        input [3:0] expected_active;
        input expected_restoring;
        begin
            @(posedge clk);
            #2;
            check_outputs(label, expected_active, expected_restoring, active, restoring);
        end
    endtask

    task step;
        input [3:0] next_requests;
        input [1:0] next_limit;
        input string label;
        input [3:0] expected_active;
        input expected_restoring;
        begin
            @(negedge clk);
            reset = 1'b0;
            requests = next_requests;
            limit_sel = next_limit;
            check_next_edge(label, expected_active, expected_restoring);
        end
    endtask

    task check_wait;
        input [3:0] expected_active;
        integer cycle;
        begin
            for (cycle = 1; cycle < RESTORE_CYCLES; cycle = cycle + 1)
                check_next_edge($sformatf("still waiting after full cycle %0d", cycle),
                                expected_active, 1'b1);
        end
    endtask

    initial begin
        $timeformat(-9, 0, " ns", 0);
        $dumpfile("build/load_controller.vcd");
        $dumpvars(0, tb_load_controller);

        // Drive the allocator after its combinational block starts at time zero.
        #1;
        requests = 4'b1111;
        limit_sel = LIMIT_1200W;
        check_next_edge("reset clears active outputs with all loads permitted", 4'b0000, 0);
        step(4'b0001, LIMIT_300W, "new light starts at the next edge", 4'b0001, 0);
        step(4'b1111, LIMIT_300W, "only the two permitted requests are active", 4'b0011, 0);
        step(4'b1111, LIMIT_1200W, "never-shed TV and heater start as soon as allowed", 4'b1111, 0);
        step(4'b1111, LIMIT_300W, "shed TV and heater at the next edge", 4'b0011, 0);
        step(4'b1111, LIMIT_600W, "start waiting for TV while heater is disallowed", 4'b0011, 1);
        check_outputs("one-cycle setting waits on detection edge", 4'b0011, 1,
                      active_one_cycle, restoring_one_cycle);
        check_wait(4'b0011);
        check_next_edge("TV returns after exactly five full cycles", 4'b0111, 0);
        if (overload === 1'b1 && allowed === 4'b0111) begin
            passed = passed + 1;
            $display("PASS partial restoration with overload high and heater disallowed");
        end else begin
            failed = failed + 1;
            $display("FAIL expected overload high and heater disallowed after TV return");
        end

        step(4'b1111, LIMIT_1200W, "start waiting for heater", 4'b0111, 1);
        check_next_edge("heater timer is running", 4'b0111, 1);
        step(4'b1111, LIMIT_600W, "cancel when heater loses eligibility", 4'b0111, 0);
        repeat (RESTORE_CYCLES)
            check_next_edge("ineligible heater stays off after cancellation", 4'b0111, 0);
        step(4'b1111, LIMIT_1200W, "heater starts a fresh delay", 4'b0111, 1);
        check_wait(4'b0111);
        check_next_edge("heater returns at the fresh deadline", 4'b1111, 0);

        step(4'b1111, LIMIT_300W, "shed TV and heater again", 4'b0011, 0);
        step(4'b1111, LIMIT_600W, "start a TV-only timer", 4'b0011, 1);
        check_next_edge("five-cycle setting still waits after one full cycle", 4'b0011, 1);
        check_outputs("one-cycle setting restores after exactly one full cycle", 4'b0111, 0,
                      active_one_cycle, restoring_one_cycle);
        repeat (RESTORE_CYCLES - 2)
            check_next_edge("TV waits through the earlier interval", 4'b0011, 1);
        step(4'b1111, LIMIT_1200W, "heater joins on TV deadline and restarts timing", 4'b0011, 1);
        check_wait(4'b0011);
        check_next_edge("TV and heater restore together after the fresh delay", 4'b1111, 0);

        step(4'b1111, LIMIT_300W, "shed both loads for request cancellation test", 4'b0011, 0);
        step(4'b1111, LIMIT_1200W, "begin timing both shed loads", 4'b0011, 1);
        check_next_edge("both loads remain off during the delay", 4'b0011, 1);
        step(4'b1011, LIMIT_1200W, "withdraw TV and restart the heater timer", 4'b0011, 1);
        check_wait(4'b0011);
        check_next_edge("restore heater only, with TV request off", 4'b1011, 0);
        step(4'b1111, LIMIT_1200W, "new TV request starts immediately", 4'b1111, 0);
        step(4'b1110, LIMIT_1200W, "turn off the light when its request is withdrawn", 4'b1110, 0);

        step(4'b1111, LIMIT_1200W, "light starts for the unrelated change test", 4'b1111, 0);
        step(4'b1111, LIMIT_300W, "shed TV and heater before unrelated change test", 4'b0011, 0);
        step(4'b1111, LIMIT_600W, "TV is the only restoration candidate", 4'b0011, 1);
        step(4'b0110, LIMIT_600W, "withdraw light and ineligible heater while TV waits", 4'b0010, 1);
        step(4'b0111, LIMIT_600W, "new light request starts while TV keeps waiting", 4'b0011, 1);
        repeat (RESTORE_CYCLES - 3)
            check_next_edge("unrelated request change preserves elapsed time", 4'b0011, 1);
        check_next_edge("TV returns at the original deadline", 4'b0111, 0);

        step(4'b1111, LIMIT_1200W, "heater is now a new request", 4'b1111, 0);
        step(4'b1111, LIMIT_300W, "shed loads before resetting during restoration", 4'b0011, 0);
        step(4'b1111, LIMIT_1200W, "start delay before reset", 4'b0011, 1);
        @(negedge clk);
        reset = 1'b1;
        #1;
        check_outputs("synchronous reset leaves outputs stable until the edge", 4'b0011, 1,
                      active, restoring);
        check_next_edge("reset clears active outputs and pending restoration", 4'b0000, 0);
        step(4'b1111, LIMIT_1200W, "after reset all allowed requests start immediately", 4'b1111, 0);

        $display("Controller checks: %0d passed, %0d failed", passed, failed);
        $display("Safety checks: %0d passed, %0d failed",
                 safety_checks - safety_failures, safety_failures);
        if (failed != 0 || safety_failures != 0)
            $fatal(1, "Load controller verification failed");
        $finish;
    end
endmodule
