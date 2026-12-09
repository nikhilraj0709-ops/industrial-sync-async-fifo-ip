`timescale 1ns/1ps

module sync_fifo_bist #(
    parameter integer TARGET_TRANSFERS = 1000000
)(
    input  logic clk,
    input  logic rst_n,
    input  logic start,

    output logic busy,
    output logic done,
    output logic pass,
    output logic fail,

    output logic [31:0] write_count,
    output logic [31:0] read_count,
    output logic [31:0] error_count,

    output logic [31:0] overflow_count,
    output logic [31:0] underflow_count,
    output logic [31:0] simultaneous_count,
    output logic [31:0] replacement_count,

    output logic [3:0] phase
);

    localparam integer DEPTH = 16;

    typedef enum logic [3:0] {
        IDLE          = 4'd0,
        CLEAR_FIFO    = 4'd1,
        EMPTY_TEST    = 4'd2,
        FILL_FIFO     = 4'd3,
        OVERFLOW_TEST = 4'd4,
        REPLACE_TEST  = 4'd5,
        DRAIN_FIFO    = 4'd6,
        RANDOM_TEST   = 4'd7,
        FINAL_DRAIN   = 4'd8,
        FLUSH_CHECK   = 4'd9,
        FINISH_TEST   = 4'd10,
        COMPLETE      = 4'd11
    } state_t;

    state_t state;

    logic fifo_rst_n;

    logic wr_en;
    logic rd_en;

    logic [7:0] wr_data;
    logic [7:0] rd_data;

    logic rd_valid;
    logic full;
    logic empty;
    logic almost_full;
    logic almost_empty;
    logic overflow;
    logic underflow;

    logic [4:0] occupancy;

    // Independent reference occupancy.
    logic [4:0] reference_count;

    logic [31:0] traffic_rng;

    logic [31:0] write_sequence;
    logic [31:0] read_sequence;

    logic expected_valid;
    logic expected_overflow;
    logic expected_underflow;

    logic [7:0] expected_data;

    logic compare_enable;

    logic wr_accept;
    logic rd_accept;

    logic [7:0] phase_count;

    logic [3:0] cycle_errors;

    // Independent deterministic data function.
    // Every accepted write and read uses its own
    // sequence counter.

    function automatic logic [7:0] pattern(
        input logic [31:0] seq
    );

        logic [31:0] mixed;

        begin

            mixed = seq ^ (seq >> 11);
            mixed = mixed ^ (mixed << 7);
            mixed = mixed ^ (mixed >> 13);

            pattern =
                mixed[7:0]   ^
                mixed[15:8]  ^
                mixed[23:16] ^
                mixed[31:24] ^
                8'hA5;

        end

    endfunction

    function automatic logic [31:0] next_rng(
        input logic [31:0] value
    );

        logic [31:0] x;

        begin

            x = value ^ (value << 13);
            x = x ^ (x >> 17);
            x = x ^ (x << 5);

            next_rng = x;

        end

    endfunction

    assign phase = state;

    assign fifo_rst_n =
        rst_n && (state != CLEAR_FIFO);

    assign wr_data = pattern(write_sequence);

    // Acceptance is derived from the reference
    // occupancy, not the DUT full/empty flags.

    assign rd_accept =
        rd_en && (reference_count != 0);

    assign wr_accept =
        wr_en &&
        ((reference_count < DEPTH) || rd_accept);

    sync_fifo #(
        .DATA_WIDTH(8),
        .DEPTH(DEPTH)
    ) dut (
        .clk(clk),
        .rst_n(fifo_rst_n),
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

    // Synthesizable stimulus generation.

    always_comb begin

        wr_en = 0;
        rd_en = 0;

        case (state)

            EMPTY_TEST: begin
                rd_en = 1;
            end

            FILL_FIFO: begin
                wr_en = 1;
            end

            OVERFLOW_TEST: begin
                wr_en = 1;
            end

            REPLACE_TEST: begin
                wr_en = 1;
                rd_en = 1;
            end

            DRAIN_FIFO: begin
                rd_en = (reference_count != 0);
            end

            RANDOM_TEST: begin

                wr_en =
                    (write_count < TARGET_TRANSFERS)
                    && traffic_rng[0];

                rd_en = traffic_rng[8];

            end

            FINAL_DRAIN: begin

                rd_en = (reference_count != 0);

            end

            default: begin

                wr_en = 0;
                rd_en = 0;

            end

        endcase

    end

    // Compare registered DUT outputs from the
    // previous transaction at the next clock edge.

    always_comb begin

        cycle_errors = 0;

        if (compare_enable) begin

            if (occupancy != reference_count)
                cycle_errors = cycle_errors + 1'b1;

            if (full != (reference_count == DEPTH))
                cycle_errors = cycle_errors + 1'b1;

            if (empty != (reference_count == 0))
                cycle_errors = cycle_errors + 1'b1;

            if (almost_full !=
                (reference_count >= DEPTH-1))
                cycle_errors = cycle_errors + 1'b1;

            if (almost_empty !=
                (reference_count <= 1))
                cycle_errors = cycle_errors + 1'b1;

            if (rd_valid != expected_valid)
                cycle_errors = cycle_errors + 1'b1;

            if (overflow != expected_overflow)
                cycle_errors = cycle_errors + 1'b1;

            if (underflow != expected_underflow)
                cycle_errors = cycle_errors + 1'b1;

            if (expected_valid &&
                (rd_data != expected_data))
                cycle_errors = cycle_errors + 1'b1;

        end

    end

    always_ff @(posedge clk) begin

        if (!rst_n) begin

            state <= IDLE;

            busy <= 0;
            done <= 0;
            pass <= 0;
            fail <= 0;

            write_count <= 0;
            read_count <= 0;
            error_count <= 0;

            overflow_count <= 0;
            underflow_count <= 0;
            simultaneous_count <= 0;
            replacement_count <= 0;

            reference_count <= 0;

            write_sequence <= 0;
            read_sequence <= 0;

            expected_valid <= 0;
            expected_overflow <= 0;
            expected_underflow <= 0;
            expected_data <= 0;

            traffic_rng <= 32'h1C2F2026;

            compare_enable <= 0;
            phase_count <= 0;

        end else begin

            if (compare_enable &&
                cycle_errors != 0) begin

                error_count <=
                    error_count + cycle_errors;

                fail <= 1;

            end

            if (busy && state != CLEAR_FIFO) begin

                traffic_rng <= next_rng(traffic_rng);

                expected_valid <= rd_accept;

                expected_overflow <=
                    wr_en && !wr_accept;

                expected_underflow <=
                    rd_en && !rd_accept;

                if (wr_accept) begin

                    write_count <= write_count + 1'b1;

                    write_sequence <=
                        write_sequence + 1'b1;

                end

                if (rd_accept) begin

                    read_count <= read_count + 1'b1;

                    expected_data <=
                        pattern(read_sequence);

                    read_sequence <=
                        read_sequence + 1'b1;

                end

                case ({wr_accept,rd_accept})

                    2'b10:
                        reference_count <=
                            reference_count + 1'b1;

                    2'b01:
                        reference_count <=
                            reference_count - 1'b1;

                    default:
                        reference_count <=
                            reference_count;

                endcase

                if (wr_en && !wr_accept)
                    overflow_count <=
                        overflow_count + 1'b1;

                if (rd_en && !rd_accept)
                    underflow_count <=
                        underflow_count + 1'b1;

                if (wr_accept && rd_accept) begin

                    simultaneous_count <=
                        simultaneous_count + 1'b1;

                    if (reference_count == DEPTH)
                        replacement_count <=
                            replacement_count + 1'b1;

                end

            end

            case (state)

                IDLE, COMPLETE: begin

                    if (start) begin

                        state <= CLEAR_FIFO;

                        busy <= 1;
                        done <= 0;
                        pass <= 0;
                        fail <= 0;

                        compare_enable <= 0;

                    end

                end

                CLEAR_FIFO: begin

                    write_count <= 0;
                    read_count <= 0;
                    error_count <= 0;

                    overflow_count <= 0;
                    underflow_count <= 0;
                    simultaneous_count <= 0;
                    replacement_count <= 0;

                    reference_count <= 0;

                    write_sequence <= 0;
                    read_sequence <= 0;

                    expected_valid <= 0;
                    expected_overflow <= 0;
                    expected_underflow <= 0;
                    expected_data <= 0;

                    traffic_rng <= 32'h1C2F2026;

                    phase_count <= 0;

                    compare_enable <= 1;

                    state <= EMPTY_TEST;

                end

                EMPTY_TEST: begin

                    if (phase_count == 7) begin

                        phase_count <= 0;
                        state <= FILL_FIFO;

                    end else
                        phase_count <= phase_count + 1'b1;

                end

                FILL_FIFO: begin

                    if (reference_count == DEPTH-1) begin

                        phase_count <= 0;
                        state <= OVERFLOW_TEST;

                    end

                end

                OVERFLOW_TEST: begin

                    if (phase_count == 7) begin

                        phase_count <= 0;
                        state <= REPLACE_TEST;

                    end else
                        phase_count <= phase_count + 1'b1;

                end

                REPLACE_TEST: begin

                    if (phase_count == 63) begin

                        phase_count <= 0;
                        state <= DRAIN_FIFO;

                    end else
                        phase_count <= phase_count + 1'b1;

                end

                DRAIN_FIFO: begin

                    if (reference_count == 0)
                        state <= RANDOM_TEST;

                end

                RANDOM_TEST: begin

                    if (write_count >= TARGET_TRANSFERS)
                        state <= FINAL_DRAIN;

                end

                FINAL_DRAIN: begin

                    if (reference_count == 0)
                        state <= FLUSH_CHECK;

                end

                FLUSH_CHECK: begin

                    state <= FINISH_TEST;

                end

                FINISH_TEST: begin

                    busy <= 0;
                    done <= 1;

                    compare_enable <= 0;

                    if (
                        !fail &&
                        error_count == 0 &&
                        cycle_errors == 0 &&
                        write_count == TARGET_TRANSFERS &&
                        read_count == TARGET_TRANSFERS &&
                        reference_count == 0 &&
                        occupancy == 0 &&
                        empty &&
                        overflow_count >= 8 &&
                        underflow_count >= 8 &&
                        replacement_count >= 64 &&
                        simultaneous_count >= 64
                    ) begin

                        pass <= 1;
                        fail <= 0;

                    end else begin

                        pass <= 0;
                        fail <= 1;

                    end

                    state <= COMPLETE;

                end

                default: begin

                    state <= IDLE;

                    busy <= 0;
                    done <= 1;
                    pass <= 0;
                    fail <= 1;

                    compare_enable <= 0;

                end

            endcase

        end

    end

endmodule
