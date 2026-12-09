`timescale 1ns/1ps

module fifo_board_display #(

    parameter integer CLK_FREQ_HZ = 100000000,
    parameter integer DIGIT_REFRESH_HZ = 1000,

    parameter bit LED_ACTIVE_LOW = 0,
    parameter bit SEG_ACTIVE_LOW = 1,
    parameter bit AN_ACTIVE_LOW = 1,

    parameter bit REVERSE_DIGITS = 0

)(
    input logic clk,
    input logic rst_n,

    // All status inputs must already be
    // synchronized into the system clock domain.

    input logic system_ready,
    input logic read_ready,
    input logic mmcm_locked,

    input logic running,
    input logic sync_pass,
    input logic async_pass,

    input logic final_pass,
    input logic final_fail,
    input logic timeout,

    input logic snapshot_valid,

    input logic report_busy,
    input logic report_done,

    input logic [7:0] error_code,

    output logic [15:0] led,

    output logic [3:0] D0_AN,
    output logic [7:0] D0_SEG,

    output logic [3:0] D1_AN,
    output logic [7:0] D1_SEG
);

    localparam integer RAW_DIVIDER =
        CLK_FREQ_HZ / (4 * DIGIT_REFRESH_HZ);

    localparam integer SCAN_DIVIDER =
        (RAW_DIVIDER >= 4) ? RAW_DIVIDER : 4;

    localparam integer COUNT_WIDTH =
        $clog2(SCAN_DIVIDER);

    localparam logic [4:0] BLANK = 5'd16;
    localparam logic [4:0] P = 5'd17;
    localparam logic [4:0] S = 5'd18;
    localparam logic [4:0] L = 5'd19;
    localparam logic [4:0] I = 5'd20;
    localparam logic [4:0] N = 5'd21;
    localparam logic [4:0] R = 5'd22;
    localparam logic [4:0] U = 5'd23;
    localparam logic [4:0] T = 5'd24;
    localparam logic [4:0] O = 5'd25;

    logic [COUNT_WIDTH-1:0] scan_count;
    logic [1:0] digit_index;

    logic [19:0] message0;
    logic [19:0] message1;

    logic [19:0] latched_message0;
    logic [19:0] latched_message1;

    logic [4:0] symbol0;
    logic [4:0] symbol1;

    logic [6:0] decoded0;
    logic [6:0] decoded1;

    logic [7:0] segment0_reg;
    logic [7:0] segment1_reg;

    logic [3:0] active_anodes;
    logic [3:0] physical_anodes;

    logic [15:0] led_internal;

    logic report_done_sticky;

    initial begin

        if (CLK_FREQ_HZ < 1)
            $fatal(1, "Invalid clock frequency");

        if (DIGIT_REFRESH_HZ < 1)
            $fatal(1, "Invalid refresh frequency");

        if (RAW_DIVIDER < 4)
            $fatal(1, "Insufficient scan divider");

    end

    // LED status mapping.

    always_comb begin

        led_internal = 16'b0;

        if (rst_n) begin

            led_internal[0] = system_ready;
            led_internal[1] = read_ready;
            led_internal[2] = mmcm_locked;

            led_internal[3] = running;
            led_internal[4] = sync_pass;
            led_internal[5] = async_pass;

            led_internal[6] =
                final_pass &&
                !final_fail &&
                !timeout;

            led_internal[7] =
                final_fail || timeout;

            led_internal[8] = timeout;
            led_internal[9] = snapshot_valid;

            led_internal[10] = report_busy;
            led_internal[11] = report_done_sticky;

            led_internal[15:12] =
                error_code[3:0];

        end

    end

    assign led =
        LED_ACTIVE_LOW ?
        ~led_internal :
        led_internal;

    // Preserve the one-cycle report_done event.

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n)
            report_done_sticky <= 1'b0;

        else if (report_done)
            report_done_sticky <= 1'b1;

    end

    // Display priority:
    // timeout > failure > pass > running > initialization.
    //
    // Packed messages are left-to-right.

    always_comb begin

        if (timeout)

            message0 = {T,O,U,T};

        else if (final_fail)

            message0 = {5'd15,5'd10,I,L};

        else if (final_pass)

            message0 = {P,5'd10,S,S};

        else if (running)

            message0 = {R,U,N,BLANK};

        else

            message0 = {I,N,I,T};

        // Second display: E-XX.
        // XX is the complete 8-bit hexadecimal error code.

        message1 = {
            5'd14,
            5'd26,
            1'b0,error_code[7:4],
            1'b0,error_code[3:0]
        };

    end

    // Each display uses its own segment bus.
    // Both share the same scan position.

    always_comb begin

        case (digit_index)

            2'd0: begin

                symbol0 = latched_message0[19:15];
                symbol1 = latched_message1[19:15];

            end

            2'd1: begin

                symbol0 = latched_message0[14:10];
                symbol1 = latched_message1[14:10];

            end

            2'd2: begin

                symbol0 = latched_message0[9:5];
                symbol1 = latched_message1[9:5];

            end

            default: begin

                symbol0 = latched_message0[4:0];
                symbol1 = latched_message1[4:0];

            end

        endcase

    end

    fifo_sevenseg_decoder decoder0 (
        .symbol(symbol0),
        .segments(decoded0)
    );

    fifo_sevenseg_decoder decoder1 (
        .symbol(symbol1),
        .segments(decoded1)
    );

    // Break-before-make scan sequence:
    //
    // count 0: all digits disabled.
    // count 1: register new segment patterns.
    // count 2: enable selected digit.
    //
    // This prevents segment changes while
    // the previous digit remains enabled.

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            scan_count <= '0;
            digit_index <= 2'd0;

            latched_message0 <= {
                BLANK,BLANK,BLANK,BLANK
            };

            latched_message1 <= {
                BLANK,BLANK,BLANK,BLANK
            };

            segment0_reg <= 8'b0;
            segment1_reg <= 8'b0;

            active_anodes <= 4'b0;

        end else begin

            if (scan_count == 0) begin

                active_anodes <= 4'b0;

                // Update both messages only
                // at a complete display frame boundary.

                if (digit_index == 0) begin

                    latched_message0 <= message0;
                    latched_message1 <= message1;

                end

            end

            if (scan_count == 1) begin

                // Decimal point always disabled.

                segment0_reg <= {1'b0,decoded0};
                segment1_reg <= {1'b0,decoded1};

            end

            if (scan_count == 2) begin

                active_anodes <=
                    4'b0001 << digit_index;

            end

            if (scan_count ==
                COUNT_WIDTH'(SCAN_DIVIDER-1)) begin

                scan_count <= '0;

                digit_index <=
                    digit_index + 2'd1;

                active_anodes <= 4'b0;

            end else begin

                scan_count <=
                    scan_count + 1'b1;

            end

        end

    end

    assign physical_anodes =
        REVERSE_DIGITS ?
        {
            active_anodes[0],
            active_anodes[1],
            active_anodes[2],
            active_anodes[3]
        } :
        active_anodes;

    assign D0_AN =
        AN_ACTIVE_LOW ?
        ~physical_anodes :
        physical_anodes;

    assign D1_AN = D0_AN;

    assign D0_SEG =
        SEG_ACTIVE_LOW ?
        ~segment0_reg :
        segment0_reg;

    assign D1_SEG =
        SEG_ACTIVE_LOW ?
        ~segment1_reg :
        segment1_reg;

endmodule
