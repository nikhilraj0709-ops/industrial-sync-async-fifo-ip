`timescale 1ns/1ps

module fifo_board_uart_tx #(
    parameter integer CLK_FREQ_HZ = 100000000,
    parameter integer BAUD_RATE   = 115200
)(
    input  logic clk,
    input  logic rst_n,

    input  logic [7:0] tx_data,
    input  logic tx_valid,

    output logic tx_ready,
    output logic tx_busy,
    output logic tx_done,

    output logic tx
);

    // Rounded integer baud divider.

    localparam integer CLKS_PER_BIT =
        (CLK_FREQ_HZ + BAUD_RATE/2) / BAUD_RATE;

    localparam integer COUNTER_WIDTH =
        (CLKS_PER_BIT > 1) ?
        $clog2(CLKS_PER_BIT) : 1;

    typedef enum logic [1:0] {
        IDLE  = 2'd0,
        START = 2'd1,
        DATA  = 2'd2,
        STOP  = 2'd3
    } state_t;

    state_t state;

    logic [COUNTER_WIDTH-1:0] baud_counter;

    logic [2:0] bit_index;

    logic [7:0] data_latch;

    initial begin

        if (CLK_FREQ_HZ <= 0)
            $fatal(1, "Invalid CLK_FREQ_HZ");

        if (BAUD_RATE <= 0)
            $fatal(1, "Invalid BAUD_RATE");

        if (CLKS_PER_BIT < 4)
            $fatal(1, "Insufficient clocks per UART bit");

    end

    assign tx_ready = rst_n && (state == IDLE);

    assign tx_busy = rst_n && (state != IDLE);

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;

            baud_counter <= '0;
            bit_index <= '0;
            data_latch <= '0;

            tx <= 1'b1;
            tx_done <= 1'b0;

        end else begin

            tx_done <= 1'b0;

            case (state)

                IDLE: begin

                    tx <= 1'b1;

                    baud_counter <= '0;
                    bit_index <= '0;

                    if (tx_valid && tx_ready) begin

                        data_latch <= tx_data;

                        tx <= 1'b0;

                        state <= START;

                    end

                end

                START: begin

                    if (
                        baud_counter ==
                        COUNTER_WIDTH'(CLKS_PER_BIT - 1)
                    ) begin

                        baud_counter <= '0;

                        tx <= data_latch[0];

                        bit_index <= '0;

                        state <= DATA;

                    end else begin

                        baud_counter <= baud_counter + 1'b1;

                    end

                end

                DATA: begin

                    if (
                        baud_counter ==
                        COUNTER_WIDTH'(CLKS_PER_BIT - 1)
                    ) begin

                        baud_counter <= '0;

                        if (bit_index == 3'd7) begin

                            tx <= 1'b1;

                            state <= STOP;

                        end else begin

                            bit_index <= bit_index + 1'b1;

                            tx <= data_latch[bit_index + 1'b1];

                        end

                    end else begin

                        baud_counter <= baud_counter + 1'b1;

                    end

                end

                STOP: begin

                    tx <= 1'b1;

                    if (
                        baud_counter ==
                        COUNTER_WIDTH'(CLKS_PER_BIT - 1)
                    ) begin

                        baud_counter <= '0;

                        tx_done <= 1'b1;

                        state <= IDLE;

                    end else begin

                        baud_counter <= baud_counter + 1'b1;

                    end

                end

                default: begin

                    state <= IDLE;

                    baud_counter <= '0;

                    bit_index <= '0;

                    tx <= 1'b1;

                end

            endcase

        end

    end

endmodule
