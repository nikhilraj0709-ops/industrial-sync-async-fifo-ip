`timescale 1ns/1ps

module fifo_board_reset_ctrl #(
    parameter integer RELEASE_CYCLES = 32
)(
    input wire clk_100mhz,
    input wire clk_50mhz,

    input wire external_reset,
    input wire mmcm_locked,

    output wire common_arst_n,
    output wire system_rst_n,
    output wire read_rst_n,

    output wire system_ready,
    output wire read_ready
);

    localparam integer COUNT_WIDTH =
        (RELEASE_CYCLES < 2)
        ? 1 : $clog2(RELEASE_CYCLES + 1);

    wire startup_arst_n;
    wire startup_rst_n;

    reg [COUNT_WIDTH-1:0] startup_count;
    reg release_enable;

    initial begin
        if (RELEASE_CYCLES < 2)
            $fatal(1, "Invalid reset release cycle count");
    end

    // Reset asserted when the external reset is active
    // or when the MMCM loses lock.

    assign startup_arst_n =
        mmcm_locked && !external_reset;

    // Safe release into the 100 MHz startup domain.

    reset_synchronizer #(
        .STAGES(2)
    ) startup_reset_sync (
        .clk(clk_100mhz),
        .arst_n(startup_arst_n),
        .srst_n(startup_rst_n)
    );

    // Additional stable-clock startup interval.

    always @(posedge clk_100mhz or negedge startup_rst_n)
    begin
        if (!startup_rst_n) begin

            startup_count <= '0;
            release_enable <= 1'b0;

        end else if (!release_enable) begin

            if (startup_count == RELEASE_CYCLES - 1) begin

                release_enable <= 1'b1;

            end else begin

                startup_count <= startup_count + 1'b1;

            end
        end
    end

    // Common asynchronous reset for reset-safe FIFO BIST.
    // Assertion is immediate; local release is synchronized.

        // Common reset is driven directly by a register.
    // release_enable is asynchronously cleared through
    // startup_rst_n, including when clocks are stopped.
    // Release remains qualified by the startup counter.
    assign common_arst_n = release_enable;

    reset_synchronizer #(
        .STAGES(2)
    ) system_reset_sync (
        .clk(clk_100mhz),
        .arst_n(common_arst_n),
        .srst_n(system_rst_n)
    );

    reset_synchronizer #(
        .STAGES(2)
    ) read_reset_sync (
        .clk(clk_50mhz),
        .arst_n(common_arst_n),
        .srst_n(read_rst_n)
    );

    assign system_ready = system_rst_n;
    assign read_ready = read_rst_n;

endmodule

