`timescale 1ns/1ps

module fifo_cdc_snapshot #(
    parameter integer DATA_WIDTH = 128,
    parameter integer SETTLE_CYCLES = 2
)(
    input  logic arst_n,

    // Destination / requesting domain.
    input  logic dst_clk,
    input  logic request,

    output logic ready,
    output logic busy,
    output logic valid,
    output logic [DATA_WIDTH-1:0] snapshot_data,

    // Source / counter domain.
    input  logic src_clk,
    input  logic [DATA_WIDTH-1:0] source_data
);

    localparam integer WAIT_WIDTH =
        (SETTLE_CYCLES < 2) ?
        1 : $clog2(SETTLE_CYCLES + 1);

    logic src_rst_n;
    logic dst_rst_n;

    logic request_toggle;
    logic acknowledge_toggle;

    logic [DATA_WIDTH-1:0] source_hold;

    logic [WAIT_WIDTH-1:0] settle_count;

    logic src_online;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] request_sync;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] acknowledge_sync;

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [1:0] source_online_sync;

    typedef enum logic [1:0] {
        IDLE       = 2'd0,
        WAIT_ACK   = 2'd1,
        WAIT_DATA  = 2'd2
    } state_t;

    state_t state;

    initial begin
        if (DATA_WIDTH < 1)
            $fatal(1, "DATA_WIDTH must be positive");

        if (SETTLE_CYCLES < 2)
            $fatal(1, "SETTLE_CYCLES must be >= 2");
    end

    // Coordinated reset:
    // asynchronous assertion and local release.

    reset_synchronizer #(
        .STAGES(2)
    ) src_reset_sync (
        .clk(src_clk),
        .arst_n(arst_n),
        .srst_n(src_rst_n)
    );

    reset_synchronizer #(
        .STAGES(2)
    ) dst_reset_sync (
        .clk(dst_clk),
        .arst_n(arst_n),
        .srst_n(dst_rst_n)
    );

    assign ready =
        dst_rst_n &&
        source_online_sync[1] &&
        (state == IDLE);

    assign busy =
        dst_rst_n &&
        (state != IDLE);

    // ==========================================
    // Source domain
    // ==========================================

    always_ff @(posedge src_clk or negedge src_rst_n) begin

        if (!src_rst_n) begin

            request_sync <= '0;
            acknowledge_toggle <= 1'b0;

            source_hold <= '0;
            src_online <= 1'b0;

        end else begin

            src_online <= 1'b1;

            request_sync <= {
                request_sync[0],
                request_toggle
            };

            if (request_sync[1] != acknowledge_toggle) begin

                // Atomic source-domain capture.
                source_hold <= source_data;

                // Held data cannot change again
                // until a new request arrives.
                acknowledge_toggle <= request_sync[1];

            end

        end

    end

    // ==========================================
    // Destination control synchronizers
    // ==========================================

    always_ff @(posedge dst_clk or negedge dst_rst_n) begin

        if (!dst_rst_n) begin

            acknowledge_sync <= '0;
            source_online_sync <= '0;

        end else begin

            acknowledge_sync <= {
                acknowledge_sync[0],
                acknowledge_toggle
            };

            source_online_sync <= {
                source_online_sync[0],
                src_online
            };

        end

    end

    // ==========================================
    // Destination snapshot controller
    // ==========================================

    always_ff @(posedge dst_clk or negedge dst_rst_n) begin

        if (!dst_rst_n) begin

            request_toggle <= 1'b0;

            snapshot_data <= '0;
            valid <= 1'b0;

            settle_count <= '0;

            state <= IDLE;

        end else begin

            valid <= 1'b0;

            case (state)

                IDLE: begin

                    if (request && ready) begin

                        request_toggle <= ~request_toggle;

                        state <= WAIT_ACK;

                    end

                end

                WAIT_ACK: begin

                    if (
                        acknowledge_sync[1] ==
                        request_toggle
                    ) begin

                        settle_count <= '0;

                        state <= WAIT_DATA;

                    end

                end

                WAIT_DATA: begin

                    if (
                        settle_count ==
                        WAIT_WIDTH'(SETTLE_CYCLES - 1)
                    ) begin

                        snapshot_data <= source_hold;

                        valid <= 1'b1;

                        state <= IDLE;

                    end else begin

                        settle_count <= settle_count + 1'b1;

                    end

                end

                default: begin

                    state <= IDLE;

                end

            endcase

        end

    end

endmodule
