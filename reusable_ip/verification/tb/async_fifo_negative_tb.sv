`timescale 1ns/1ps

module async_fifo_negative_tb;

    logic wr_clk = 0;
    logic rd_clk = 0;

    always #5 wr_clk = ~wr_clk;
    always #7 rd_clk = ~rd_clk;

    logic wr_rst_n = 0;
    logic rd_rst_n = 0;

    logic wr_en = 0;
    logic full = 0;
    logic overflow = 0;

    logic rd_en = 0;
    logic empty = 1;
    logic underflow = 0;
    logic rd_valid = 0;

    logic [7:0] rd_data = 0;

    async_fifo_assertions #(
        .WIDTH(8)
    ) checker_inst (
        .wr_clk(wr_clk),
        .wr_rst_n(wr_rst_n),
        .wr_en(wr_en),
        .full(full),
        .overflow(overflow),

        .rd_clk(rd_clk),
        .rd_rst_n(rd_rst_n),
        .rd_en(rd_en),
        .empty(empty),
        .underflow(underflow),
        .rd_valid(rd_valid),
        .rd_data(rd_data)
    );

    int detected_cases = 0;
    int missed_cases = 0;

    int previous_failures;

    task automatic reset_checker;

        @(negedge wr_clk);

        wr_rst_n = 0;
        wr_en = 0;
        full = 0;
        overflow = 0;

        @(negedge rd_clk);

        rd_rst_n = 0;
        rd_en = 0;
        empty = 1;
        underflow = 0;
        rd_valid = 0;
        rd_data = 0;

        repeat (4) @(negedge wr_clk);
        repeat (4) @(negedge rd_clk);

        @(negedge wr_clk);
        wr_rst_n = 1;

        @(negedge rd_clk);
        rd_rst_n = 1;

        repeat (3) @(negedge wr_clk);
        repeat (3) @(negedge rd_clk);

    endtask

    task automatic evaluate_case(input int id);

        int new_failures;

        new_failures =
            checker_inst.failures - previous_failures;

        if (new_failures > 0) begin

            detected_cases++;

            $display(
                "NC_RESULT ID=%0d DETECTED=1 FAILURES=%0d",
                id,new_failures
            );

        end else begin

            missed_cases++;

            $display(
                "NC_RESULT ID=%0d DETECTED=0 FAILURES=0",
                id
            );

        end

    endtask

    initial begin

        // ==================================
        // BASELINE: VALID IDLE BEHAVIOUR
        // ==================================

        reset_checker();

        previous_failures = checker_inst.failures;

        repeat (10) @(negedge wr_clk);
        repeat (10) @(negedge rd_clk);

        if (checker_inst.failures != previous_failures ||
            checker_inst.failures != 0)
            $fatal(1,"Clean baseline failed");

        $display("CLEAN_BASELINE=PASS");

        // ==================================
        // NC01: Missing overflow
        // ==================================

        reset_checker();

        previous_failures = checker_inst.failures;

        $display("NC_BEGIN=1");

        @(negedge wr_clk);

        full = 1;
        wr_en = 1;
        overflow = 0;

        repeat (3) @(negedge wr_clk);

        evaluate_case(1);

        $display("NC_END=1");

        // ==================================
        // NC02: Unexpected overflow
        // ==================================

        reset_checker();

        previous_failures = checker_inst.failures;

        $display("NC_BEGIN=2");

        @(negedge wr_clk);

        wr_en = 0;
        full = 0;
        overflow = 1;

        repeat (3) @(negedge wr_clk);

        evaluate_case(2);

        $display("NC_END=2");

        // ==================================
        // NC03: Missing underflow
        // ==================================

        reset_checker();

        previous_failures = checker_inst.failures;

        $display("NC_BEGIN=3");

        @(negedge rd_clk);

        rd_en = 1;
        empty = 1;
        underflow = 0;

        repeat (3) @(negedge rd_clk);

        evaluate_case(3);

        $display("NC_END=3");

        // ==================================
        // NC04: Unexpected underflow
        // ==================================

        reset_checker();

        previous_failures = checker_inst.failures;

        $display("NC_BEGIN=4");

        @(negedge rd_clk);

        rd_en = 0;
        empty = 1;
        underflow = 1;

        repeat (3) @(negedge rd_clk);

        evaluate_case(4);

        $display("NC_END=4");

        // ==================================
        // NC05: Missing read valid
        // ==================================

        reset_checker();

        previous_failures = checker_inst.failures;

        $display("NC_BEGIN=5");

        @(negedge rd_clk);

        rd_en = 1;
        empty = 0;
        rd_valid = 0;

        repeat (3) @(negedge rd_clk);

        evaluate_case(5);

        $display("NC_END=5");

        // ==================================
        // NC06: Unexpected read valid
        // ==================================

        reset_checker();

        previous_failures = checker_inst.failures;

        $display("NC_BEGIN=6");

        @(negedge rd_clk);

        rd_en = 0;
        empty = 1;
        rd_valid = 1;

        repeat (3) @(negedge rd_clk);

        evaluate_case(6);

        $display("NC_END=6");

        // ==================================
        // NC07: Illegal read data change
        // ==================================

        reset_checker();

        previous_failures = checker_inst.failures;

        $display("NC_BEGIN=7");

        @(negedge rd_clk);

        rd_en = 0;
        empty = 1;

        repeat (3) begin

            @(negedge rd_clk);

            rd_data = rd_data + 1'b1;

        end

        repeat (2) @(negedge rd_clk);

        evaluate_case(7);

        $display("NC_END=7");

        // ==================================
        // NC08: Conflicting read status
        // ==================================

        reset_checker();

        previous_failures = checker_inst.failures;

        $display("NC_BEGIN=8");

        @(negedge rd_clk);

        rd_valid = 1;
        underflow = 1;

        repeat (3) @(negedge rd_clk);

        evaluate_case(8);

        $display("NC_END=8");

        // ==================================
        // POST-INJECTION CLEAN BASELINE
        // ==================================

        reset_checker();

        previous_failures = checker_inst.failures;

        repeat (10) @(negedge wr_clk);
        repeat (10) @(negedge rd_clk);

        if (checker_inst.failures != previous_failures)
            $fatal(1,"Post-injection baseline failed");

        $display("POST_INJECTION_BASELINE=PASS");

        // ==================================
        // FINAL SUMMARY
        // ==================================

        $display("NEGATIVE_TEST_CASES=8");

        $display(
            "NEGATIVE_CASES_DETECTED=%0d",
            detected_cases
        );

        $display(
            "NEGATIVE_CASES_MISSED=%0d",
            missed_cases
        );

        $display(
            "EXPECTED_ASSERTION_FAILURE_EVENTS=%0d",
            checker_inst.failures
        );

        if (
            detected_cases != 8 ||
            missed_cases != 0
        ) begin

            $display("NEGATIVE_CONTROL_RESULT=FAIL");

            $fatal(1,"Negative control failed");

        end

        $display("NEGATIVE_CONTROL_RESULT=PASS");

        $finish;

    end

    initial begin

        #100000;

        $fatal(1,"Negative control watchdog timeout");

    end

endmodule
