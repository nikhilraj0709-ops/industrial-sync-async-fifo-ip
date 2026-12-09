`timescale 1ns/1ps

module async_fifo_parameter_case #(
    parameter int ID = 1,
    parameter int WIDTH = 8,
    parameter int DEPTH = 16,
    parameter int WH = 5,
    parameter int RH = 7
)(
    output bit done,
    output int total_checks,
    output int total_errors,
    output int total_random
);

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

    always #(WH) wr_clk = ~wr_clk;

    // Fractional offset prevents simultaneous
    // positive edges in this regression.

    initial begin
        #0.5;
        forever #(RH) rd_clk = ~rd_clk;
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

    logic [WIDTH-1:0] model[$];

    logic [WIDTH-1:0] expected_data = 0;

    bit monitor_enable = 0;

    int wc = 0;
    int rc = 0;

    int we = 0;
    int re = 0;

    int writes = 0;
    int reads = 0;

    int ov_events = 0;
    int uf_events = 0;

    int wr_random = 0;
    int rd_random = 0;

    int discarded = 0;
    int resets = 0;

    bit [DEPTH:0] occupancy_seen = '0;

    logic [31:0] ws = 32'hA51F2026 ^ ID;
    logic [31:0] rs = 32'hB72E2026 ^ ID;

    function automatic logic [31:0]
        rng(input logic [31:0] value);

        logic [31:0] x;

        x = value;
        x = x ^ (x << 13);
        x = x ^ (x >> 17);
        x = x ^ (x << 5);

        return x;

    endfunction

    // WRITE MONITOR

    always @(posedge wr_clk) begin

        bit accept;
        bit exp_overflow;

        if (monitor_enable && wr_rst_n) begin

            accept = wr_en && !full;
            exp_overflow = wr_en && full;

            if (accept) begin

                wc++;

                if (model.size() >= DEPTH) begin
                    we++;
                    $error("ID=%0d write beyond capacity",ID);
                end

                model.push_back(wr_data);

                writes++;

            end

            if (model.size() <= DEPTH)
                occupancy_seen[model.size()] = 1;

            #0.1;

            wc++;

            if (overflow !== exp_overflow) begin
                we++;
                $error("ID=%0d overflow mismatch",ID);
            end

            if (overflow)
                ov_events++;

        end

    end

    // READ MONITOR

    always @(posedge rd_clk) begin

        bit accept;
        bit exp_underflow;

        if (monitor_enable && rd_rst_n) begin

            accept = rd_en && !empty;
            exp_underflow = rd_en && empty;

            if (accept) begin

                rc++;

                if (model.size() == 0) begin

                    re++;
                    $error("ID=%0d illegal read",ID);

                end else begin

                    expected_data = model.pop_front();

                end

                reads++;

            end

            if (model.size() <= DEPTH)
                occupancy_seen[model.size()] = 1;

            #0.1;

            rc += 3;

            if (rd_valid !== accept) begin
                re++;
                $error("ID=%0d rd_valid mismatch",ID);
            end

            if (underflow !== exp_underflow) begin
                re++;
                $error("ID=%0d underflow mismatch",ID);
            end

            if (rd_data !== expected_data) begin

                re++;

                $error(
                    "ID=%0d DATA expected=%h actual=%h",
                    ID,expected_data,rd_data
                );

            end

            if (underflow)
                uf_events++;

        end

    end

    task automatic settle;

        repeat (6) @(negedge wr_clk);
        repeat (6) @(negedge rd_clk);

    endtask

    task automatic reset_fifo;

        monitor_enable = 0;

        wr_en = 0;
        rd_en = 0;

        wr_rst_n = 0;
        rd_rst_n = 0;

        discarded += model.size();

        model.delete();

        expected_data = 0;

        resets++;

        settle();

        if (
            full !== 0 ||
            empty !== 1 ||
            rd_data !== 0 ||
            rd_valid !== 0 ||
            overflow !== 0 ||
            underflow !== 0
        )
            $fatal(1,"ID=%0d reset mismatch",ID);

        @(negedge wr_clk);
        wr_rst_n = 1;

        @(negedge rd_clk);
        rd_rst_n = 1;

        settle();

        monitor_enable = 1;
        occupancy_seen[0] = 1;

    endtask

    task automatic fill_fifo;

        logic [31:0] hi;
        logic [31:0] lo;

        for (int i=0; i<DEPTH; i++) begin

            @(negedge wr_clk);

            ws = rng(ws);
            hi = ws;

            ws = rng(ws);
            lo = ws;

            wr_data = WIDTH'({hi,lo});

            wr_en = 1;

        end

        @(negedge wr_clk);
        wr_en = 0;

        settle();

        if (full !== 1 ||
            model.size() != DEPTH)
            $fatal(1,"ID=%0d full mismatch",ID);

    endtask

    task automatic drain_fifo;

        @(negedge wr_clk);
        wr_en = 0;

        settle();

        @(negedge rd_clk);
        rd_en = 1;

        repeat (DEPTH+8) @(negedge rd_clk);

        rd_en = 0;

        settle();

        if (
            empty !== 1 ||
            full !== 0 ||
            model.size() != 0
        )
            $fatal(1,"ID=%0d drain mismatch",ID);

    endtask

    initial begin

        done = 0;
        total_checks = 0;
        total_errors = 0;
        total_random = 0;

        reset_fifo();

        // Empty boundary and underflow

        @(negedge rd_clk);
        rd_en = 1;

        repeat (5) @(negedge rd_clk);

        rd_en = 0;

        // Full boundary

        fill_fifo();

        // Overflow attempts

        @(negedge wr_clk);
        wr_en = 1;

        repeat (5) @(negedge wr_clk);

        wr_en = 0;

        drain_fifo();

        // Repeated wraparound

        repeat (16) begin

            fill_fifo();
            drain_fifo();

        end

        // Independent randomized traffic

        fork

            begin

                logic [31:0] hi;
                logic [31:0] lo;

                repeat (10000) begin

                    @(negedge wr_clk);

                    ws = rng(ws);

                    wr_en = ws[0] | ws[1];

                    ws = rng(ws);
                    hi = ws;

                    ws = rng(ws);
                    lo = ws;

                    wr_data = WIDTH'({hi,lo});

                    wr_random++;

                end

                @(negedge wr_clk);
                wr_en = 0;

            end

            begin

                repeat (10000) begin

                    @(negedge rd_clk);

                    rs = rng(rs);

                    rd_en = rs[0] | rs[1];

                    rd_random++;

                end

                @(negedge rd_clk);
                rd_en = 0;

            end

        join

        drain_fifo();

        // Reset with queued data

        fill_fifo();

        reset_fifo();

        // Post-reset recovery

        fill_fifo();

        drain_fifo();

        settle();

        monitor_enable = 0;

        total_checks = wc + rc;
        total_errors = we + re;
        total_random = wr_random + rd_random;

        if (
            total_errors != 0 ||
            writes != reads+discarded ||
            discarded != DEPTH ||
            model.size() != 0 ||
            !(&occupancy_seen) ||
            ov_events == 0 ||
            uf_events == 0 ||
            resets != 2 ||
            wr_random != 10000 ||
            rd_random != 10000
        )
            $fatal(1,"CONFIGURATION %0d FAILED",ID);

        $display(
            "CFG_RESULT ID=%0d WIDTH=%0d DEPTH=%0d WH=%0d RH=%0d CHECKS=%0d ERRORS=%0d RANDOM=%0d OCC_LEVELS=%0d",
            ID,WIDTH,DEPTH,WH,RH,
            total_checks,total_errors,total_random,
            $countones(occupancy_seen)
        );

        done = 1;

    end

endmodule


module async_fifo_parameter_tb;

    wire [7:0] done;

    wire [31:0] checks [0:7];
    wire [31:0] errors [0:7];
    wire [31:0] random_cycles [0:7];

    async_fifo_parameter_case #(
        .ID(1),.WIDTH(1),.DEPTH(4),.WH(5),.RH(10)
    ) c1(done[0],checks[0],errors[0],random_cycles[0]);

    async_fifo_parameter_case #(
        .ID(2),.WIDTH(8),.DEPTH(4),.WH(10),.RH(5)
    ) c2(done[1],checks[1],errors[1],random_cycles[1]);

    async_fifo_parameter_case #(
        .ID(3),.WIDTH(8),.DEPTH(8),.WH(5),.RH(7)
    ) c3(done[2],checks[2],errors[2],random_cycles[2]);

    async_fifo_parameter_case #(
        .ID(4),.WIDTH(8),.DEPTH(16),.WH(7),.RH(5)
    ) c4(done[3],checks[3],errors[3],random_cycles[3]);

    async_fifo_parameter_case #(
        .ID(5),.WIDTH(16),.DEPTH(16),.WH(5),.RH(5)
    ) c5(done[4],checks[4],errors[4],random_cycles[4]);

    async_fifo_parameter_case #(
        .ID(6),.WIDTH(16),.DEPTH(32),.WH(4),.RH(10)
    ) c6(done[5],checks[5],errors[5],random_cycles[5]);

    async_fifo_parameter_case #(
        .ID(7),.WIDTH(32),.DEPTH(64),.WH(10),.RH(4)
    ) c7(done[6],checks[6],errors[6],random_cycles[6]);

    async_fifo_parameter_case #(
        .ID(8),.WIDTH(64),.DEPTH(128),.WH(5),.RH(6)
    ) c8(done[7],checks[7],errors[7],random_cycles[7]);

    initial begin

        int tc;
        int te;
        int tr;

        wait (&done);

        tc = 0;
        te = 0;
        tr = 0;

        for (int i=0; i<8; i++) begin

            tc += checks[i];
            te += errors[i];
            tr += random_cycles[i];

        end

        $display("CONFIGURATIONS=8");
        $display("CONFIGURATIONS_PASSED=8");

        $display("TOTAL_CHECKS=%0d",tc);
        $display("TOTAL_ERRORS=%0d",te);
        $display("TOTAL_RANDOM_CYCLES=%0d",tr);

        if (te != 0 || tr != 160000)
            $fatal(1,"Parameter matrix failed");

        $display("OCCUPANCY_LEVEL_COVERAGE=PASS");
        $display("DATA_ACCOUNTING=PASS");
        $display("ASYNC_PARAMETER_RESULT=PASS");

        $finish;

    end

    initial begin

        #5000000;

        $fatal(1,"Parameter regression timeout");

    end

endmodule
