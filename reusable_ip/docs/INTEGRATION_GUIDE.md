# FIFO Integration Guide

## Synchronous FIFO

Source: rtl/fifo/sync_fifo.sv

Parameters:

- DATA_WIDTH: default 8
- DEPTH: default 16, minimum 2
- ALMOST_FULL_LEVEL: default DEPTH-1
- ALMOST_EMPTY_LEVEL: default 1

Interface:

- clk: FIFO clock
- rst_n: active-low synchronous reset
- wr_en: write request
- wr_data: write payload
- rd_en: read request
- rd_data: registered read payload
- rd_valid: read-data validity
- full: full status
- empty: empty status
- almost_full: programmable threshold
- almost_empty: programmable threshold
- overflow: rejected write indication
- underflow: rejected read indication
- occupancy: stored word count

Instantiation example:

    sync_fifo #(
        .DATA_WIDTH(8),
        .DEPTH(16),
        .ALMOST_FULL_LEVEL(15),
        .ALMOST_EMPTY_LEVEL(1)
    ) u_sync_fifo (
        .clk(clk),
        .rst_n(rst_n),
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

## Reset-Safe Asynchronous FIFO

Required sources:

- rtl/fifo/async_fifo.sv
- rtl/common/reset_synchronizer.sv
- rtl/fifo/async_fifo_reset_safe.sv

Parameters:

- DATA_WIDTH: default 8
- DEPTH: default 16
- RESET_STAGES: default 2

Depth must be a power of two and at least 4.

Instantiation example:

    async_fifo_reset_safe #(
        .DATA_WIDTH(8),
        .DEPTH(16),
        .RESET_STAGES(2)
    ) u_async_fifo (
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

Wait for readiness before starting traffic.
Respect full and empty status.
Consume read data only when rd_valid is asserted.

## Vivado IP Catalog

Add reusable_ip/ip to the IP repository paths.

Available packages:

- user.org:fifo:industrial_sync_fifo:1.0
- user.org:fifo:industrial_async_fifo:1.0

Refresh the IP Catalog, customize parameters and
generate output products.

For the synchronous packaged wrapper, explicitly set
COUNT_WIDTH to ceil(log2(DEPTH+1)).

Adjust almost-full and almost-empty thresholds
when changing depth.

## CDC Integration

After synthesis, define or identify the actual clocks.

From the repository root, source the constraint script:

    source reusable_ip/constraints/apply_fifo_cdc.tcl

Reference invocation:

    fifo_cdc::apply u_async_fifo wr_clk_ref rd_clk_ref

Replace hierarchy and clock names with actual design names.

Use an empty hierarchy scope for a direct top-level
reset-safe wrapper.

Review timing, CDC, exception coverage and bus skew.

Do not apply blanket asynchronous clock groups that
override the targeted datapath constraints.

The script is reference-qualified for the reset-safe
wrapper and its distributed-memory mapping.

## Other FPGA Boards

Select the correct target device and package pins.
Define board-specific clocks and reset polarity.
Apply and review CDC constraints.
Run synthesis, implementation and timing analysis.
Generate a new bitstream and validate the hardware.

The supplied Boolean board bitstream must not be
programmed onto incompatible hardware.

## Reset Contract

Coordinated reset discards queued FIFO data.
Independent reset of an active clock domain is not
guaranteed to preserve FIFO contents.
