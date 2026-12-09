`timescale 1ns/1ps

module fifo_board_supervisor #(
    parameter integer TIMEOUT_CYCLES = 100000000
)(
    input  logic clk,
    input  logic rst_n,

    // Local board readiness.
    input  logic system_ready,

    // Read-domain readiness.
    input  logic read_ready_async,

    // Synchronous BIST interface.
    output logic sync_start,

    input  logic sync_busy,
    input  logic sync_done,
    input  logic sync_pass,
    input  logic sync_fail,

    // Asynchronous BIST terminal status.
    // PASS and FAIL must remain stable until reset.
    input  logic async_pass_async,
    input  logic async_fail_async,

    // Supervisor status.
    output logic running,
    output logic done,
    output logic pass,
    output logic fail,
    output logic timeout,

    output logic [7:0] error_code,
    output logic [31:0] elapsed_cycles,

    output logic sync_completed,
    output logic async_completed,

    output logic report_trigger,
    output logic [2:0] state_debug
);

    localparam logic [7:0] ERR_NONE          = 8'h00;
    localparam logic [7:0] ERR_SYNC_FAIL     = 8'h01;
    localparam logic [7:0] ERR_ASYNC_FAIL    = 8'h02;
    localparam logic [7:0] ERR_TIMEOUT       = 8'h03;
    localparam logic [7:0] ERR_SYNC_STATUS   = 8'h04;
    localparam logic [7:0] ERR_ASYNC_STATUS  = 8'h05;
    localparam logic [7:0] ERR_READY_LOST    = 8'h06;

    typedef enum logic [2:0] {
        WAIT_READY = 3'd0,
        START_SYNC = 3'd1,
        MONITOR    = 3'd2,
        COMPLETE   = 3'd3
    } state_t;

    state_t state;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] read_ready_sync;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] async_pass_sync;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] async_fail_sync;

    logic sync_success;
    logic async_success;

    logic sync_started;

    wire read_ready = read_ready_sync[1];
    wire async_pass = async_pass_sync[1];
    wire async_fail = async_fail_sync[1];

    initial begin

        if (TIMEOUT_CYCLES < 16)
            $fatal(1, "TIMEOUT_CYCLES must be >= 16");

    end

    // ==========================================
    // Single-bit CDC synchronizers
    // ==========================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            read_ready_sync <= '0;
            async_pass_sync <= '0;
            async_fail_sync <= '0;

        end else begin

            read_ready_sync <= {
                read_ready_sync[0],
                read_ready_async
            };

            async_pass_sync <= {
                async_pass_sync[0],
                async_pass_async
            };

            async_fail_sync <= {
                async_fail_sync[0],
                async_fail_async
            };

        end
    end

    assign state_debug = state;

    // ==========================================
    // Supervisor state machine
    // ==========================================

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= WAIT_READY;

            sync_start <= 1'b0;

            running <= 1'b0;
            done <= 1'b0;
            pass <= 1'b0;
            fail <= 1'b0;
            timeout <= 1'b0;

            error_code <= ERR_NONE;
            elapsed_cycles <= '0;

            sync_completed <= 1'b0;
            async_completed <= 1'b0;

            sync_success <= 1'b0;
            async_success <= 1'b0;

            sync_started <= 1'b0;

            report_trigger <= 1'b0;

        end else begin

            // One-cycle pulse defaults.
            sync_start <= 1'b0;
            report_trigger <= 1'b0;

            case (state)

                WAIT_READY: begin

                    if (system_ready && read_ready) begin

                        state <= START_SYNC;

                    end else if (
                        elapsed_cycles >= TIMEOUT_CYCLES - 1
                    ) begin

                        done <= 1'b1;
                        fail <= 1'b1;
                        timeout <= 1'b1;

                        error_code <= ERR_TIMEOUT;

                        report_trigger <= 1'b1;

                        state <= COMPLETE;

                    end else begin

                        elapsed_cycles <= elapsed_cycles + 1'b1;

                    end

                end

                START_SYNC: begin

                    if (!system_ready || !read_ready) begin

                        done <= 1'b1;
                        fail <= 1'b1;

                        error_code <= ERR_READY_LOST;

                        report_trigger <= 1'b1;

                        state <= COMPLETE;

                    end else begin

                        sync_start <= 1'b1;

                        running <= 1'b1;

                        elapsed_cycles <= '0;

                        state <= MONITOR;

                    end

                end

                MONITOR: begin

                    if (sync_busy)
                        sync_started <= 1'b1;

                    if (sync_done || sync_fail)
                        sync_completed <= 1'b1;

                    if (async_pass || async_fail)
                        async_completed <= 1'b1;

                    if (
                        sync_done &&
                        sync_pass &&
                        !sync_fail &&
                        sync_started
                    )
                        sync_success <= 1'b1;

                    if (async_pass && !async_fail)
                        async_success <= 1'b1;

                    if (
                        elapsed_cycles < TIMEOUT_CYCLES
                    )
                        elapsed_cycles <= elapsed_cycles + 1'b1;

                    // Priority 1: readiness loss.

                    if (!system_ready || !read_ready) begin

                        running <= 1'b0;
                        done <= 1'b1;
                        fail <= 1'b1;

                        error_code <= ERR_READY_LOST;

                        report_trigger <= 1'b1;

                        state <= COMPLETE;

                    // Priority 2: contradictory status.

                    end else if (
                        (sync_pass && sync_fail) ||
                        (sync_pass && !sync_done) ||
                        (sync_done && !sync_started) ||
                        (sync_done && !sync_pass && !sync_fail)
                    ) begin

                        running <= 1'b0;
                        done <= 1'b1;
                        fail <= 1'b1;

                        error_code <= ERR_SYNC_STATUS;

                        report_trigger <= 1'b1;

                        state <= COMPLETE;

                    end else if (
                        async_pass && async_fail
                    ) begin

                        running <= 1'b0;
                        done <= 1'b1;
                        fail <= 1'b1;

                        error_code <= ERR_ASYNC_STATUS;

                        report_trigger <= 1'b1;

                        state <= COMPLETE;

                    // Priority 3: reported BIST failure.

                    end else if (sync_fail) begin

                        running <= 1'b0;
                        done <= 1'b1;
                        fail <= 1'b1;

                        error_code <= ERR_SYNC_FAIL;

                        report_trigger <= 1'b1;

                        state <= COMPLETE;

                    end else if (async_fail) begin

                        running <= 1'b0;
                        done <= 1'b1;
                        fail <= 1'b1;

                        error_code <= ERR_ASYNC_FAIL;

                        report_trigger <= 1'b1;

                        state <= COMPLETE;

                    // Priority 4: successful completion.

                    end else if (
                        (sync_success ||
                         (sync_done &&
                          sync_pass &&
                          sync_started)) &&
                        (async_success || async_pass)
                    ) begin

                        running <= 1'b0;

                        done <= 1'b1;
                        pass <= 1'b1;
                        fail <= 1'b0;

                        error_code <= ERR_NONE;

                        sync_completed <= 1'b1;
                        async_completed <= 1'b1;

                        report_trigger <= 1'b1;

                        state <= COMPLETE;

                    // Priority 5: watchdog timeout.

                    end else if (
                        elapsed_cycles >= TIMEOUT_CYCLES - 1
                    ) begin

                        running <= 1'b0;

                        done <= 1'b1;
                        fail <= 1'b1;
                        timeout <= 1'b1;

                        error_code <= ERR_TIMEOUT;

                        report_trigger <= 1'b1;

                        state <= COMPLETE;

                    end

                end

                COMPLETE: begin

                    // Terminal result remains stable
                    // until a common system reset.

                    running <= 1'b0;

                end

                default: begin

                    running <= 1'b0;

                    done <= 1'b1;
                    pass <= 1'b0;
                    fail <= 1'b1;

                    error_code <= ERR_SYNC_STATUS;

                    report_trigger <= 1'b1;

                    state <= COMPLETE;

                end

            endcase

        end
    end

endmodule
