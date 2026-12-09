`timescale 1ns/1ps

module fifo_binary_to_bcd (
    input  logic clk,
    input  logic rst_n,

    input  logic start,
    input  logic [31:0] binary_data,

    output logic busy,
    output logic done,

    output logic [39:0] bcd_data
);

    logic [31:0] binary_shift;

    logic [39:0] bcd_work;
    logic [39:0] bcd_adjusted;
    logic [39:0] bcd_next;

    logic [5:0] iteration;

    // Double-dabble conversion:
    // add three to decimal digits >= 5,
    // then shift the next binary bit.

    always_comb begin

        bcd_adjusted = bcd_work;

        for (integer i = 0; i < 10; i = i + 1) begin

            if (bcd_work[i*4 +: 4] >= 4'd5)
                bcd_adjusted[i*4 +: 4] =
                    bcd_work[i*4 +: 4] + 4'd3;

        end

        bcd_next = {
            bcd_adjusted[38:0],
            binary_shift[31]
        };

    end

    always_ff @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            binary_shift <= '0;
            bcd_work <= '0;
            bcd_data <= '0;

            iteration <= '0;

            busy <= 1'b0;
            done <= 1'b0;

        end else begin

            done <= 1'b0;

            if (!busy) begin

                if (start) begin

                    binary_shift <= binary_data;
                    bcd_work <= '0;

                    iteration <= '0;

                    busy <= 1'b1;

                end

            end else begin

                bcd_work <= bcd_next;

                binary_shift <= {
                    binary_shift[30:0],
                    1'b0
                };

                if (iteration == 6'd31) begin

                    bcd_data <= bcd_next;

                    busy <= 1'b0;
                    done <= 1'b1;

                end else begin

                    iteration <= iteration + 1'b1;

                end

            end

        end

    end

endmodule
