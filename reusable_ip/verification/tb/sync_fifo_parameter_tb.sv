`timescale 1ns/1ps

module fifo_parameter_case #(
    parameter int ID = 1,
    parameter int WIDTH = 8,
    parameter int DEPTH = 16,
    parameter int AF_LEVEL = DEPTH-1,
    parameter int AE_LEVEL = 1,
    localparam int CW = $clog2(DEPTH+1)
)(
    output logic done = 0,
    output int total_checks = 0,
    output int total_errors = 0
);

    logic clk = 0;
    logic rst_n = 0;

    logic wr_en = 0;
    logic rd_en = 0;

    logic [WIDTH-1:0] wr_data = '0;
    logic [WIDTH-1:0] rd_data;

    logic rd_valid;
    logic full;
    logic empty;
    logic almost_full;
    logic almost_empty;
    logic overflow;
    logic underflow;

    logic [CW-1:0] occupancy;

    logic [WIDTH-1:0] model[$];
    logic [WIDTH-1:0] expected_data = '0;

    int unsigned seed;

    int random_cycles = 0;
    int full_replacements = 0;
    int empty_concurrent = 0;
    int overflow_events = 0;
    int underflow_events = 0;

    bit [DEPTH:0] occupancy_seen = '0;

    sync_fifo #(
        .DATA_WIDTH(WIDTH),
        .DEPTH(DEPTH),
        .ALMOST_FULL_LEVEL(AF_LEVEL),
        .ALMOST_EMPTY_LEVEL(AE_LEVEL)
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

    always #5 clk = ~clk;

    function automatic logic [31:0] next_random();

        logic [31:0] x;

        x = seed;
        x = x ^ (x << 13);
        x = x ^ (x >> 17);
        x = x ^ (x << 5);

        seed = x;

        return x;

    endfunction

    function automatic logic [WIDTH-1:0] random_data();

        logic [31:0] lo;
        logic [31:0] hi;

        lo = next_random();
        hi = next_random();

        return WIDTH'({hi,lo});

    endfunction

    task automatic verify(
        input logic condition,
        input string description
    );

        total_checks++;

        if (condition !== 1'b1) begin

            total_errors++;

            $error(
                "CFG=%0d WIDTH=%0d DEPTH=%0d FAILED: %s time=%0t",
                ID, WIDTH, DEPTH, description, $time
            );

        end

    endtask

    task automatic cycle(
        input bit w,
        input bit r,
        input logic [WIDTH-1:0] data
    );

        bit exp_write;
        bit exp_read;
        int old_size;

        @(negedge clk);

        wr_en = w;
        rd_en = r;
        wr_data = data;

        old_size = model.size();

        exp_read =
            r && (old_size > 0);

        exp_write =
            w && ((old_size < DEPTH) || exp_read);

        if (w && r && old_size == DEPTH)
            full_replacements++;

        if (w && r && old_size == 0)
            empty_concurrent++;

        if (w && !exp_write)
            overflow_events++;

        if (r && !exp_read)
            underflow_events++;

        if (exp_read)
            expected_data = model.pop_front();

        if (exp_write)
            model.push_back(data);

        @(posedge clk);
        #1;

        occupancy_seen[model.size()] = 1'b1;

        verify(
            rd_valid === exp_read,
            "Read valid"
        );

        verify(
            rd_data === expected_data,
            "Read data ordering or hold"
        );

        verify(
            occupancy == model.size(),
            "Occupancy"
        );

        verify(
            full === (model.size() == DEPTH),
            "Full flag"
        );

        verify(
            empty === (model.size() == 0),
            "Empty flag"
        );

        verify(
            almost_full === (model.size() >= AF_LEVEL),
            "Almost full threshold"
        );

        verify(
            almost_empty === (model.size() <= AE_LEVEL),
            "Almost empty threshold"
        );

        verify(
            overflow === (w && !exp_write),
            "Overflow detection"
        );

        verify(
            underflow === (r && !exp_read),
            "Underflow detection"
        );

        verify(
            occupancy <= DEPTH,
            "Occupancy bounds"
        );

    endtask

    task automatic reset_fifo(
        input bit active_requests
    );

        @(negedge clk);

        rst_n = 0;

        wr_en = active_requests;
        rd_en = active_requests;

        wr_data = '1;

        model.delete();
        expected_data = '0;

        repeat (3) @(posedge clk);
        #1;

        verify(empty === 1'b1, "Reset empty");
        verify(full === 1'b0, "Reset full");
        verify(occupancy === '0, "Reset occupancy");
        verify(rd_data === '0, "Reset read data");
        verify(rd_valid === 1'b0, "Reset valid");
        verify(overflow === 1'b0, "Reset overflow");
        verify(underflow === 1'b0, "Reset underflow");

        verify(
            almost_full === 1'b0,
            "Reset almost full"
        );

        verify(
            almost_empty === 1'b1,
            "Reset almost empty"
        );

        occupancy_seen[0] = 1'b1;

        @(negedge clk);

        wr_en = 0;
        rd_en = 0;
        rst_n = 1;

    endtask

    logic [31:0] control_word;
    logic [WIDTH-1:0] stimulus_data;

    initial begin

        seed = 32'h1C2F2026 ^ ID;

        $display(
            "CFG_START ID=%0d WIDTH=%0d DEPTH=%0d AF=%0d AE=%0d",
            ID, WIDTH, DEPTH, AF_LEVEL, AE_LEVEL
        );

        // Initial reset

        reset_fifo(0);

        // Empty underflow

        repeat (4)
            cycle(0,1,'0);

        // Fill all locations

        for (int i=0; i<DEPTH; i++)
            cycle(1,0,random_data());

        // Full overflow

        repeat (4)
            cycle(1,0,'1);

        // Full replacement and pointer wraparound

        repeat (DEPTH*8)
            cycle(1,1,random_data());

        // Drain all locations

        repeat (DEPTH)
            cycle(0,1,'0);

        // Empty simultaneous requests

        cycle(1,1,'1);
        cycle(0,1,'0);

        // Multiple complete fill/drain rounds

        repeat (4) begin

            repeat (DEPTH)
                cycle(1,0,random_data());

            repeat (DEPTH)
                cycle(0,1,'0);

        end

        // Alternating all-zero and all-one data

        repeat (16) begin

            cycle(1,0,'0);
            cycle(0,1,'0);

            cycle(1,0,'1);
            cycle(0,1,'0);

        end

        // Reset while full and requests active

        repeat (DEPTH)
            cycle(1,0,random_data());

        reset_fifo(1);

        // 10000 deterministic random cycles

        repeat (10000) begin

            control_word = next_random();
            stimulus_data = random_data();

            cycle(
                control_word[0],
                control_word[1],
                stimulus_data
            );

            random_cycles++;

        end

        // Drain remaining data

        while (model.size() > 0)
            cycle(0,1,'0);

        // Reset while partially occupied

        repeat (DEPTH/2)
            cycle(1,0,random_data());

        reset_fifo(1);

        // Recovery after reset

        cycle(1,0,'1);
        cycle(0,1,'0);

        // Final coverage requirements

        verify(
            random_cycles == 10000,
            "Random cycle count"
        );

        verify(
            full_replacements > 0,
            "Full replacement exercised"
        );

        verify(
            empty_concurrent > 0,
            "Empty concurrent requests exercised"
        );

        verify(
            overflow_events > 0,
            "Overflow exercised"
        );

        verify(
            underflow_events > 0,
            "Underflow exercised"
        );

        verify(
            (&occupancy_seen) === 1'b1,
            "All occupancy levels exercised"
        );

        // Stop issuing requests after completion

        @(negedge clk);
        wr_en = 0;
        rd_en = 0;

        $display(
            "CFG_RESULT ID=%0d WIDTH=%0d DEPTH=%0d CHECKS=%0d ERRORS=%0d RANDOM=%0d OCC_LEVELS=%0d",
            ID, WIDTH, DEPTH,
            total_checks, total_errors,
            random_cycles,
            $countones(occupancy_seen)
        );

        done = 1;

    end

endmodule


module sync_fifo_parameter_tb;

    wire [9:0] done;

    wire [31:0] checks [0:9];
    wire [31:0] errors [0:9];

    int grand_checks;
    int grand_errors;

    fifo_parameter_case #(
        .ID(1), .WIDTH(1), .DEPTH(2),
        .AF_LEVEL(2), .AE_LEVEL(0)
    ) cfg01(done[0],checks[0],errors[0]);

    fifo_parameter_case #(
        .ID(2), .WIDTH(8), .DEPTH(3)
    ) cfg02(done[1],checks[1],errors[1]);

    fifo_parameter_case #(
        .ID(3), .WIDTH(8), .DEPTH(4)
    ) cfg03(done[2],checks[2],errors[2]);

    fifo_parameter_case #(
        .ID(4), .WIDTH(8), .DEPTH(5),
        .AF_LEVEL(3), .AE_LEVEL(2)
    ) cfg04(done[3],checks[3],errors[3]);

    fifo_parameter_case #(
        .ID(5), .WIDTH(8), .DEPTH(8)
    ) cfg05(done[4],checks[4],errors[4]);

    fifo_parameter_case #(
        .ID(6), .WIDTH(8), .DEPTH(16)
    ) cfg06(done[5],checks[5],errors[5]);

    fifo_parameter_case #(
        .ID(7), .WIDTH(16), .DEPTH(17),
        .AF_LEVEL(12), .AE_LEVEL(4)
    ) cfg07(done[6],checks[6],errors[6]);

    fifo_parameter_case #(
        .ID(8), .WIDTH(16), .DEPTH(32)
    ) cfg08(done[7],checks[7],errors[7]);

    fifo_parameter_case #(
        .ID(9), .WIDTH(32), .DEPTH(64),
        .AF_LEVEL(48), .AE_LEVEL(8)
    ) cfg09(done[8],checks[8],errors[8]);

    fifo_parameter_case #(
        .ID(10), .WIDTH(64), .DEPTH(128),
        .AF_LEVEL(96), .AE_LEVEL(16)
    ) cfg10(done[9],checks[9],errors[9]);

    initial begin

        wait (&done);

        #1;

        grand_checks = 0;
        grand_errors = 0;

        for (int i=0; i<10; i++) begin
            grand_checks += checks[i];
            grand_errors += errors[i];
        end

        $display("========================================");
        $display("FIFO PARAMETER VERIFICATION SUMMARY");
        $display("========================================");
        $display("CONFIGURATIONS=10");
        $display("TOTAL_RANDOM_CYCLES=100000");
        $display("TOTAL_CHECKS=%0d",grand_checks);
        $display("TOTAL_ERRORS=%0d",grand_errors);

        if (grand_errors == 0 &&
            grand_checks >= 1000000) begin

            $display("FIFO_PARAMETER_RESULT=PASS");
            $finish;

        end else begin

            $display("FIFO_PARAMETER_RESULT=FAIL");
            $fatal(1,"Parameter regression failed");

        end

    end

    initial begin

        #2000000;

        $fatal(1,"Parameter regression watchdog timeout");

    end

endmodule
