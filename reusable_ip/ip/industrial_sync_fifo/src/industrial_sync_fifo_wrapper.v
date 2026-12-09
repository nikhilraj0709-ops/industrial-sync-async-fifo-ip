`timescale 1ns/1ps

module industrial_sync_fifo_wrapper #(
    parameter integer DATA_WIDTH = 8,
    parameter integer DEPTH = 16,
    parameter integer ALMOST_FULL_LEVEL = 15,
    parameter integer ALMOST_EMPTY_LEVEL = 1,
    parameter integer COUNT_WIDTH = 5
)(
    input wire clk,
    input wire rst_n,

    input wire wr_en,
    input wire [DATA_WIDTH-1:0] wr_data,

    input wire rd_en,
    output wire [DATA_WIDTH-1:0] rd_data,
    output wire rd_valid,

    output wire full,
    output wire empty,
    output wire almost_full,
    output wire almost_empty,

    output wire overflow,
    output wire underflow,

    output wire [COUNT_WIDTH-1:0] occupancy
);

    initial begin
        if (COUNT_WIDTH != $clog2(DEPTH+1))
            $fatal(1, "COUNT_WIDTH must equal clog2(DEPTH+1)");
    end

    sync_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH),
        .ALMOST_FULL_LEVEL(ALMOST_FULL_LEVEL),
        .ALMOST_EMPTY_LEVEL(ALMOST_EMPTY_LEVEL)
    ) fifo_core (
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

endmodule
