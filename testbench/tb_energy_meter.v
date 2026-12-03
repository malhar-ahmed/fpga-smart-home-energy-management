`timescale 1ns/1ps

module tb_energy_meter;
    reg clk = 0;
    reg reset = 1;
    reg tick_1s = 0;
    reg [10:0] supplied_watts = 0;
    wire [26:0] energy_ws;

    energy_meter dut (
        .clk(clk), .reset(reset), .tick_1s(tick_1s),
        .supplied_watts(supplied_watts), .energy_ws(energy_ws)
    );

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

    task drive(input rst, input tick, input [10:0] watts);
        begin
            @(negedge clk);
            reset = rst;
            tick_1s = tick;
            supplied_watts = watts;
            step(1);
        end
    endtask

    initial begin
        $dumpfile("build/energy_meter.vcd");
        $dumpvars(0, tb_energy_meter);

        step(1);
        check(energy_ws === 27'd0, "initial reset");
        drive(0, 0, 100);
        check(energy_ws === 27'd0, "no tick means no accumulation");
        drive(0, 1, 100);
        check(energy_ws === 27'd100, "adds 100 Ws");
        drive(0, 1, 500);
        check(energy_ws === 27'd600, "adds different supplied power");
        drive(0, 1, 0);
        check(energy_ws === 27'd600, "zero watts on a tick");
        drive(0, 0, 1100);
        check(energy_ws === 27'd600, "holds accumulated energy without tick");
        drive(1, 1, 1100);
        check(energy_ws === 27'd0, "reset has priority over tick");

        // Reach the limit through the public inputs.
        drive(0, 1, 1100);
        step(90_908);
        check(energy_ws === 27'd99_999_900, "accumulates just below the cap");
        drive(0, 1, 100);
        check(energy_ws === 27'd99_999_999, "crossing the limit clamps the sum");
        drive(0, 1, 2047);
        check(energy_ws === 27'd99_999_999, "stays saturated at maximum input");
        step(2);
        check(energy_ws === 27'd99_999_999, "repeated ticks cannot wrap");
        drive(1, 1, 100);
        check(energy_ws === 27'd0, "reset clears saturation");
        drive(0, 1, 200);
        check(energy_ws === 27'd200, "accumulates again after reset");

        $display("tb_energy_meter: %0d passed, %0d failed", passed, failed);
        if (failed != 0)
            $fatal(1, "Checks failed");
        $finish;
    end
endmodule
