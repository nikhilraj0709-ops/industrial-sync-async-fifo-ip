`timescale 1ns/1ps

module sync_fifo #(
    parameter int DATA_WIDTH = 8,
    parameter int DEPTH = 16,
    parameter int ALMOST_FULL_LEVEL = DEPTH-1,
    parameter int ALMOST_EMPTY_LEVEL = 1,
    localparam int PTR_WIDTH =
        (DEPTH > 1) ? $clog2(DEPTH) : 1,
    localparam int COUNT_WIDTH =
        $clog2(DEPTH+1)
)(
    input  logic clk,
    input  logic rst_n,

    input  logic wr_en,
    input  logic [DATA_WIDTH-1:0] wr_data,

    input  logic rd_en,
    output logic [DATA_WIDTH-1:0] rd_data,
    output logic rd_valid,

    output logic full,
    output logic empty,
    output logic almost_full,
    output logic almost_empty,

    output logic overflow,
    output logic underflow,

    output logic [COUNT_WIDTH-1:0] occupancy
);

    logic [DATA_WIDTH-1:0] mem [0:DEPTH-1];

    logic [PTR_WIDTH-1:0] wr_ptr;
    logic [PTR_WIDTH-1:0] rd_ptr;

    logic wr_accept;
    logic rd_accept;

    initial begin
        if (DATA_WIDTH < 1)
            $fatal(1, "Invalid DATA_WIDTH");

        if (DEPTH < 2)
            $fatal(1, "DEPTH must be >= 2");

        if (ALMOST_FULL_LEVEL < 1 ||
            ALMOST_FULL_LEVEL > DEPTH)
            $fatal(1, "Invalid almost full level");

        if (ALMOST_EMPTY_LEVEL < 0 ||
            ALMOST_EMPTY_LEVEL >= DEPTH)
            $fatal(1, "Invalid almost empty level");
    end

    assign full =
        (occupancy == COUNT_WIDTH'(DEPTH));

    assign empty =
        (occupancy == 0);

    assign almost_full =
        (occupancy >=
         COUNT_WIDTH'(ALMOST_FULL_LEVEL));

    assign almost_empty =
        (occupancy <=
         COUNT_WIDTH'(ALMOST_EMPTY_LEVEL));

    assign rd_accept = rd_en && !empty;

    assign wr_accept =
        wr_en && (!full || rd_accept);

    always_ff @(posedge clk) begin

        if (!rst_n) begin

            wr_ptr    <= '0;
            rd_ptr    <= '0;
            occupancy <= '0;

            rd_data   <= '0;
            rd_valid  <= 1'b0;

            overflow  <= 1'b0;
            underflow <= 1'b0;

        end else begin

            rd_valid  <= rd_accept;
            overflow  <= wr_en && !wr_accept;
            underflow <= rd_en && !rd_accept;

            if (wr_accept) begin

                mem[wr_ptr] <= wr_data;

                if (wr_ptr == PTR_WIDTH'(DEPTH-1))
                    wr_ptr <= '0;
                else
                    wr_ptr <= wr_ptr + 1'b1;

            end

            if (rd_accept) begin

                rd_data <= mem[rd_ptr];

                if (rd_ptr == PTR_WIDTH'(DEPTH-1))
                    rd_ptr <= '0;
                else
                    rd_ptr <= rd_ptr + 1'b1;

            end

            case ({wr_accept, rd_accept})

                2'b10:
                    occupancy <= occupancy + 1'b1;

                2'b01:
                    occupancy <= occupancy - 1'b1;

                default:
                    occupancy <= occupancy;

            endcase

        end

    end

endmodule
