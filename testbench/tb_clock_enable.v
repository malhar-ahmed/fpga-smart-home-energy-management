`timescale 1ns/1ps

module tb_clock_enable;
    reg clk = 0;
    reg reset = 1;
    wire tick_1s;
    wire tick_two;
    wire tick_one;
    integer cycle;

    clock_enable #(.CLK_HZ(10)) dut (.clk(clk), .reset(reset), .tick_1s(tick_1s));
    clock_enable #(.CLK_HZ(2)) two (.clk(clk), .reset(reset), .tick_1s(tick_two));
    clock_enable #(.CLK_HZ(1)) one (.clk(clk), .reset(reset), .tick_1s(tick_one));

    integer passed = 0;
    integer failed = 0;
    always #5 clk = ~clk;

    task check(input condition, input [8*72-1:0] label_text);
        begin
            if (condition === 1'b1)
                passed = passed + 1;
            else begin
                failed = failed + 1;
                $display("FAIL at %0t: %0s", $time, label_text);
            end
        end
    endtask

    task step(input integer cycles);
        begin
            repeat (cycles) @(posedge clk);
            #1;
        end
    endtask

    initial begin
        $dumpfile("build/clock_enable.vcd");
        $dumpvars(0, tb_clock_enable);

        step(1);
        check({tick_1s, tick_two, tick_one} === 3'b000, "initial reset");
        @(negedge clk) reset = 0;
        for (cycle = 1; cycle <= 34; cycle = cycle + 1) begin
            step(1);
            check(tick_1s === (cycle % 10 == 0), "period 10 and one-cycle pulse");
            check(tick_two === (cycle % 2 == 0), "period 2 and one-cycle pulse");
            check(tick_one === 1'b1, "period 1 enables every edge");
        end

        @(negedge clk) reset = 1;
        step(1);
        check({tick_1s, tick_two, tick_one} === 3'b000, "reset mid-period clears all enables");
        @(negedge clk) reset = 0;
        for (cycle = 1; cycle <= 12; cycle = cycle + 1) begin
            step(1);
            check(tick_1s === (cycle % 10 == 0), "full interval after reset");
        end

        $display("tb_clock_enable: %0d passed, %0d failed", passed, failed);
        if (failed != 0)
            $fatal(1, "Checks failed");
        $finish;
    end
endmodule
