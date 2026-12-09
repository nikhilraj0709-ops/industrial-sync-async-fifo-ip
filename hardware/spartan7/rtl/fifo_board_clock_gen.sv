`timescale 1ns/1ps

module fifo_board_clock_gen (
    input  wire clk,
    input  wire mmcm_reset,

    output wire clk_100mhz,
    output wire clk_50mhz,
    output wire locked
);

    wire clk_input;
    wire feedback_raw;
    wire feedback_buffered;

    wire clk100_raw;
    wire clk50_raw;

    IBUF input_clock_buffer (
        .I(clk),
        .O(clk_input)
    );

    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"),

        .CLKIN1_PERIOD(10.000),

        .DIVCLK_DIVIDE(1),
        .CLKFBOUT_MULT_F(10.000),

        .CLKFBOUT_PHASE(0.000),

        .CLKOUT0_DIVIDE_F(10.000),
        .CLKOUT0_PHASE(0.000),
        .CLKOUT0_DUTY_CYCLE(0.500),

        .CLKOUT1_DIVIDE(20),
        .CLKOUT1_PHASE(0.000),
        .CLKOUT1_DUTY_CYCLE(0.500),

        .REF_JITTER1(0.010),
        .STARTUP_WAIT("FALSE")

    ) clock_mmcm (

        .CLKIN1(clk_input),

        .CLKFBIN(feedback_buffered),
        .CLKFBOUT(feedback_raw),

        .CLKOUT0(clk100_raw),
        .CLKOUT1(clk50_raw),

        .CLKFBOUTB(),
        .CLKOUT0B(),
        .CLKOUT1B(),
        .CLKOUT2(),
        .CLKOUT2B(),
        .CLKOUT3(),
        .CLKOUT3B(),
        .CLKOUT4(),
        .CLKOUT5(),
        .CLKOUT6(),

        .LOCKED(locked),

        .PWRDWN(1'b0),
        .RST(mmcm_reset)
    );

    BUFG feedback_buffer (
        .I(feedback_raw),
        .O(feedback_buffered)
    );

    BUFG system_clock_buffer (
        .I(clk100_raw),
        .O(clk_100mhz)
    );

    BUFG read_clock_buffer (
        .I(clk50_raw),
        .O(clk_50mhz)
    );

endmodule
