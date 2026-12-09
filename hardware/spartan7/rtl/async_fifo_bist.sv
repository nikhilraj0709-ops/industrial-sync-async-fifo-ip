`timescale 1ns/1ps

// ============================================================
// Industrial FIFO IP - Asynchronous FIFO Hardware BIST
//
// Automatic test execution following coordinated reset.
// Write and read engines operate in separate clock domains.
//
// All multi-bit counters remain in their native domains.
// Only stable single-bit completion and status signals cross
// clock domains through two-stage synchronizers.
//
// Overall done/pass/fail outputs belong to the read domain.
// Restart is performed using the common external reset.
// ============================================================

module async_fifo_bist #(

    parameter integer TARGET_TRANSFERS = 1000000

)(

    input  logic arst_n,

    input  logic wr_clk,
    input  logic rd_clk,

    output logic wr_ready,
    output logic rd_ready,

    output logic wr_done,
    output logic rd_done,

    output logic done,
    output logic pass,
    output logic fail,

    // Write-domain diagnostic counters.

    output logic [31:0] write_count,
    output logic [31:0] overflow_count,
    output logic [31:0] write_error_count,

    // Read-domain diagnostic counters.

    output logic [31:0] read_count,
    output logic [31:0] underflow_count,
    output logic [31:0] read_error_count,

    output logic [31:0] data_check_count,

    output logic full_seen,
    output logic empty_seen,

    output logic [3:0] wr_phase,
    output logic [3:0] rd_phase

);

    localparam integer DATA_WIDTH = 8;
    localparam integer DEPTH = 16;

    localparam logic [31:0] TARGET =
        TARGET_TRANSFERS;

    initial begin

        if (TARGET_TRANSFERS < 32)
            $fatal(1,
                "TARGET_TRANSFERS must be >= 32");

    end

    // --------------------------------------------------------
    // Local reset synchronization.
    // --------------------------------------------------------

    logic wr_rst_n;
    logic rd_rst_n;

    reset_synchronizer #(
        .STAGES(2)
    ) wr_bist_reset (

        .clk(wr_clk),
        .arst_n(arst_n),
        .srst_n(wr_rst_n)

    );

    reset_synchronizer #(
        .STAGES(2)
    ) rd_bist_reset (

        .clk(rd_clk),
        .arst_n(arst_n),
        .srst_n(rd_rst_n)

    );

    // --------------------------------------------------------
    // FIFO interface.
    // --------------------------------------------------------

    logic wr_en;
    logic rd_en;

    logic [7:0] wr_data;
    logic [7:0] rd_data;

    logic full;
    logic empty;

    logic overflow;
    logic underflow;

    logic rd_valid;

    logic wr_accept;
    logic rd_accept;

    assign wr_accept =
        wr_ready && wr_en && !full;

    assign rd_accept =
        rd_ready && rd_en && !empty;

    async_fifo_reset_safe #(

        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH),
        .RESET_STAGES(2)

    ) fifo_dut (

        .arst_n(arst_n),

        .wr_clk(wr_clk),
        .wr_en(wr_en),
        .wr_data(wr_data),

        .wr_ready(wr_ready),
        .full(full),
        .overflow(overflow),

        .rd_clk(rd_clk),
        .rd_en(rd_en),

        .rd_ready(rd_ready),
        .rd_data(rd_data),
        .rd_valid(rd_valid),
        .empty(empty),
        .underflow(underflow)

    );

    // --------------------------------------------------------
    // Deterministic sequence generator.
    //
    // Reader generates expected data using its own independent
    // accepted-read index, not the writer's current counter.
    // --------------------------------------------------------

    function automatic logic [7:0] sequence_data(

        input logic [31:0] index

    );

        logic [31:0] mixed;

        begin

            mixed = index ^ (index >> 11);

            mixed = mixed ^ (mixed << 7);

            mixed = mixed ^ (mixed >> 13);

            sequence_data =
                mixed[7:0] ^
                mixed[15:8] ^
                mixed[23:16] ^
                mixed[31:24];

        end

    endfunction

    function automatic logic [31:0] xorshift32(

        input logic [31:0] state

    );

        logic [31:0] next_state;

        begin

            next_state =
                state ^ (state << 13);

            next_state =
                next_state ^ (next_state >> 17);

            next_state =
                next_state ^ (next_state << 5);

            xorshift32 = next_state;

        end

    endfunction

    // --------------------------------------------------------
    // Write-domain state machine.
    // --------------------------------------------------------

    typedef enum logic [3:0] {

        W_WAIT_READY = 4'd0,
        W_FILL       = 4'd1,
        W_RANDOM     = 4'd2,
        W_SETTLE     = 4'd3,
        W_COMPLETE   = 4'd4

    } wr_state_t;

    wr_state_t wr_state;

    assign wr_phase = wr_state;

    logic [31:0] wr_rng;

    logic wr_expected_overflow;
    logic wr_response_pending;

    logic initial_full_test_done;

    logic write_failed;

    logic wr_terminal_pass;
    logic wr_terminal_fail;

    logic wr_mismatch;

    assign wr_mismatch =
        wr_response_pending &&
        (overflow != wr_expected_overflow);

    always_comb begin

        wr_en = 1'b0;

        wr_data = sequence_data(write_count);

        if (wr_ready && write_count < TARGET) begin

            case (wr_state)

                W_FILL:
                    wr_en = 1'b1;

                W_RANDOM:
                    wr_en =
                        wr_rng[0] || wr_rng[5];

                default:
                    wr_en = 1'b0;

            endcase

        end

    end

    always_ff @(posedge wr_clk or negedge wr_rst_n)
    begin

        if (!wr_rst_n) begin

            wr_state <= W_WAIT_READY;

            wr_rng <= 32'h1C2F2026;

            write_count <= 0;
            overflow_count <= 0;
            write_error_count <= 0;

            write_failed <= 1'b0;
            wr_terminal_pass <= 1'b0;
            wr_terminal_fail <= 1'b0;

            wr_expected_overflow <= 0;
            wr_response_pending <= 0;

            initial_full_test_done <= 0;

            full_seen <= 0;
            wr_done <= 0;

        end else begin

            if (wr_ready &&
                wr_state != W_COMPLETE) begin

                wr_rng <= xorshift32(wr_rng);

                wr_expected_overflow <=
                    wr_en && full;

                wr_response_pending <= 1'b1;

                if (wr_accept)
                    write_count <= write_count + 1'b1;

                if (wr_en && full)
                    overflow_count <=
                        overflow_count + 1'b1;

                if (full)
                    full_seen <= 1'b1;

                if (wr_mismatch) begin

                    write_error_count <=
                        write_error_count + 1'b1;

                    write_failed <= 1'b1;

                end

            end

            case (wr_state)

                W_WAIT_READY: begin

                    if (wr_ready)
                        wr_state <= W_FILL;

                end

                W_FILL: begin

                    // Reader remains disabled until an
                    // intentional overflow has occurred.

                    if (overflow_count >= 8) begin

                        initial_full_test_done <= 1'b1;

                        wr_state <= W_RANDOM;

                    end

                end

                W_RANDOM: begin

                    if (write_count == TARGET)
                        wr_state <= W_SETTLE;

                end

                W_SETTLE: begin

                    // Final registered FIFO response is
                    // checked before completion is latched.

                    wr_state <= W_COMPLETE;

                    wr_done <= 1'b1;

                    if (write_failed ||
                        wr_mismatch ||
                        write_error_count != 0 ||
                        write_count != TARGET ||
                        overflow_count < 8 ||
                        !full_seen) begin

                        wr_terminal_pass <= 1'b0;
                        wr_terminal_fail <= 1'b1;

                    end else begin

                        wr_terminal_pass <= 1'b1;
                        wr_terminal_fail <= 1'b0;

                    end

                end

                W_COMPLETE: begin

                    wr_done <= 1'b1;

                end

                default:
                    wr_state <= W_WAIT_READY;

            endcase

        end

    end

    // --------------------------------------------------------
    // Write-to-read domain status synchronization.
    //
    // No multi-bit binary counter crosses the clock boundary.
    // --------------------------------------------------------

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] fill_done_sync;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] wr_pass_sync;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] wr_fail_sync;

    always_ff @(posedge rd_clk or negedge rd_rst_n)
    begin

        if (!rd_rst_n) begin

            fill_done_sync <= 0;
            wr_pass_sync <= 0;
            wr_fail_sync <= 0;

        end else begin

            fill_done_sync <= {

                fill_done_sync[0],
                initial_full_test_done

            };

            wr_pass_sync <= {
                wr_pass_sync[0],
                wr_terminal_pass
            };

            wr_fail_sync <= {
                wr_fail_sync[0],
                wr_terminal_fail
            };

        end

    end

    // --------------------------------------------------------
    // Read-domain state machine.
    // --------------------------------------------------------

    typedef enum logic [3:0] {

        R_WAIT_READY = 4'd0,
        R_WAIT_FILL  = 4'd1,
        R_RANDOM     = 4'd2,
        R_EMPTY_TEST = 4'd3,
        R_SETTLE     = 4'd4,
        R_WAIT_DONE  = 4'd5,
        R_COMPLETE   = 4'd6

    } rd_state_t;

    rd_state_t rd_state;

    assign rd_phase = rd_state;

    logic [31:0] rd_rng;

    logic rd_expected_valid;
    logic rd_expected_underflow;

    logic [7:0] rd_expected_data;

    logic rd_response_pending;

    logic [3:0] empty_test_count;

    // Terminal status replaces fixed completion delay.

    logic [2:0] rd_mismatches;

    // Independent read-response comparison.

    always_comb begin

        rd_mismatches = 0;

        if (rd_response_pending) begin

            if (rd_valid != rd_expected_valid)
                rd_mismatches =
                    rd_mismatches + 1'b1;

            if (underflow != rd_expected_underflow)
                rd_mismatches =
                    rd_mismatches + 1'b1;

            if (rd_expected_valid &&
                rd_data != rd_expected_data)
                rd_mismatches =
                    rd_mismatches + 1'b1;

        end

    end

    always_comb begin

        rd_en = 1'b0;

        if (rd_ready) begin

            case (rd_state)

                R_RANDOM: begin

                    if (read_count < TARGET)
                        rd_en =
                            rd_rng[1] ||
                            rd_rng[9];

                end

                R_EMPTY_TEST: begin

                    if (empty_test_count < 8)
                        rd_en = 1'b1;

                end

                default:
                    rd_en = 1'b0;

            endcase

        end

    end

    always_ff @(posedge rd_clk or negedge rd_rst_n)
    begin

        if (!rd_rst_n) begin

            rd_state <= R_WAIT_READY;

            rd_rng <= 32'hA57D2026;

            read_count <= 0;
            underflow_count <= 0;
            read_error_count <= 0;
            data_check_count <= 0;

            rd_expected_valid <= 0;
            rd_expected_underflow <= 0;
            rd_expected_data <= 0;
            rd_response_pending <= 0;

            empty_test_count <= 0;
            // No completion delay counter required.

            empty_seen <= 0;

            rd_done <= 0;
            done <= 0;
            pass <= 0;
            fail <= 0;

        end else begin

            if (rd_ready &&
                rd_state != R_COMPLETE) begin

                rd_rng <= xorshift32(rd_rng);

                rd_expected_valid <= rd_accept;

                rd_expected_underflow <=
                    rd_en && empty;

                rd_response_pending <= 1'b1;

                if (rd_accept) begin

                    rd_expected_data <=
                        sequence_data(read_count);

                    read_count <=
                        read_count + 1'b1;

                end

                if (rd_response_pending &&
                    rd_expected_valid)
                    data_check_count <=
                        data_check_count + 1'b1;

                if (rd_en && empty)
                    underflow_count <=
                        underflow_count + 1'b1;

                if (empty)
                    empty_seen <= 1'b1;

                if (rd_mismatches != 0)
                    read_error_count <=
                        read_error_count +
                        {29'd0,rd_mismatches};

            end

            case (rd_state)

                R_WAIT_READY: begin

                    if (rd_ready)
                        rd_state <= R_WAIT_FILL;

                end

                R_WAIT_FILL: begin

                    if (fill_done_sync[1])
                        rd_state <= R_RANDOM;

                end

                R_RANDOM: begin

                    if (read_count == TARGET)
                        rd_state <= R_EMPTY_TEST;

                end

                R_EMPTY_TEST: begin

                    if (empty_test_count < 8)
                        empty_test_count <=
                            empty_test_count + 1'b1;

                    else
                        rd_state <= R_SETTLE;

                end

                R_SETTLE: begin

                    rd_done <= 1'b1;

                    rd_state <= R_WAIT_DONE;

                end

                R_WAIT_DONE: begin

                    // Exactly one registered terminal
                    // status is asserted per write run.

                    if (wr_pass_sync[1] ||
                        wr_fail_sync[1]) begin

                        done <= 1'b1;

                        if (
                            wr_pass_sync[1] &&
                            !wr_fail_sync[1] &&

                            read_error_count == 0 &&
                            rd_mismatches == 0 &&

                            read_count == TARGET &&
                            data_check_count == TARGET &&

                            underflow_count >= 8 &&
                            empty
                        ) begin

                            pass <= 1'b1;
                            fail <= 1'b0;

                        end else begin

                            pass <= 1'b0;
                            fail <= 1'b1;

                        end

                        rd_state <= R_COMPLETE;

                    end

                end

                

                R_COMPLETE: begin

                    done <= 1'b1;

                end

                default:
                    rd_state <= R_WAIT_READY;

            endcase

        end

    end

endmodule

