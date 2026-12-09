`timescale 1ns/1ps

module sync_fifo_assertion_tb;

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

    logic [31:0] seed = 32'hCAFE2026;

    int random_cycles = 0;
    int scoreboard_checks = 0;
    int scoreboard_errors = 0;

    logic [7:0] model[$];
    logic [7:0] expected_data = 0;

    bit expected_read;
    bit expected_write;

    bit [16:0] occupancy_seen = 0;
    bit [11:0] request_state_seen = 0;

    int state_class;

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

    // Native SystemVerilog functional coverage

    covergroup fifo_cg;

        option.per_instance = 1;

        cp_occupancy: coverpoint occupancy {
            bins levels[] = {[0:16]};
        }

        cp_request: coverpoint {wr_en,rd_en} {
            bins idle       = {2'b00};
            bins read_only  = {2'b01};
            bins write_only = {2'b10};
            bins concurrent = {2'b11};
        }

        cp_state: coverpoint state_class {
            bins empty_state   = {0};
            bins partial_state = {1};
            bins full_state    = {2};
        }

        request_state_cross:
            cross cp_request, cp_state;

        cp_overflow: coverpoint overflow {
            bins inactive = {0};
            bins active   = {1};
        }

        cp_underflow: coverpoint underflow {
            bins inactive = {0};
            bins active   = {1};
        }

        cp_read_valid: coverpoint rd_valid {
            bins inactive = {0};
            bins active   = {1};
        }

    endgroup

    fifo_cg coverage_model = new();

    function automatic logic [31:0] next_random();

        logic [31:0] x;

        x = seed;
        x = x ^ (x << 13);
        x = x ^ (x >> 17);
        x = x ^ (x << 5);

        seed = x;

        return x;

    endfunction

    task automatic verify(input logic condition);

        scoreboard_checks++;

        if (condition !== 1'b1) begin

            scoreboard_errors++;

            $error(
                "Independent scoreboard mismatch at %0t",
                $time
            );

        end

    endtask

    task automatic cycle(
        input bit w,
        input bit r,
        input logic [7:0] data
    );

        int old_size;

        @(negedge clk);

        wr_en = w;
        rd_en = r;
        wr_data = data;

        old_size = model.size();

        if (old_size == 0)
            state_class = 0;
        else if (old_size == DEPTH)
            state_class = 2;
        else
            state_class = 1;

        request_state_seen[
            state_class*4 + int'({w,r})
        ] = 1'b1;

        expected_read = r && old_size > 0;

        expected_write =
            w && (old_size < DEPTH || expected_read);

        if (expected_read)
            expected_data = model.pop_front();

        if (expected_write)
            model.push_back(data);

        @(posedge clk);
        #1;

        verify(rd_data === expected_data);
        verify(rd_valid === expected_read);
        verify(occupancy == model.size());
        verify(overflow === (w && !expected_write));
        verify(underflow === (r && !expected_read));

        occupancy_seen[model.size()] = 1'b1;

        coverage_model.sample();

    endtask

    task automatic reset_fifo(
        input bit active_requests
    );

        @(negedge clk);

        rst_n = 0;
        wr_en = active_requests;
        rd_en = active_requests;

        model.delete();
        expected_data = 0;

        repeat (3) @(posedge clk);
        #1;

        verify(occupancy == 0);
        verify(rd_data == 0);
        verify(!rd_valid);

        @(negedge clk);

        wr_en = 0;
        rd_en = 0;
        rst_n = 1;

    endtask

    // Exercise all four request combinations
    // from each occupancy state.

    task automatic prepare_state(input int target);

        while (model.size() > target)
            cycle(0,1,8'h00);

        while (model.size() < target)
            cycle(1,0,8'h5A);

    endtask

    logic [31:0] random_word;

    real native_coverage;

    initial begin

        reset_fifo(0);

        $display("TEST: Complete request-state cross");

        for (int s=0; s<3; s++) begin

            for (int op=0; op<4; op++) begin

                case (s)

                    0: prepare_state(0);
                    1: prepare_state(DEPTH/2);
                    2: prepare_state(DEPTH);

                endcase

                cycle(op[1],op[0],8'hA5);

            end

        end

        $display("TEST: Full occupancy sweep");

        prepare_state(0);
        prepare_state(DEPTH);
        prepare_state(0);

        $display("TEST: Reset priority");

        prepare_state(DEPTH);
        reset_fifo(1);

        $display("TEST: Randomized assertion stress");

        repeat (20000) begin

            random_word = next_random();

            cycle(
                random_word[0],
                random_word[1],
                random_word[15:8]
            );

            random_cycles++;

        end

        prepare_state(0);

        cycle(0,0,8'h00);
        cycle(0,0,8'h00);

        // Allow pending SVA obligations to complete.

        @(negedge clk);
        wr_en = 0;
        rd_en = 0;

        repeat (3) @(posedge clk);
        #2;

        sva_checker.report_results();

        native_coverage =
            coverage_model.get_inst_coverage();

        $display("========================================");
        $display("FIFO ASSERTION AND COVERAGE SUMMARY");
        $display("========================================");

        $display(
            "SCOREBOARD_CHECKS=%0d",
            scoreboard_checks
        );

        $display(
            "SCOREBOARD_ERRORS=%0d",
            scoreboard_errors
        );

        $display(
            "RANDOM_CYCLES=%0d",
            random_cycles
        );

        $display(
            "OCCUPANCY_LEVELS=%0d",
            $countones(occupancy_seen)
        );

        $display(
            "REQUEST_STATE_BINS=%0d",
            $countones(request_state_seen)
        );

        $display(
            "NATIVE_FUNCTIONAL_COVERAGE=%0.2f",
            native_coverage
        );

        if (
            scoreboard_errors == 0 &&
            random_cycles == 20000 &&
            (&occupancy_seen) &&
            (&request_state_seen) &&
            native_coverage >= 99.999
        ) begin

            $display("FIFO_SVA_RESULT=PASS");
            $finish;

        end else begin

            $display("FIFO_SVA_RESULT=FAIL");
            $fatal(1,"Coverage or scoreboard failure");

        end

    end

    initial begin

        #2000000;
        $fatal(1,"Assertion simulation watchdog timeout");

    end

endmodule
