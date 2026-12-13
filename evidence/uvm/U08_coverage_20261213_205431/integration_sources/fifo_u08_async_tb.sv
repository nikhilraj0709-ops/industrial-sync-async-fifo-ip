module fifo_u08_async_tb;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_async_regression_pkg::*;

    logic wr_clk = 0;
    logic rd_clk = 0;

    int wr_half = 5;
    int rd_half = 7;

    fifo_write_if #(DATA_WIDTH) wif(wr_clk);
    fifo_read_if #(DATA_WIDTH) rif(rd_clk);
    fifo_reset_if reset_if(wr_clk, rd_clk);

    initial begin

        if ($value$plusargs("WR_HALF=%d", wr_half)) begin
        end

        if (wr_half <= 0)
            $fatal(1, "Invalid write clock period");

        forever #(wr_half) wr_clk = ~wr_clk;

    end

    initial begin

        if ($value$plusargs("RD_HALF=%d", rd_half)) begin
        end

        if (rd_half <= 0)
            $fatal(1, "Invalid read clock period");

        forever #(rd_half) rd_clk = ~rd_clk;

    end

    assign wif.rst_n = reset_if.arst_n;
    assign rif.rst_n = reset_if.arst_n;

    assign wif.ready = reset_if.wr_ready;
    assign rif.ready = reset_if.rd_ready;

    assign wif.peer_read_accept = 1'b0;

    async_fifo_reset_safe #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(FIFO_DEPTH),
        .RESET_STAGES(RESET_STAGES)
    ) dut (

        .arst_n(reset_if.arst_n),

        .wr_clk(wr_clk),
        .wr_en(wif.wr_en),
        .wr_data(wif.wr_data),
        .wr_ready(reset_if.wr_ready),
        .full(wif.full),
        .overflow(wif.overflow),

        .rd_clk(rd_clk),
        .rd_en(rif.rd_en),
        .rd_ready(reset_if.rd_ready),
        .rd_data(rif.rd_data),
        .rd_valid(rif.rd_valid),
        .empty(rif.empty),
        .underflow(rif.underflow)

    );

    initial begin

        reset_if.arst_n = 0;

        wif.wr_en = 0;
        wif.wr_data = '0;
        rif.rd_en = 0;

        uvm_config_db#(
            virtual fifo_write_if #(DATA_WIDTH)
        )::set(
            null,
            "uvm_test_top.env.wdrv",
            "vif",
            wif
        );

        uvm_config_db#(
            virtual fifo_write_if #(DATA_WIDTH)
        )::set(
            null,
            "uvm_test_top.env.wmon",
            "vif",
            wif
        );

        uvm_config_db#(
            virtual fifo_read_if #(DATA_WIDTH)
        )::set(
            null,
            "uvm_test_top.env.rdrv",
            "vif",
            rif
        );

        uvm_config_db#(
            virtual fifo_read_if #(DATA_WIDTH)
        )::set(
            null,
            "uvm_test_top.env.rmon",
            "vif",
            rif
        );

        uvm_config_db#(
            virtual fifo_reset_if
        )::set(
            null,
            "uvm_test_top",
            "reset_vif",
            reset_if
        );

        uvm_config_db#(
            virtual fifo_write_if #(DATA_WIDTH)
        )::set(
            null,
            "uvm_test_top",
            "write_vif",
            wif
        );

        uvm_config_db#(
            virtual fifo_read_if #(DATA_WIDTH)
        )::set(
            null,
            "uvm_test_top",
            "read_vif",
            rif
        );

        #1ps;

        $display(
            "U07_CLOCK_PERIODS_NS=%0d/%0d",
            2*wr_half,
            2*rd_half
        );


        uvm_top.finish_on_completion = 0;

        run_test("fifo_u07_test");

        #1ns;

        sva_checker.report_results();

        cdc_checker.report_results();

        $display("U08_ASYNC_REPORT_COMPLETE=PASS");

        $finish;


    end

    initial begin

        #10000000;

        $fatal(1, "U07 watchdog timeout");

    end


    async_fifo_assertions #(
        .WIDTH(DATA_WIDTH)
    ) sva_checker (
        .wr_clk(wr_clk),
        .wr_rst_n(dut.wr_rst_n),
        .wr_en(dut.fifo_core.wr_en),
        .full(dut.core_full),
        .overflow(dut.core_overflow),

        .rd_clk(rd_clk),
        .rd_rst_n(dut.rd_rst_n),
        .rd_en(dut.fifo_core.rd_en),
        .empty(dut.core_empty),
        .underflow(dut.core_underflow),
        .rd_valid(dut.core_rd_valid),
        .rd_data(dut.core_rd_data)
    );

    async_fifo_cdc_checker #(
        .DEPTH(FIFO_DEPTH)
    ) cdc_checker (
        .wr_clk(wr_clk),
        .wr_rst_n(dut.wr_rst_n),
        .wr_en(dut.fifo_core.wr_en),
        .full(dut.core_full),

        .rd_clk(rd_clk),
        .rd_rst_n(dut.rd_rst_n),
        .rd_en(dut.fifo_core.rd_en),
        .empty(dut.core_empty),

        .wr_bin(dut.fifo_core.wr_bin),
        .wr_gray(dut.fifo_core.wr_gray),

        .rd_bin(dut.fifo_core.rd_bin),
        .rd_gray(dut.fifo_core.rd_gray),

        .rd_gray_sync1(
            dut.fifo_core.rd_gray_sync1
        ),

        .rd_gray_sync2(
            dut.fifo_core.rd_gray_sync2
        ),

        .wr_gray_sync1(
            dut.fifo_core.wr_gray_sync1
        ),

        .wr_gray_sync2(
            dut.fifo_core.wr_gray_sync2
        )
    );
endmodule

