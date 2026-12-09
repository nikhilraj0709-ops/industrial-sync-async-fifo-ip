`timescale 1ns/1ps

module async_fifo_reset_safe #(
    parameter int DATA_WIDTH = 8,
    parameter int DEPTH = 16,
    parameter int RESET_STAGES = 2
)(
    input logic arst_n,

    input logic wr_clk,
    input logic wr_en,
    input logic [DATA_WIDTH-1:0] wr_data,

    output logic wr_ready,
    output logic full,
    output logic overflow,

    input logic rd_clk,
    input logic rd_en,

    output logic rd_ready,
    output logic [DATA_WIDTH-1:0] rd_data,
    output logic rd_valid,
    output logic empty,
    output logic underflow
);

    logic wr_rst_n;
    logic rd_rst_n;

    logic core_full;
    logic core_empty;

    logic core_overflow;
    logic core_underflow;
    logic core_rd_valid;

    logic [DATA_WIDTH-1:0] core_rd_data;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] rd_up_in_wr;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] wr_up_in_rd;

    // Independent local reset release

    reset_synchronizer #(
        .STAGES(RESET_STAGES)
    ) wr_reset_sync (
        .clk(wr_clk),
        .arst_n(arst_n),
        .srst_n(wr_rst_n)
    );

    reset_synchronizer #(
        .STAGES(RESET_STAGES)
    ) rd_reset_sync (
        .clk(rd_clk),
        .arst_n(arst_n),
        .srst_n(rd_rst_n)
    );

    // Synchronize remote reset-release status

    always_ff @(posedge wr_clk or negedge wr_rst_n) begin

        if (!wr_rst_n)
            rd_up_in_wr <= '0;
        else
            rd_up_in_wr <= {rd_up_in_wr[0],rd_rst_n};

    end

    always_ff @(posedge rd_clk or negedge rd_rst_n) begin

        if (!rd_rst_n)
            wr_up_in_rd <= '0;
        else
            wr_up_in_rd <= {wr_up_in_rd[0],wr_rst_n};

    end

    assign wr_ready =
        wr_rst_n && rd_up_in_wr[1];

    assign rd_ready =
        rd_rst_n && wr_up_in_rd[1];

    // Safe external interface while not ready

    assign full =
        !wr_ready || core_full;

    assign empty =
        !rd_ready || core_empty;

    assign overflow =
        wr_ready && core_overflow;

    assign underflow =
        rd_ready && core_underflow;

    assign rd_valid =
        rd_ready && core_rd_valid;

    assign rd_data =
        rd_ready ? core_rd_data : '0;

    // Preserve the verified FIFO core

    async_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH)
    ) fifo_core (
        .wr_clk(wr_clk),
        .wr_rst_n(wr_rst_n),
        .wr_en(wr_en && wr_ready),
        .wr_data(wr_data),
        .full(core_full),
        .overflow(core_overflow),

        .rd_clk(rd_clk),
        .rd_rst_n(rd_rst_n),
        .rd_en(rd_en && rd_ready),
        .rd_data(core_rd_data),
        .rd_valid(core_rd_valid),
        .empty(core_empty),
        .underflow(core_underflow)
    );

endmodule
