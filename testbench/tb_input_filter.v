`timescale 1ns/1ps

module tb_input_filter;
    reg clk = 0;
    reg reset_btn = 0;
    reg [6:0] switches_raw = 0;
    wire reset;
    wire [6:0] switches_clean;
    wire [6:0] switches_one;

    input_filter #(.DEBOUNCE_CYCLES(5)) dut (
        .clk(clk), .reset_btn(reset_btn), .switches_raw(switches_raw),
        .reset(reset), .switches_clean(switches_clean)
    );
    input_filter #(.DEBOUNCE_CYCLES(1)) single_sample (
        .clk(clk), .reset_btn(reset_btn), .switches_raw(switches_raw),
        .reset(), .switches_clean(switches_one)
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

    initial begin
        $dumpfile("build/input_filter.vcd");
        $dumpvars(0, tb_input_filter);

        step(1);
        check(reset === 1'b1 && switches_clean === 7'b0, "startup reset");
        step(1);
        check(reset === 1'b0, "startup reset releases after two edges");

        @(negedge clk) switches_raw = 7'h55;
        step(2);
        check(switches_one === 7'b0, "one-sample filter still synchronizing");
        step(1);
        check(switches_one === 7'h55, "one-sample filter accepts first sample");
        step(3);
        check(switches_clean === 7'b0, "four stable samples are insufficient");
        step(1);
        check(switches_clean === 7'h55, "accepts on fifth stable sample");

        @(negedge clk) switches_raw = 7'h2a;
        step(2);
        @(negedge clk) switches_raw = 7'h55;
        step(7);
        check(switches_clean === 7'h55, "rejects short switch transition");

        @(negedge clk) switches_raw = 7'h16;
        step(4);
        check(switches_clean === 7'h55, "holds through first bounce");
        @(negedge clk) switches_raw = 7'h2a;
        step(2);
        check(switches_clean === 7'h55, "holds through old candidate's remaining samples");
        @(negedge clk) switches_raw = 7'h63;
        step(6);
        check(switches_clean === 7'h55, "restart debounce when vector changes");
        step(1);
        check(switches_clean === 7'h63, "accepts multiple changed bits together");

        @(negedge clk) reset_btn = 1;
        step(1);
        check(reset === 1'b0, "reset assertion takes two edges");
        step(1);
        check(reset === 1'b1 && switches_clean === 7'h63, "reset synchronized");
        step(1);
        check(switches_clean === 7'b0, "synchronized reset clears clean switches");
        @(negedge clk) reset_btn = 0;
        step(1);
        check(reset === 1'b1, "reset release takes two edges");
        step(1);
        check(reset === 1'b0 && switches_clean === 7'b0, "clean switches held at reset");
        step(4);
        check(switches_clean === 7'b0, "held switches must debounce again");
        step(1);
        check(switches_clean === 7'h63, "held switches accepted after reset");

        $display("tb_input_filter: %0d passed, %0d failed", passed, failed);
        if (failed != 0)
            $fatal(1, "Checks failed");
        $finish;
    end
endmodule
