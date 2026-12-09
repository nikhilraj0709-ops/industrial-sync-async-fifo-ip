`timescale 1ns/1ps

module fifo_board_uart_report #(
    parameter integer CLK_FREQ_HZ = 100000000,
    parameter integer BAUD_RATE = 115200
)(
    input logic clk,
    input logic rst_n,

    input logic start,

    input logic [31:0] sync_writes,
    input logic [31:0] sync_reads,
    input logic [31:0] sync_errors,
    input logic [31:0] sync_overflows,
    input logic [31:0] sync_underflows,

    input logic [31:0] async_writes,
    input logic [31:0] async_reads,
    input logic [31:0] async_write_errors,
    input logic [31:0] async_read_errors,
    input logic [31:0] async_data_checks,
    input logic [31:0] async_overflows,
    input logic [31:0] async_underflows,

    input logic sync_pass,
    input logic async_pass,
    input logic snapshot_valid,

    input logic final_pass,
    input logic final_fail,
    input logic timeout,

    input logic [7:0] error_code,

    output logic ready,
    output logic busy,
    output logic done,

    output logic uart_tx
);

    typedef enum logic [1:0] {
        IDLE,
        FORMAT_REPORT,
        DRAIN_UART
    } state_t;

    state_t state;

    logic formatter_ready;
    logic formatter_busy;
    logic formatter_done;
    logic formatter_start;

    logic [7:0] tx_data;
    logic tx_valid;
    logic tx_ready;
    logic tx_busy;
    logic tx_done;

    assign ready =
        rst_n &&
        state == IDLE &&
        formatter_ready &&
        tx_ready;

    assign busy =
        rst_n && state != IDLE;

    assign formatter_start =
        start && ready;

    fifo_board_report_formatter formatter (
        .clk(clk),
        .rst_n(rst_n),
        .start(formatter_start),

        .sync_writes(sync_writes),
        .sync_reads(sync_reads),
        .sync_errors(sync_errors),
        .sync_overflows(sync_overflows),
        .sync_underflows(sync_underflows),

        .async_writes(async_writes),
        .async_reads(async_reads),
        .async_write_errors(async_write_errors),
        .async_read_errors(async_read_errors),
        .async_data_checks(async_data_checks),
        .async_overflows(async_overflows),
        .async_underflows(async_underflows),

        .sync_pass(sync_pass),
        .async_pass(async_pass),
        .snapshot_valid(snapshot_valid),

        .final_pass(final_pass),
        .final_fail(final_fail),
        .timeout(timeout),
        .error_code(error_code),

        .ready(formatter_ready),
        .busy(formatter_busy),
        .done(formatter_done),

        .tx_data(tx_data),
        .tx_valid(tx_valid),
        .tx_ready(tx_ready)
    );

    fifo_board_uart_tx #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .BAUD_RATE(BAUD_RATE)
    ) transmitter (
        .clk(clk),
        .rst_n(rst_n),

        .tx_data(tx_data),
        .tx_valid(tx_valid),

        .tx_ready(tx_ready),
        .tx_busy(tx_busy),
        .tx_done(tx_done),

        .tx(uart_tx)
    );

    // Formatter completion means that the final
    // byte has been accepted by the transmitter.
    //
    // Report completion must wait until the
    // final UART stop bit has finished.

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;
            done <= 1'b0;

        end else begin

            done <= 1'b0;

            case (state)

                IDLE: begin

                    if (start && ready)
                        state <= FORMAT_REPORT;

                end

                FORMAT_REPORT: begin

                    if (formatter_done)
                        state <= DRAIN_UART;

                end

                DRAIN_UART: begin

                    if (tx_ready && !tx_busy) begin

                        done <= 1'b1;
                        state <= IDLE;

                    end

                end

                default: begin

                    state <= IDLE;

                end

            endcase

        end

    end

endmodule
