`timescale 1ns/1ps

module async_fifo_cdc_tb;

    localparam int WIDTH = 8;
    localparam int DEPTH = 16;

    logic wr_clk = 0;
    logic rd_clk = 0;

    logic wr_rst_n = 0;
    logic rd_rst_n = 0;

    logic wr_en = 0;
    logic rd_en = 0;

    logic [WIDTH-1:0] wr_data = 0;
    logic [WIDTH-1:0] rd_data;

    logic full;
    logic empty;
    logic overflow;
    logic underflow;
    logic rd_valid;

    // Independent clocks.
    // Write clock: 100 MHz.
    // Read clock: approximately 71.43 MHz.
    // Offset prevents simultaneous positive edges.

    always #5 wr_clk = ~wr_clk;

    initial begin
        #1;
        forever #7 rd_clk = ~rd_clk;
    end

    async_fifo #(
        .DATA_WIDTH(WIDTH),
        .DEPTH(DEPTH)
    ) dut (
        .wr_clk(wr_clk),
        .wr_rst_n(wr_rst_n),
        .wr_en(wr_en),
        .wr_data(wr_data),
        .full(full),
        .overflow(overflow),

        .rd_clk(rd_clk),
        .rd_rst_n(rd_rst_n),
        .rd_en(rd_en),
        .rd_data(rd_data),
        .rd_valid(rd_valid),
        .empty(empty),
        .underflow(underflow)
    );

    // ======================================
    // INDEPENDENT REFERENCE SCOREBOARD
    // ======================================

    logic [WIDTH-1:0] model[$];

    logic [WIDTH-1:0] expected_read = 0;

    int write_checks = 0;
    int read_checks = 0;
    int write_errors = 0;
    int read_errors = 0;

    int accepted_writes = 0;
    int accepted_reads = 0;

    int overflow_events = 0;
    int underflow_events = 0;

    int full_events = 0;
    int empty_events = 0;

    int random_write_cycles = 0;
    int random_read_cycles = 0;

    int reset_count = 0;
    int discarded_words = 0;

    int max_occupancy = 0;

    bit [DEPTH:0] occupancy_seen = '0;

    bit monitor_enable = 0;

    logic [31:0] wr_rng = 32'hA52F2026;
    logic [31:0] rd_rng = 32'hB17E2026;

    function automatic logic [31:0]
        next_random(input logic [31:0] value);

        logic [31:0] x;

        x = value;
        x = x ^ (x << 13);
        x = x ^ (x >> 17);
        x = x ^ (x << 5);

        return x;

    endfunction

    // ======================================
    // WRITE DOMAIN MONITOR
    // ======================================

    always @(posedge wr_clk) begin : write_monitor

        bit expected_overflow;
        bit accepted;

        if (wr_rst_n && monitor_enable) begin

            accepted = wr_en && !full;

            expected_overflow = wr_en && full;

            if (full)
                full_events++;

            if (accepted) begin

                write_checks++;

                if (model.size() >= DEPTH) begin

                    write_errors++;
                    $error("FIFO accepted write beyond capacity");

                end

                model.push_back(wr_data);

                accepted_writes++;

            end

            if (model.size() <= DEPTH)
                occupancy_seen[model.size()] = 1'b1;

            if (model.size() > max_occupancy)
                max_occupancy = model.size();

            #0.1;

            write_checks++;

            if (overflow !== expected_overflow) begin

                write_errors++;
                $error("Overflow flag mismatch");

            end

            if (overflow)
                overflow_events++;

        end

    end

    // ======================================
    // READ DOMAIN MONITOR
    // ======================================

    always @(posedge rd_clk) begin : read_monitor

        bit accepted;
        bit expected_underflow;

        if (rd_rst_n && monitor_enable) begin

            accepted = rd_en && !empty;

            expected_underflow = rd_en && empty;

            if (empty)
                empty_events++;

            if (accepted) begin

                read_checks++;

                if (model.size() == 0) begin

                    read_errors++;
                    $error("FIFO accepted read while model empty");

                end else begin

                    expected_read = model.pop_front();

                end

                accepted_reads++;

            end

            if (model.size() <= DEPTH)
                occupancy_seen[model.size()] = 1'b1;

            #0.1;

            read_checks++;

            if (rd_valid !== accepted) begin

                read_errors++;
                $error("Read-valid mismatch");

            end

            read_checks++;

            if (underflow !== expected_underflow) begin

                read_errors++;
                $error("Underflow flag mismatch");

            end

            read_checks++;

            if (rd_data !== expected_read) begin

                read_errors++;

                $error(
                    "Data mismatch: expected=%h actual=%h",
                    expected_read,
                    rd_data
                );

            end

            if (underflow)
                underflow_events++;

        end

    end

    // ======================================
    // COORDINATED RESET
    // ======================================

    task automatic reset_fifo;

        monitor_enable = 0;

        wr_en = 0;
        rd_en = 0;

        wr_rst_n = 0;
        rd_rst_n = 0;

        discarded_words += model.size();

        model.delete();

        expected_read = 0;

        reset_count++;

        repeat (5) @(negedge wr_clk);
        repeat (5) @(negedge rd_clk);

        if (full !== 0 ||
            empty !== 1 ||
            rd_valid !== 0 ||
            rd_data !== 0 ||
            overflow !== 0 ||
            underflow !== 0) begin

            $fatal(1, "Reset state mismatch");

        end

        // Deassert each reset away from
        // its local positive clock edge.

        @(negedge wr_clk);
        wr_rst_n = 1;

        @(negedge rd_clk);
        rd_rst_n = 1;

        repeat (4) @(negedge wr_clk);
        repeat (4) @(negedge rd_clk);

        monitor_enable = 1;

        occupancy_seen[0] = 1;

    endtask

    // ======================================
    // WRITE AND READ HELPERS
    // ======================================

    task automatic write_word(
        input logic [WIDTH-1:0] value
    );

        @(negedge wr_clk);

        wr_en = 1;
        wr_data = value;

        @(negedge wr_clk);

        wr_en = 0;

    endtask

    task automatic read_word;

        @(negedge rd_clk);

        rd_en = 1;

        @(negedge rd_clk);

        rd_en = 0;

    endtask

    task automatic settle_flags;

        repeat (6) @(negedge wr_clk);
        repeat (6) @(negedge rd_clk);

    endtask

    task automatic drain_fifo;

        @(negedge wr_clk);
        wr_en = 0;

        settle_flags();

        @(negedge rd_clk);
        rd_en = 1;

        repeat (DEPTH+10) @(negedge rd_clk);

        rd_en = 0;

        settle_flags();

        if (model.size() != 0 ||
            empty !== 1 ||
            full !== 0) begin

            $fatal(1, "FIFO drain failed");

        end

    endtask

    // ======================================
    // MAIN TEST SEQUENCE
    // ======================================

    initial begin

        $display("TEST 01: Coordinated reset");

        reset_fifo();

        $display("TEST 02: Empty read / underflow");

        repeat (5)
            read_word();

        $display("TEST 03: Fill FIFO to capacity");

        for (int i=0; i<DEPTH; i++)
            write_word(WIDTH'(i));

        settle_flags();

        if (full !== 1 ||
            model.size() != DEPTH) begin

            $fatal(1, "Full boundary test failed");

        end

        $display("TEST 04: Full write / overflow");

        repeat (5)
            write_word(8'hEE);

        $display("TEST 05: Drain and data ordering");

        drain_fifo();

        $display("TEST 06: Repeated pointer wraparound");

        for (int round=0; round<32; round++) begin

            for (int i=0; i<DEPTH; i++)

                write_word(
                    WIDTH'(round*DEPTH+i)
                );

            settle_flags();

            if (full !== 1)
                $fatal(1, "Wraparound full test failed");

            drain_fifo();

        end

        $display("TEST 07: Concurrent random traffic");

        fork

            begin : random_writer

                repeat (20000) begin

                    @(negedge wr_clk);

                    wr_rng = next_random(wr_rng);

                    wr_en = wr_rng[0] |
                            wr_rng[1];

                    wr_data = wr_rng[15:8];

                    random_write_cycles++;

                end

                @(negedge wr_clk);
                wr_en = 0;

            end

            begin : random_reader

                repeat (20000) begin

                    @(negedge rd_clk);

                    rd_rng = next_random(rd_rng);

                    rd_en = rd_rng[0] |
                            rd_rng[1];

                    random_read_cycles++;

                end

                @(negedge rd_clk);
                rd_en = 0;

            end

        join

        drain_fifo();

        $display("TEST 08: Coordinated reset with queued data");

        for (int i=0; i<8; i++)
            write_word(WIDTH'(i+100));

        settle_flags();

        if (model.size() != 8)
            $fatal(1, "Reset precondition failed");

        reset_fifo();

        $display("TEST 09: Post-reset recovery");

        for (int i=0; i<DEPTH; i++)
            write_word(WIDTH'(255-i));

        drain_fifo();

        settle_flags();

        // ==================================
        // FINAL VERIFICATION SUMMARY
        // ==================================

        $display("========================================");
        $display(" ASYNC FIFO VERIFICATION SUMMARY");
        $display("========================================");

        $display("WRITE_CHECKS=%0d",write_checks);
        $display("READ_CHECKS=%0d",read_checks);

        $display(
            "TOTAL_CHECKS=%0d",
            write_checks+read_checks
        );

        $display(
            "TOTAL_ERRORS=%0d",
            write_errors+read_errors
        );

        $display("ACCEPTED_WRITES=%0d",accepted_writes);
        $display("ACCEPTED_READS=%0d",accepted_reads);

        $display("OVERFLOW_EVENTS=%0d",overflow_events);
        $display("UNDERFLOW_EVENTS=%0d",underflow_events);

        $display("FULL_EVENTS=%0d",full_events);
        $display("EMPTY_EVENTS=%0d",empty_events);

        $display(
            "RANDOM_WRITE_CYCLES=%0d",
            random_write_cycles
        );

        $display(
            "RANDOM_READ_CYCLES=%0d",
            random_read_cycles
        );

        $display(
            "TOTAL_RANDOM_CYCLES=%0d",
            random_write_cycles+random_read_cycles
        );

        $display("MAX_OCCUPANCY=%0d",max_occupancy);

        $display(
            "OCCUPANCY_LEVELS=%0d",
            $countones(occupancy_seen)
        );

        $display("RESET_COUNT=%0d",reset_count);

        $display("RESET_DISCARDED_WORDS=%0d",discarded_words);

        $display("FINAL_QUEUE_SIZE=%0d",model.size());

        if (
            write_errors == 0 &&
            read_errors == 0 &&
            accepted_writes ==
                accepted_reads+discarded_words &&
            model.size() == 0 &&
            max_occupancy == DEPTH &&
            (&occupancy_seen) &&
            overflow_events > 0 &&
            underflow_events > 0 &&
            full_events > 0 &&
            empty_events > 0 &&
            random_write_cycles == 20000 &&
            random_read_cycles == 20000 &&
            reset_count == 2
        ) begin

            $display("DATA_ACCOUNTING=PASS");
            $display("ASYNC_FIFO_RESULT=PASS");

        end else begin

            $display("ASYNC_FIFO_RESULT=FAIL");

            $fatal(1,"Async FIFO verification failed");

        end

        cdc_checker.report_results(); $finish;

    end

    // Simulation watchdog

    initial begin

        #2000000;

        $fatal(1, "Simulation watchdog timeout");

    end


    async_fifo_cdc_checker #(
        .DEPTH(DEPTH)
    ) cdc_checker (
        .wr_clk(wr_clk),
        .wr_rst_n(wr_rst_n),
        .wr_en(wr_en),
        .full(full),

        .rd_clk(rd_clk),
        .rd_rst_n(rd_rst_n),
        .rd_en(rd_en),
        .empty(empty),

        .wr_bin(dut.wr_bin),
        .wr_gray(dut.wr_gray),

        .rd_bin(dut.rd_bin),
        .rd_gray(dut.rd_gray),

        .rd_gray_sync1(dut.rd_gray_sync1),
        .rd_gray_sync2(dut.rd_gray_sync2),

        .wr_gray_sync1(dut.wr_gray_sync1),
        .wr_gray_sync2(dut.wr_gray_sync2)
    );
endmodule

