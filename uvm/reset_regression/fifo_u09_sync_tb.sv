
module fifo_u09_sync_tb;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_sync_reset_test_pkg::*;

    logic clk = 0;

    always #5 clk = ~clk;

    fifo_write_if #(DATA_WIDTH) wif(clk);

    fifo_read_if #(DATA_WIDTH) rif(clk);

    fifo_sync_status_if #(
        FIFO_DEPTH, COUNT_WIDTH
    ) sif(clk);

    fifo_reset_if reset_if(clk, clk);

    assign wif.rst_n = reset_if.arst_n;
    assign rif.rst_n = reset_if.arst_n;
    assign sif.rst_n = reset_if.arst_n;

    assign wif.ready = reset_if.arst_n;
    assign rif.ready = reset_if.arst_n;

    assign reset_if.wr_ready = wif.ready;
    assign reset_if.rd_ready = rif.ready;

    assign wif.peer_read_accept =
        rif.rd_en && !rif.empty;

    assign sif.full = wif.full;
    assign sif.empty = rif.empty;

    sync_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(FIFO_DEPTH),
        .ALMOST_FULL_LEVEL(ALMOST_FULL_LEVEL),
        .ALMOST_EMPTY_LEVEL(ALMOST_EMPTY_LEVEL)
    ) dut (
        .clk(clk),
        .rst_n(reset_if.arst_n),

        .wr_en(wif.wr_en),
        .wr_data(wif.wr_data),

        .rd_en(rif.rd_en),
        .rd_data(rif.rd_data),
        .rd_valid(rif.rd_valid),

        .full(wif.full),
        .empty(rif.empty),

        .almost_full(sif.almost_full),
        .almost_empty(sif.almost_empty),

        .overflow(wif.overflow),
        .underflow(rif.underflow),

        .occupancy(sif.occupancy)
    );

    initial begin

        reset_if.arst_n = 0;

        wif.wr_en = 0;
        wif.wr_data = 0;
        rif.rd_en = 0;

        uvm_config_db#(
            virtual fifo_write_if #(DATA_WIDTH)
        )::set(
            null, "uvm_test_top.env", "wif", wif
        );

        uvm_config_db#(
            virtual fifo_read_if #(DATA_WIDTH)
        )::set(
            null, "uvm_test_top.env", "rif", rif
        );

        uvm_config_db#(
            virtual fifo_sync_status_if #(
                FIFO_DEPTH, COUNT_WIDTH
            )
        )::set(
            null, "uvm_test_top.env", "sif", sif
        );

        uvm_config_db#(
            virtual fifo_reset_if
        )::set(
            null, "uvm_test_top",
            "reset_vif", reset_if
        );

        run_test("fifo_u09_sync_test");

    end

    initial begin

        #10000000;

        $fatal(1, "U06 watchdog timeout");

    end

endmodule
