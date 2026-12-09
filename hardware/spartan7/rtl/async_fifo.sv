`timescale 1ns/1ps

module async_fifo #(
    parameter int DATA_WIDTH = 8,
    parameter int DEPTH = 16,

    localparam int ADDR_WIDTH = $clog2(DEPTH),
    localparam int PTR_WIDTH = ADDR_WIDTH + 1
)(
    // Write clock domain
    input  logic                  wr_clk,
    input  logic                  wr_rst_n,
    input  logic                  wr_en,
    input  logic [DATA_WIDTH-1:0] wr_data,

    output logic                  full,
    output logic                  overflow,

    // Read clock domain
    input  logic                  rd_clk,
    input  logic                  rd_rst_n,
    input  logic                  rd_en,

    output logic [DATA_WIDTH-1:0] rd_data,
    output logic                  rd_valid,
    output logic                  empty,
    output logic                  underflow
);

    // Parameter validation

    initial begin

        if (DATA_WIDTH < 1)
            $fatal(1, "Invalid DATA_WIDTH");

        if (DEPTH < 4)
            $fatal(1, "DEPTH must be >= 4");

        if ((DEPTH & (DEPTH-1)) != 0)
            $fatal(1, "DEPTH must be a power of two");

    end

    // Dual-clock memory

    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    // Local binary and Gray-code pointers

    logic [PTR_WIDTH-1:0] wr_bin;
    logic [PTR_WIDTH-1:0] wr_gray;

    logic [PTR_WIDTH-1:0] rd_bin;
    logic [PTR_WIDTH-1:0] rd_gray;

    logic [PTR_WIDTH-1:0] wr_bin_next;
    logic [PTR_WIDTH-1:0] wr_gray_next;

    logic [PTR_WIDTH-1:0] rd_bin_next;
    logic [PTR_WIDTH-1:0] rd_gray_next;

    // Read pointer synchronization
    // into the write clock domain

    (* ASYNC_REG = "TRUE" *)
    logic [PTR_WIDTH-1:0] rd_gray_sync1;

    (* ASYNC_REG = "TRUE" *)
    logic [PTR_WIDTH-1:0] rd_gray_sync2;

    // Write pointer synchronization
    // into the read clock domain

    (* ASYNC_REG = "TRUE" *)
    logic [PTR_WIDTH-1:0] wr_gray_sync1;

    (* ASYNC_REG = "TRUE" *)
    logic [PTR_WIDTH-1:0] wr_gray_sync2;

    logic wr_accept;
    logic rd_accept;

    logic full_next;
    logic empty_next;

    // Accepted transactions

    assign wr_accept = wr_en && !full;

    assign rd_accept = rd_en && !empty;

    // Binary-to-Gray conversion

    function automatic logic [PTR_WIDTH-1:0]
        bin_to_gray(
            input logic [PTR_WIDTH-1:0] value
        );

        return (value >> 1) ^ value;

    endfunction

    // Next pointer computation

    assign wr_bin_next =
        wr_bin + PTR_WIDTH'(wr_accept);

    assign rd_bin_next =
        rd_bin + PTR_WIDTH'(rd_accept);

    assign wr_gray_next =
        bin_to_gray(wr_bin_next);

    assign rd_gray_next =
        bin_to_gray(rd_bin_next);

    // Full detection:
    // invert the two most significant Gray bits

    assign full_next = (
        wr_gray_next ==
        {
            ~rd_gray_sync2[PTR_WIDTH-1:PTR_WIDTH-2],
             rd_gray_sync2[PTR_WIDTH-3:0]
        }
    );

    // Empty detection

    assign empty_next =
        (rd_gray_next == wr_gray_sync2);

    // Write-domain pointer and status registers

    always_ff @(posedge wr_clk or negedge wr_rst_n) begin

        if (!wr_rst_n) begin

            wr_bin   <= '0;
            wr_gray  <= '0;
            full     <= 1'b0;
            overflow <= 1'b0;

        end else begin

            wr_bin   <= wr_bin_next;
            wr_gray  <= wr_gray_next;
            full     <= full_next;

            overflow <= wr_en && !wr_accept;

        end

    end

    // Memory write port
    // No reset on memory contents

    always_ff @(posedge wr_clk) begin

        if (wr_rst_n && wr_accept)

            mem[wr_bin[ADDR_WIDTH-1:0]]
                <= wr_data;

    end

    // Read-domain pointer and status registers

    always_ff @(posedge rd_clk or negedge rd_rst_n) begin

        if (!rd_rst_n) begin

            rd_bin    <= '0;
            rd_gray   <= '0;
            empty     <= 1'b1;
            rd_valid  <= 1'b0;
            underflow <= 1'b0;

        end else begin

            rd_bin    <= rd_bin_next;
            rd_gray   <= rd_gray_next;
            empty     <= empty_next;

            rd_valid  <= rd_accept;

            underflow <= rd_en && !rd_accept;

        end

    end

    // Registered memory read port

    always_ff @(posedge rd_clk) begin

        if (!rd_rst_n)

            rd_data <= '0;

        else if (rd_accept)

            rd_data <=
                mem[rd_bin[ADDR_WIDTH-1:0]];

    end

    // Read pointer CDC synchronizer

    always_ff @(posedge wr_clk or negedge wr_rst_n) begin

        if (!wr_rst_n) begin

            rd_gray_sync1 <= '0;
            rd_gray_sync2 <= '0;

        end else begin

            rd_gray_sync1 <= rd_gray;
            rd_gray_sync2 <= rd_gray_sync1;

        end

    end

    // Write pointer CDC synchronizer

    always_ff @(posedge rd_clk or negedge rd_rst_n) begin

        if (!rd_rst_n) begin

            wr_gray_sync1 <= '0;
            wr_gray_sync2 <= '0;

        end else begin

            wr_gray_sync1 <= wr_gray;
            wr_gray_sync2 <= wr_gray_sync1;

        end

    end

endmodule
