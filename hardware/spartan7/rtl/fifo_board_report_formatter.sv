`timescale 1ns/1ps

module fifo_board_report_formatter (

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

    output logic [7:0] tx_data,
    output logic tx_valid,

    input logic tx_ready
);

    localparam integer FIELD_COUNT = 19;

    localparam integer LABEL_BYTES = 32;

    typedef enum logic [3:0] {
        IDLE       = 4'd0,
        SEND_LABEL = 4'd1,
        BCD_START  = 4'd2,
        BCD_WAIT   = 4'd3,
        SEND_DIGIT = 4'd4,
        SEND_CR    = 4'd5,
        SEND_LF    = 4'd6,
        FINISH     = 4'd7
    } state_t;

    state_t state;

    logic [31:0] fields [0:FIELD_COUNT-1];

    logic [4:0] field_index;
    logic [5:0] label_index;

    logic [3:0] digit_index;

    logic bcd_start;
    logic bcd_busy;
    logic bcd_done;

    logic [39:0] bcd_data;

    logic [255:0] label_text;
    logic [5:0] label_length;

    logic [3:0] selected_digit;

    fifo_binary_to_bcd converter (
        .clk(clk),
        .rst_n(rst_n),
        .start(bcd_start),
        .binary_data(fields[field_index]),
        .busy(bcd_busy),
        .done(bcd_done),
        .bcd_data(bcd_data)
    );

    assign ready = rst_n && (state == IDLE);

    assign busy = rst_n && (state != IDLE);

    assign bcd_start = rst_n && (state == BCD_START);

    // Fixed labels; all numerical values are
    // captured from input signals.

    always_comb begin

        label_text = '0;
        label_length = 0;

        case (field_index)

            0: begin
                label_text = "SYNC_WRITES=";
                label_length = 12;
            end

            1: begin
                label_text = "SYNC_READS=";
                label_length = 11;
            end

            2: begin
                label_text = "SYNC_ERRORS=";
                label_length = 12;
            end

            3: begin
                label_text = "SYNC_OVERFLOWS=";
                label_length = 15;
            end

            4: begin
                label_text = "SYNC_UNDERFLOWS=";
                label_length = 16;
            end

            5: begin
                label_text = "ASYNC_WRITES=";
                label_length = 13;
            end

            6: begin
                label_text = "ASYNC_READS=";
                label_length = 12;
            end

            7: begin
                label_text = "ASYNC_WRITE_ERRORS=";
                label_length = 19;
            end

            8: begin
                label_text = "ASYNC_READ_ERRORS=";
                label_length = 18;
            end

            9: begin
                label_text = "ASYNC_DATA_CHECKS=";
                label_length = 18;
            end

            10: begin
                label_text = "ASYNC_OVERFLOWS=";
                label_length = 16;
            end

            11: begin
                label_text = "ASYNC_UNDERFLOWS=";
                label_length = 17;
            end

            12: begin
                label_text = "SYNC_PASS=";
                label_length = 10;
            end

            13: begin
                label_text = "ASYNC_PASS=";
                label_length = 11;
            end

            14: begin
                label_text = "SNAPSHOT_VALID=";
                label_length = 15;
            end

            15: begin
                label_text = "FINAL_PASS=";
                label_length = 11;
            end

            16: begin
                label_text = "FINAL_FAIL=";
                label_length = 11;
            end

            17: begin
                label_text = "TIMEOUT=";
                label_length = 8;
            end

            18: begin
                label_text = "ERROR_CODE=";
                label_length = 11;
            end

            default: begin
                label_text = '0;
                label_length = 0;
            end

        endcase

    end

    assign selected_digit =
        bcd_data[digit_index*4 +: 4];

    // Ready/valid byte stream.
    // Output remains stable during backpressure.

    always_comb begin

        tx_valid = 1'b0;
        tx_data = 8'h00;

        if (rst_n) begin

            case (state)

                SEND_LABEL: begin

                    tx_valid = 1'b1;

                    tx_data = label_text[
                        (label_length - 1 - label_index)*8
                        +: 8
                    ];

                end

                SEND_DIGIT: begin

                    tx_valid = 1'b1;

                    tx_data = 8'h30 +
                              {4'b0000, selected_digit};

                end

                SEND_CR: begin

                    tx_valid = 1'b1;
                    tx_data = 8'h0D;

                end

                SEND_LF: begin

                    tx_valid = 1'b1;
                    tx_data = 8'h0A;

                end

                default: begin

                    tx_valid = 1'b0;
                    tx_data = 8'h00;

                end

            endcase

        end

    end

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;

            field_index <= '0;
            label_index <= '0;
            digit_index <= '0;

            done <= 1'b0;

            for (
                integer i = 0;
                i < FIELD_COUNT;
                i = i + 1
            )
                fields[i] <= '0;

        end else begin

            done <= 1'b0;

            case (state)

                IDLE: begin

                    if (start && ready) begin

                        fields[0] <= sync_writes;
                        fields[1] <= sync_reads;
                        fields[2] <= sync_errors;
                        fields[3] <= sync_overflows;
                        fields[4] <= sync_underflows;

                        fields[5] <= async_writes;
                        fields[6] <= async_reads;
                        fields[7] <= async_write_errors;
                        fields[8] <= async_read_errors;
                        fields[9] <= async_data_checks;
                        fields[10] <= async_overflows;
                        fields[11] <= async_underflows;

                        fields[12] <= {31'b0, sync_pass};
                        fields[13] <= {31'b0, async_pass};
                        fields[14] <= {31'b0, snapshot_valid};

                        fields[15] <= {31'b0, final_pass};
                        fields[16] <= {31'b0, final_fail};
                        fields[17] <= {31'b0, timeout};

                        fields[18] <= {24'b0, error_code};

                        field_index <= '0;
                        label_index <= '0;

                        state <= SEND_LABEL;

                    end

                end

                SEND_LABEL: begin

                    if (tx_valid && tx_ready) begin

                        if (
                            label_index ==
                            label_length - 1
                        ) begin

                            label_index <= '0;

                            state <= BCD_START;

                        end else begin

                            label_index <=
                                label_index + 1'b1;

                        end

                    end

                end

                BCD_START: begin

                    state <= BCD_WAIT;

                end

                BCD_WAIT: begin

                    if (bcd_done) begin

                        // All values are transmitted
                        // as ten decimal digits.

                        digit_index <= 4'd9;

                        state <= SEND_DIGIT;

                    end

                end

                SEND_DIGIT: begin

                    if (tx_valid && tx_ready) begin

                        if (digit_index == 0) begin

                            state <= SEND_CR;

                        end else begin

                            digit_index <=
                                digit_index - 1'b1;

                        end

                    end

                end

                SEND_CR: begin

                    if (tx_valid && tx_ready)
                        state <= SEND_LF;

                end

                SEND_LF: begin

                    if (tx_valid && tx_ready) begin

                        if (
                            field_index ==
                            FIELD_COUNT - 1
                        ) begin

                            state <= FINISH;

                        end else begin

                            field_index <=
                                field_index + 1'b1;

                            label_index <= '0;

                            state <= SEND_LABEL;

                        end

                    end

                end

                FINISH: begin

                    done <= 1'b1;

                    state <= IDLE;

                end

                default: begin

                    state <= IDLE;

                end

            endcase

        end

    end

endmodule
