`timescale 1ns/1ps

module fifo_u08_sync_coverage #(
    parameter int DEPTH = 16,
    parameter int CW = $clog2(DEPTH+1)
)(
    input logic clk,
    input logic rst_n,
    input logic wr_en,
    input logic rd_en,
    input logic [CW-1:0] occupancy,
    input logic overflow,
    input logic underflow,
    input logic rd_valid
);

    int state_class;

    logic [CW-1:0] sampled_occupancy;

    logic [1:0] sampled_request;

    bit [DEPTH:0] occupancy_seen = '0;
    bit [11:0] request_state_seen = '0;

    longint unsigned samples = 0;

    covergroup fifo_cg;

        option.per_instance = 1;

        cp_occupancy: coverpoint sampled_occupancy {
            bins levels[] = {[0:DEPTH]};
        }

        cp_request: coverpoint sampled_request {
            bins idle       = {2'b00};
            bins read_only  = {2'b01};
            bins write_only = {2'b10};
            bins concurrent = {2'b11};
        }

        cp_state: coverpoint state_class {
            bins empty_state   = {0};
            bins partial_state = {1};
            bins full_state    = {2};
        }

        request_state_cross:
            cross cp_request, cp_state;

        cp_overflow: coverpoint overflow {
            bins inactive = {0};
            bins active = {1};
        }

        cp_underflow: coverpoint underflow {
            bins inactive = {0};
            bins active = {1};
        }

        cp_valid: coverpoint rd_valid {
            bins inactive = {0};
            bins active = {1};
        }

    endgroup

    fifo_cg coverage_model = new();

    always @(posedge clk) begin

        if (rst_n === 1'b1) begin

            if ($isunknown({
                occupancy, wr_en, rd_en
            }))
                $fatal(1,"Unknown coverage input");

            if (occupancy > DEPTH)
                $fatal(1,"Illegal occupancy");

            sampled_occupancy = occupancy;
            sampled_request = {wr_en,rd_en};

            if (occupancy == 0)
                state_class = 0;
            else if (occupancy == DEPTH)
                state_class = 2;
            else
                state_class = 1;

            occupancy_seen[occupancy] = 1'b1;

            request_state_seen[
                state_class*4 + int'(sampled_request)
            ] = 1'b1;

            // Sample registered response after NBA.
            #1ps;

            coverage_model.sample();
            samples++;

        end

    end

    task report_results;

        real coverage_value;

        coverage_value =
            coverage_model.get_inst_coverage();

        $display(
            "U08_SYNC_COVERAGE_SAMPLES=%0d",samples
        );

        $display(
            "U08_SYNC_OCCUPANCY_BINS=%0d",
            $countones(occupancy_seen)
        );

        $display(
            "U08_SYNC_REQUEST_STATE_BINS=%0d",
            $countones(request_state_seen)
        );

        $display(
            "U08_SYNC_NATIVE_COVERAGE=%0.4f",
            coverage_value
        );

        for (int s=0; s<3; s++) begin

            for (int op=0; op<4; op++) begin

                $display(
                    "U08_SYNC_CROSS_STATE=%0d REQUEST=%02b HIT=%0d",
                    s,op[1:0],
                    request_state_seen[s*4+op]
                );

            end

        end

        if (
            (&occupancy_seen) &&
            (&request_state_seen) &&
            coverage_value >= 99.999
        )
            $display("U08_SYNC_COVERAGE_RESULT=PASS");
        else
            $display("U08_SYNC_COVERAGE_RESULT=OPEN");

    endtask

endmodule
