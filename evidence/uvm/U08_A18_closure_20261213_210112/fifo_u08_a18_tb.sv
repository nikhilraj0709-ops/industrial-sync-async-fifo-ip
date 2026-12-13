`timescale 1ns/1ps

module fifo_u08_a18_tb;

    localparam int WIDTH = 8;
    localparam int DEPTH = 16;

    logic clk = 0;
    logic rst_n = 0;

    logic wr_en = 0;
    logic rd_en = 0;

    logic [7:0] wr_data = 0;
    logic [7:0] rd_data;

    logic rd_valid;
    logic full, empty;
    logic almost_full, almost_empty;
    logic overflow, underflow;

    logic [4:0] occupancy;

    int scenarios = 0;
    int checks = 0;
    int discarded_words = 0;
    int fresh_comparisons = 0;

    bit [DEPTH:0] reset_levels = '0;

    sync_fifo #(
        .DATA_WIDTH(WIDTH),
        .DEPTH(DEPTH)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wr_en),
        .wr_data(wr_data),
        .rd_en(rd_en),
        .rd_data(rd_data),
        .rd_valid(rd_valid),
        .full(full),
        .empty(empty),
        .almost_full(almost_full),
        .almost_empty(almost_empty),
        .overflow(overflow),
        .underflow(underflow),
        .occupancy(occupancy)
    );

    sync_fifo_assertions #(
        .WIDTH(WIDTH),
        .DEPTH(DEPTH)
    ) sva_checker (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wr_en),
        .rd_en(rd_en),
        .rd_data(rd_data),
        .rd_valid(rd_valid),
        .full(full),
        .empty(empty),
        .almost_full(almost_full),
        .almost_empty(almost_empty),
        .overflow(overflow),
        .underflow(underflow),
        .occupancy(occupancy)
    );

    always #5 clk = ~clk;

    task automatic verify(
        input logic condition,
        input string message
    );

        checks++;

        if (condition !== 1'b1)
            $fatal(1,"A18 CHECK FAILED: %s",message);

    endtask

    task automatic cycle(
        input bit w,
        input bit r,
        input logic [7:0] data
    );

        @(negedge clk);

        wr_en = w;
        rd_en = r;
        wr_data = data;

        @(posedge clk);
        #2ps;

    endtask

    task automatic check_reset_state;

        verify(occupancy == 0,"Reset occupancy");
        verify(empty == 1,"Reset empty");
        verify(full == 0,"Reset full");
        verify(rd_valid == 0,"Reset read valid");
        verify(rd_data == 0,"Reset read data");
        verify(overflow == 0,"Reset overflow");
        verify(underflow == 0,"Reset underflow");
        verify(almost_empty == 1,"Reset almost empty");
        verify(almost_full == 0,"Reset almost full");

    endtask

    task automatic reset_scenario(
        input int level,
        input int iteration
    );

        logic [7:0] fresh_data;
        int hits_before;

        // Prepare the requested occupancy.

        for (int i=0; i<level; i++)
            cycle(1,0,8'(i));

        verify(
            occupancy == level,
            "Pre-reset occupancy"
        );

        reset_levels[level] = 1'b1;

        discarded_words += level;

        hits_before = sva_checker.hits[18];

        // Activate the exact original A18 antecedent.

        @(negedge clk);

        rst_n = 0;
        wr_en = 1;
        rd_en = 1;
        wr_data = 8'hEE;

        @(posedge clk);
        #2ps;

        check_reset_state();

        verify(
            sva_checker.hits[18] == hits_before + 1,
            "Original A18 activation counter"
        );

        // Allow the non-overlapping SVA consequent
        // to be evaluated on the following edge.

        @(negedge clk);

        wr_en = 0;
        rd_en = 0;

        @(posedge clk);
        #2ps;

        check_reset_state();

        verify(
            sva_checker.failures == 0,
            "Original SVA failures"
        );

        // Release reset with requests inactive.

        @(negedge clk);

        rst_n = 1;

        @(posedge clk);
        #2ps;

        check_reset_state();

        // Old FIFO data must not be readable.

        cycle(0,1,0);

        verify(rd_valid == 0,"No stale read valid");
        verify(underflow == 1,"Empty read rejected");
        verify(occupancy == 0,"Empty after reset");

        // Write and read fresh post-reset data.

        fresh_data = 8'h80 + 8'(iteration);

        cycle(1,0,fresh_data);

        verify(occupancy == 1,"Fresh write accepted");
        verify(overflow == 0,"Fresh write overflow");

        cycle(0,1,0);

        verify(rd_valid == 1,"Fresh read valid");
        verify(rd_data == fresh_data,"Fresh data match");
        verify(occupancy == 0,"Fresh data drained");
        verify(underflow == 0,"Fresh read underflow");

        fresh_comparisons++;

        cycle(0,0,0);

        scenarios++;

        $display(
            "A18_CASE=%0d LEVEL=%0d ITERATION=%0d RESULT=PASS",
            scenarios,level,iteration
        );

    endtask

    initial begin

        repeat (3) @(posedge clk);

        @(negedge clk);
        rst_n = 1;

        @(posedge clk);
        #2ps;

        check_reset_state();

        for (int iteration=0; iteration<10; iteration++) begin

            for (int level=0; level<=DEPTH; level++)
                reset_scenario(level,iteration);

        end

        repeat (3) @(posedge clk);
        #2ps;

        verify(scenarios == 170,"Scenario count");

        verify(
            sva_checker.hits[18] == 170,
            "Total A18 activation count"
        );

        verify(
            &reset_levels,
            "All reset occupancy levels"
        );

        verify(
            discarded_words == 1360,
            "Discarded data accounting"
        );

        verify(
            fresh_comparisons == 170,
            "Fresh data comparison count"
        );

        verify(
            sva_checker.failures == 0,
            "Final assertion failure count"
        );

        $display("A18_SCENARIOS=%0d",scenarios);

        $display(
            "A18_ACTIVATIONS=%0d",
            sva_checker.hits[18]
        );

        $display(
            "A18_OCCUPANCY_LEVELS=%0d/17",
            $countones(reset_levels)
        );

        $display("A18_INDEPENDENT_CHECKS=%0d",checks);

        $display(
            "A18_DISCARDED_WORDS=%0d",
            discarded_words
        );

        $display(
            "A18_FRESH_DATA_COMPARISONS=%0d",
            fresh_comparisons
        );

        $display(
            "A18_ASSERTION_FAILURES=%0d",
            sva_checker.failures
        );

        $display("A18_STALE_DATA_CHECK=PASS");
        $display("A18_RESET_PRIORITY=PASS");
        $display("A18_RESULT=PASS");

        $finish;

    end

    initial begin
        #1000000;
        $fatal(1,"A18 watchdog timeout");
    end

endmodule
