`timescale 1ns/1ps

module fifo_boolean_top #(
    parameter integer TARGET_TRANSFERS = 1000000,
    parameter integer BIST_TIMEOUT_CYCLES = 100000000,
    parameter integer SNAPSHOT_TIMEOUT_CYCLES = 1024,
    parameter integer UART_BAUD_RATE = 115200,
    parameter integer DIGIT_REFRESH_HZ = 1000,

    parameter bit BUTTON_ACTIVE_LOW = 0,
    parameter bit LED_ACTIVE_LOW = 0,
    parameter bit SEG_ACTIVE_LOW = 1,
    parameter bit AN_ACTIVE_LOW = 1,
    parameter bit REVERSE_DIGITS = 0
)(
    input wire clk,
    input wire [0:0] btn,

    output wire [15:0] led,
    output wire UART_txd,

    output wire [3:0] D0_AN,
    output wire [7:0] D0_SEG,

    output wire [3:0] D1_AN,
    output wire [7:0] D1_SEG
);

    wire external_reset =
        BUTTON_ACTIVE_LOW ? ~btn[0] : btn[0];

    wire clk100;
    wire clk50;
    wire locked;

    wire common_arst_n;
    wire system_rst_n;
    wire read_rst_n;

    wire system_ready;
    wire read_ready;

    fifo_board_clock_gen clocks (
        .clk(clk),
        .mmcm_reset(1'b0),
        .clk_100mhz(clk100),
        .clk_50mhz(clk50),
        .locked(locked)
    );

    fifo_board_reset_ctrl reset_ctrl (
        .clk_100mhz(clk100),
        .clk_50mhz(clk50),
        .external_reset(external_reset),
        .mmcm_locked(locked),
        .common_arst_n(common_arst_n),
        .system_rst_n(system_rst_n),
        .read_rst_n(read_rst_n),
        .system_ready(system_ready),
        .read_ready(read_ready)
    );

    // Synchronous FIFO BIST

    wire sync_start;
    wire sync_busy;
    wire sync_done;
    wire sync_pass;
    wire sync_fail;

    wire [31:0] swrites;
    wire [31:0] sreads;
    wire [31:0] serrors;
    wire [31:0] soverflows;
    wire [31:0] sunderflows;
    wire [31:0] ssimultaneous;
    wire [31:0] sreplacements;
    wire [3:0] sync_phase;

    sync_fifo_bist #(
        .TARGET_TRANSFERS(TARGET_TRANSFERS)
    ) sync_bist (
        .clk(clk100),
        .rst_n(system_rst_n),
        .start(sync_start),

        .busy(sync_busy),
        .done(sync_done),
        .pass(sync_pass),
        .fail(sync_fail),

        .write_count(swrites),
        .read_count(sreads),
        .error_count(serrors),
        .overflow_count(soverflows),
        .underflow_count(sunderflows),
        .simultaneous_count(ssimultaneous),
        .replacement_count(sreplacements),
        .phase(sync_phase)
    );

    // Asynchronous FIFO BIST

    wire async_wr_ready;
    wire async_rd_ready;
    wire async_wr_done;
    wire async_rd_done;

    wire async_done;
    wire async_pass;
    wire async_fail;

    wire [31:0] awrites;
    wire [31:0] aoverflows;
    wire [31:0] awerrors;

    wire [31:0] areads;
    wire [31:0] aunderflows;
    wire [31:0] arerrors;
    wire [31:0] adata_checks;

    wire async_full_seen;
    wire async_empty_seen;

    wire [3:0] async_wr_phase;
    wire [3:0] async_rd_phase;

    async_fifo_bist #(
        .TARGET_TRANSFERS(TARGET_TRANSFERS)
    ) async_bist (
        .arst_n(common_arst_n),

        .wr_clk(clk100),
        .rd_clk(clk50),

        .wr_ready(async_wr_ready),
        .rd_ready(async_rd_ready),
        .wr_done(async_wr_done),
        .rd_done(async_rd_done),

        .done(async_done),
        .pass(async_pass),
        .fail(async_fail),

        .write_count(awrites),
        .overflow_count(aoverflows),
        .write_error_count(awerrors),

        .read_count(areads),
        .underflow_count(aunderflows),
        .read_error_count(arerrors),
        .data_check_count(adata_checks),

        .full_seen(async_full_seen),
        .empty_seen(async_empty_seen),

        .wr_phase(async_wr_phase),
        .rd_phase(async_rd_phase)
    );

    // Board supervisor

    wire running;
    wire supervisor_done;
    wire supervisor_pass;
    wire supervisor_fail;
    wire supervisor_timeout;

    wire [7:0] supervisor_error;
    wire [31:0] elapsed_cycles;

    wire sync_completed;
    wire async_completed;
    wire report_trigger;
    wire [2:0] supervisor_state;

    fifo_board_supervisor #(
        .TIMEOUT_CYCLES(BIST_TIMEOUT_CYCLES)
    ) supervisor (
        .clk(clk100),
        .rst_n(system_rst_n),

        .system_ready(system_ready),
        .read_ready_async(read_ready),

        .sync_start(sync_start),
        .sync_busy(sync_busy),
        .sync_done(sync_done),
        .sync_pass(sync_pass),
        .sync_fail(sync_fail),

        .async_pass_async(async_pass),
        .async_fail_async(async_fail),

        .running(running),
        .done(supervisor_done),
        .pass(supervisor_pass),
        .fail(supervisor_fail),
        .timeout(supervisor_timeout),

        .error_code(supervisor_error),
        .elapsed_cycles(elapsed_cycles),

        .sync_completed(sync_completed),
        .async_completed(async_completed),

        .report_trigger(report_trigger),
        .state_debug(supervisor_state)
    );

    // Display readiness synchronization

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] display_read_ready_sync;

    always_ff @(posedge clk100 or negedge system_rst_n) begin
        if (!system_rst_n)
            display_read_ready_sync <= 2'b00;
        else
            display_read_ready_sync <= {
                display_read_ready_sync[0],
                read_ready
            };
    end

    // Atomic read-domain counter snapshot

    wire snapshot_ready;
    wire snapshot_busy;
    wire snapshot_pulse;
    wire [127:0] snapshot_data;

    logic snapshot_request;

    fifo_cdc_snapshot #(
        .DATA_WIDTH(128),
        .SETTLE_CYCLES(2)
    ) counter_snapshot (
        .arst_n(common_arst_n),

        .dst_clk(clk100),
        .request(snapshot_request),

        .ready(snapshot_ready),
        .busy(snapshot_busy),
        .valid(snapshot_pulse),
        .snapshot_data(snapshot_data),

        .src_clk(clk50),
        .source_data({
            areads,
            aunderflows,
            arerrors,
            adata_checks
        })
    );

    // Stable reporting registers

    logic [31:0] report_swrites;
    logic [31:0] report_sreads;
    logic [31:0] report_serrors;
    logic [31:0] report_soverflows;
    logic [31:0] report_sunderflows;

    logic [31:0] report_awrites;
    logic [31:0] report_aoverflows;
    logic [31:0] report_awerrors;

    logic [31:0] report_areads;
    logic [31:0] report_aunderflows;
    logic [31:0] report_arerrors;
    logic [31:0] report_adata_checks;

    logic report_sync_pass;
    logic report_async_pass;

    logic snapshot_valid;

    logic final_pass;
    logic final_fail;
    logic final_timeout;
    logic [7:0] final_error;

    logic report_start;
    wire report_ready;
    wire report_busy;
    wire report_done;

    logic report_finished;

    logic [31:0] snapshot_timer;

    typedef enum logic [2:0] {
        WAIT_RESULT,
        REQUEST_SNAPSHOT,
        WAIT_SNAPSHOT,
        START_REPORT,
        WAIT_REPORT,
        REPORT_COMPLETE
    } report_state_t;

    report_state_t report_state;

    always_ff @(posedge clk100 or negedge system_rst_n) begin

        if (!system_rst_n) begin

            report_state <= WAIT_RESULT;

            snapshot_request <= 0;
            snapshot_timer <= 0;
            snapshot_valid <= 0;

            report_start <= 0;
            report_finished <= 0;

            report_swrites <= 0;
            report_sreads <= 0;
            report_serrors <= 0;
            report_soverflows <= 0;
            report_sunderflows <= 0;

            report_awrites <= 0;
            report_aoverflows <= 0;
            report_awerrors <= 0;

            report_areads <= 0;
            report_aunderflows <= 0;
            report_arerrors <= 0;
            report_adata_checks <= 0;

            report_sync_pass <= 0;
            report_async_pass <= 0;

            final_pass <= 0;
            final_fail <= 0;
            final_timeout <= 0;
            final_error <= 0;

        end else begin

            snapshot_request <= 0;
            report_start <= 0;

            case (report_state)

                WAIT_RESULT: begin

                    if (report_trigger) begin

                        // Capture local-domain counters.
                        // Failure reports may contain partial counts.

                        report_swrites <= swrites;
                        report_sreads <= sreads;
                        report_serrors <= serrors;
                        report_soverflows <= soverflows;
                        report_sunderflows <= sunderflows;

                        report_awrites <= awrites;
                        report_aoverflows <= aoverflows;
                        report_awerrors <= awerrors;

                        report_sync_pass <= sync_completed;
                        report_async_pass <= async_completed;

                        final_fail <= supervisor_fail;
                        final_timeout <= supervisor_timeout;
                        final_error <= supervisor_error;

                        snapshot_timer <= 0;
                        report_state <= REQUEST_SNAPSHOT;

                    end

                end

                REQUEST_SNAPSHOT: begin

                    if (snapshot_ready) begin

                        snapshot_request <= 1;
                        report_state <= WAIT_SNAPSHOT;

                    end else if (
                        snapshot_timer >= SNAPSHOT_TIMEOUT_CYCLES-1
                    ) begin

                        snapshot_valid <= 0;
                        final_pass <= 0;
                        final_fail <= 1;
                        final_timeout <= 1;

                        if (final_error == 0)
                            final_error <= 8'h07;

                        report_state <= START_REPORT;

                    end else begin
                        snapshot_timer <= snapshot_timer + 1;
                    end

                end

                WAIT_SNAPSHOT: begin

                    if (snapshot_pulse) begin

                        {
                            report_areads,
                            report_aunderflows,
                            report_arerrors,
                            report_adata_checks
                        } <= snapshot_data;

                        snapshot_valid <= 1;

                        if (supervisor_pass) begin

                            // Independent terminal counter checks.

                            if (
                                report_swrites == TARGET_TRANSFERS &&
                                report_sreads == TARGET_TRANSFERS &&
                                report_serrors == 0 &&
                                report_awrites == TARGET_TRANSFERS &&
                                report_awerrors == 0 &&
                                snapshot_data[127:96] == TARGET_TRANSFERS &&
                                snapshot_data[63:32] == 0 &&
                                snapshot_data[31:0] == TARGET_TRANSFERS
                            ) begin

                                final_pass <= 1;
                                final_fail <= 0;

                            end else begin

                                final_pass <= 0;
                                final_fail <= 1;
                                final_error <= 8'h08;

                            end

                        end

                        report_state <= START_REPORT;

                    end else if (
                        snapshot_timer >= SNAPSHOT_TIMEOUT_CYCLES-1
                    ) begin

                        snapshot_valid <= 0;
                        final_pass <= 0;
                        final_fail <= 1;
                        final_timeout <= 1;

                        if (final_error == 0)
                            final_error <= 8'h07;

                        report_state <= START_REPORT;

                    end else begin
                        snapshot_timer <= snapshot_timer + 1;
                    end

                end

                START_REPORT: begin

                    if (report_ready) begin
                        report_start <= 1;
                        report_state <= WAIT_REPORT;
                    end

                end

                WAIT_REPORT: begin

                    if (report_done) begin
                        report_finished <= 1;
                        report_state <= REPORT_COMPLETE;
                    end

                end

                REPORT_COMPLETE: begin
                    // Results remain stable until reset.
                end

                default: begin
                    report_state <= WAIT_RESULT;
                end

            endcase

        end

    end

    // UART reporting using actual BIST results

    fifo_board_uart_report #(
        .CLK_FREQ_HZ(100000000),
        .BAUD_RATE(UART_BAUD_RATE)
    ) uart_report (
        .clk(clk100),
        .rst_n(system_rst_n),
        .start(report_start),

        .sync_writes(report_swrites),
        .sync_reads(report_sreads),
        .sync_errors(report_serrors),
        .sync_overflows(report_soverflows),
        .sync_underflows(report_sunderflows),

        .async_writes(report_awrites),
        .async_reads(report_areads),
        .async_write_errors(report_awerrors),
        .async_read_errors(report_arerrors),
        .async_data_checks(report_adata_checks),
        .async_overflows(report_aoverflows),
        .async_underflows(report_aunderflows),

        .sync_pass(report_sync_pass),
        .async_pass(report_async_pass),
        .snapshot_valid(snapshot_valid),

        .final_pass(final_pass),
        .final_fail(final_fail),
        .timeout(final_timeout),
        .error_code(final_error),

        .ready(report_ready),
        .busy(report_busy),
        .done(report_done),

        .uart_tx(UART_txd)
    );

    // Board status display

    fifo_board_display #(
        .CLK_FREQ_HZ(100000000),
        .DIGIT_REFRESH_HZ(DIGIT_REFRESH_HZ),
        .LED_ACTIVE_LOW(LED_ACTIVE_LOW),
        .SEG_ACTIVE_LOW(SEG_ACTIVE_LOW),
        .AN_ACTIVE_LOW(AN_ACTIVE_LOW),
        .REVERSE_DIGITS(REVERSE_DIGITS)
    ) display_ctrl (
        .clk(clk100),
        .rst_n(system_rst_n),

        .system_ready(system_ready),
        .read_ready(display_read_ready_sync[1]),
        .mmcm_locked(locked),

        .running(running),
        .sync_pass(report_sync_pass),
        .async_pass(report_async_pass),

        .final_pass(final_pass),
        .final_fail(final_fail),
        .timeout(final_timeout),

        .snapshot_valid(snapshot_valid),

        .report_busy(report_busy),
        .report_done(report_finished),

        .error_code(final_error),

        .led(led),
        .D0_AN(D0_AN),
        .D0_SEG(D0_SEG),
        .D1_AN(D1_AN),
        .D1_SEG(D1_SEG)
    );

endmodule
