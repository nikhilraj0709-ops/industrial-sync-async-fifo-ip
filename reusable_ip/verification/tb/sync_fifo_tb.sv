`timescale 1ns/1ps

module sync_fifo_tb;

    localparam int DATA_WIDTH = 8;
    localparam int DEPTH = 16;
    localparam int COUNT_WIDTH = $clog2(DEPTH+1);

    logic clk = 0;
    logic rst_n = 0;

    logic wr_en = 0;
    logic rd_en = 0;

    logic [DATA_WIDTH-1:0] wr_data = 0;
    logic [DATA_WIDTH-1:0] rd_data;

    logic rd_valid;
    logic full, empty;
    logic almost_full, almost_empty;
    logic overflow, underflow;

    logic [COUNT_WIDTH-1:0] occupancy;

    logic [DATA_WIDTH-1:0] model[$];
    logic [DATA_WIDTH-1:0] expected_data = '0;

    int checks = 0;
    int errors = 0;
    int writes = 0;
    int reads = 0;
    int overflows = 0;
    int underflows = 0;
    int simultaneous = 0;
    int full_replace = 0;
    int empty_both = 0;
    int unsigned seed = 32'h1C2F2026;

    // Deterministic Xorshift32 random generator.
    // Nonzero initial seed is required.

    function automatic logic [31:0] next_random();

        logic [31:0] x;

        x = seed;

        x = x ^ (x << 13);
        x = x ^ (x >> 17);
        x = x ^ (x << 5);

        seed = x;

        return x;

    endfunction

    logic [31:0] random_word;

    sync_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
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

    always #5 clk = ~clk;

    task automatic check(
        input logic condition,
        input string message
    );

        checks++;

        if (condition !== 1'b1) begin
            errors++;
            $error("CHECK FAILED: %s time=%0t",
                   message, $time);
        end

    endtask

    task automatic apply_cycle(
        input bit w,
        input bit r,
        input logic [DATA_WIDTH-1:0] data
    );

        bit expected_write;
        bit expected_read;
        int old_size;

        @(negedge clk);

        wr_en = w;
        rd_en = r;
        wr_data = data;

        old_size = model.size();

        expected_read =
            r && (old_size > 0);

        expected_write =
            w && ((old_size < DEPTH) ||
                  expected_read);

        if (w && r && old_size == DEPTH)
            full_replace++;

        if (w && r && old_size == 0)
            empty_both++;

        if (expected_read) begin
            expected_data = model.pop_front();
            reads++;
        end

        if (expected_write) begin
            model.push_back(data);
            writes++;
        end

        if (expected_write && expected_read)
            simultaneous++;

        if (w && !expected_write)
            overflows++;

        if (r && !expected_read)
            underflows++;

        @(posedge clk);
        #1;

        check(rd_valid === expected_read,
              "Read valid");

        check(rd_data === expected_data,
              "Read data or output hold");

        check(occupancy == model.size(),
              "Occupancy");

        check(full === (model.size() == DEPTH),
              "Full flag");

        check(empty === (model.size() == 0),
              "Empty flag");

        check(almost_full ===
              (model.size() >= DEPTH-1),
              "Almost full flag");

        check(almost_empty ===
              (model.size() <= 1),
              "Almost empty flag");

        check(overflow ===
              (w && !expected_write),
              "Overflow");

        check(underflow ===
              (r && !expected_read),
              "Underflow");

        check(occupancy <= DEPTH,
              "Occupancy bounds");

    endtask

    task automatic reset_fifo;

        @(negedge clk);

        rst_n = 0;
        wr_en = 0;
        rd_en = 0;

        model.delete();
        expected_data = '0;

        repeat (3) @(posedge clk);
        #1;

        check(empty === 1'b1, "Reset empty");
        check(full === 1'b0, "Reset full");
        check(occupancy === '0, "Reset occupancy");
        check(rd_data === '0, "Reset read data");
        check(rd_valid === 1'b0, "Reset read valid");
        check(overflow === 1'b0, "Reset overflow");
        check(underflow === 1'b0, "Reset underflow");
        check(almost_full === 1'b0, "Reset almost full");
        check(almost_empty === 1'b1, "Reset almost empty");

        @(negedge clk);
        rst_n = 1;

    endtask

    initial begin

        $display("====================================");
        $display("SYNC FIFO VERIFICATION START");
        $display("====================================");

        seed = 32'h1C2F2026;

        reset_fifo();

        $display("TEST 01: Empty read");
        apply_cycle(0,1,8'h00);

        $display("TEST 02: Fill FIFO");

        for (int i=0; i<DEPTH; i++)
            apply_cycle(1,0,DATA_WIDTH'(i));

        $display("TEST 03: Overflow");
        apply_cycle(1,0,8'hAA);

        $display("TEST 04: Full simultaneous read/write");

        for (int i=0; i<DEPTH*4; i++)
            apply_cycle(1,1,DATA_WIDTH'(i+32));

        $display("TEST 05: Drain FIFO");

        for (int i=0; i<DEPTH; i++)
            apply_cycle(0,1,8'h00);

        $display("TEST 06: Empty simultaneous read/write");

        apply_cycle(1,1,8'hA5);
        apply_cycle(0,1,8'h00);

        $display("TEST 07: Pointer wraparound");

        repeat (100) begin
            apply_cycle(1,0,8'h55);
            apply_cycle(0,1,8'h00);
        end

        $display("TEST 08: Random 10000 cycles");

        repeat (10000) begin

            random_word = next_random();

            apply_cycle(
                random_word[0],
                random_word[1],
                DATA_WIDTH'(random_word >> 8)
            );

        end

        $display("TEST 09: Reset during active occupancy");

        while (model.size() != 0)
            apply_cycle(0,1,8'h00);

        repeat (DEPTH/2)
            apply_cycle(1,0,8'hFF);

        reset_fifo();

        $display("TEST 10: Recovery after reset");

        apply_cycle(1,0,8'h3C);
        apply_cycle(0,1,8'h00);

        check(writes > 0, "Write exercised");
        check(reads > 0, "Read exercised");
        check(overflows > 0, "Overflow exercised");
        check(underflows > 0, "Underflow exercised");
        check(simultaneous > 0, "Simultaneous exercised");
        check(full_replace > 0, "Full replacement exercised");
        check(empty_both > 0, "Empty concurrent exercised");

        $display("====================================");
        $display("SYNC FIFO VERIFICATION SUMMARY");
        $display("CHECKS=%0d", checks);
        $display("ERRORS=%0d", errors);
        $display("WRITES=%0d", writes);
        $display("READS=%0d", reads);
        $display("OVERFLOWS=%0d", overflows);
        $display("UNDERFLOWS=%0d", underflows);
        $display("SIMULTANEOUS=%0d", simultaneous);
        $display("FULL_REPLACEMENTS=%0d", full_replace);
        $display("EMPTY_CONCURRENT=%0d", empty_both);

        if (errors == 0) begin
            $display("SYNC_FIFO_RESULT=PASS");
            $finish;
        end else begin
            $display("SYNC_FIFO_RESULT=FAIL");
            $fatal(1,"FIFO verification failed");
        end

    end

    initial begin
        #1000000;
        $fatal(1,"Simulation watchdog timeout");
    end

endmodule

