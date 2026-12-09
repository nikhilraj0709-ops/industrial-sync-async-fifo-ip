`timescale 1ns/1ps

module reset_synchronizer #(
    parameter int STAGES = 2
)(
    input  logic clk,
    input  logic arst_n,
    output logic srst_n
);

    initial begin

        if (STAGES < 2)
            $fatal(1,"STAGES must be >= 2");

    end

    (* ASYNC_REG = "TRUE", SHREG_EXTRACT = "NO" *)
    logic [STAGES-1:0] sync_ff;

    always_ff @(posedge clk or negedge arst_n) begin

        if (!arst_n)
            sync_ff <= '0;
        else
            sync_ff <= (sync_ff << 1) | 1'b1;

    end

    assign srst_n = sync_ff[STAGES-1];

endmodule
