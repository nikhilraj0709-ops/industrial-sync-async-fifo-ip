`timescale 1ns/1ps

module sync_fifo_assertions #(
    parameter int WIDTH = 8,
    parameter int DEPTH = 16,
    parameter int AF_LEVEL = DEPTH-1,
    parameter int AE_LEVEL = 1,
    localparam int CW = $clog2(DEPTH+1)
)(
    input logic clk,
    input logic rst_n,

    input logic wr_en,
    input logic rd_en,

    input logic [WIDTH-1:0] rd_data,
    input logic rd_valid,

    input logic full,
    input logic empty,
    input logic almost_full,
    input logic almost_empty,

    input logic overflow,
    input logic underflow,

    input logic [CW-1:0] occupancy
);

    wire accept_read =
        rd_en && !empty;

    wire accept_write =
        wr_en && (!full || accept_read);

    int failures = 0;
    int hits [1:18];

    logic past_valid = 0;

    initial begin
        for (int i=1; i<=18; i++)
            hits[i] = 0;
    end

    always @(posedge clk)
        past_valid <= 1'b1;

    // A01: Occupancy bounds

    A01: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        occupancy <= DEPTH
    ) else begin
        failures++;
        $error("A01: Occupancy bounds");
    end

    // A02: Full flag

    A02: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        full == (occupancy == DEPTH)
    ) else begin
        failures++;
        $error("A02: Full flag");
    end

    // A03: Empty flag

    A03: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        empty == (occupancy == 0)
    ) else begin
        failures++;
        $error("A03: Empty flag");
    end

    // A04: Full and empty cannot coexist

    A04: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        !(full && empty)
    ) else begin
        failures++;
        $error("A04: Full and empty coexist");
    end

    // A05: Almost-full threshold

    A05: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        almost_full == (occupancy >= AF_LEVEL)
    ) else begin
        failures++;
        $error("A05: Almost full");
    end

    // A06: Almost-empty threshold

    A06: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        almost_empty == (occupancy <= AE_LEVEL)
    ) else begin
        failures++;
        $error("A06: Almost empty");
    end

    // A07: Accepted write only

    A07: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        (accept_write && !accept_read)
        |=> occupancy == ($past(occupancy) + 1)
    ) else begin
        failures++;
        $error("A07: Write increment");
    end

    // A08: Accepted read only

    A08: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        (!accept_write && accept_read)
        |=> occupancy == ($past(occupancy) - 1)
    ) else begin
        failures++;
        $error("A08: Read decrement");
    end

    // A09: Simultaneous accepted operations

    A09: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        (accept_write && accept_read)
        |=> $stable(occupancy)
    ) else begin
        failures++;
        $error("A09: Concurrent occupancy");
    end

    // A10: No accepted operation

    A10: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        (!accept_write && !accept_read)
        |=> $stable(occupancy)
    ) else begin
        failures++;
        $error("A10: Idle occupancy");
    end

    // A11: Overflow correctness

    A11: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        1'b1 |=> overflow ==
            $past(wr_en && !accept_write)
    ) else begin
        failures++;
        $error("A11: Overflow");
    end

    // A12: Underflow correctness

    A12: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        1'b1 |=> underflow ==
            $past(rd_en && !accept_read)
    ) else begin
        failures++;
        $error("A12: Underflow");
    end

    // A13: Registered read-valid correctness

    A13: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        1'b1 |=> rd_valid == $past(accept_read)
    ) else begin
        failures++;
        $error("A13: Read valid");
    end

    // A14: Read output holds without a read

    A14: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        !accept_read |=> $stable(rd_data)
    ) else begin
        failures++;
        $error("A14: Read data hold");
    end

    // A15: Synchronous reset

    A15: assert property (
        @(posedge clk)
        !rst_n |=> (
            empty && !full &&
            occupancy == 0 &&
            rd_data == 0 &&
            !rd_valid &&
            !overflow && !underflow
        )
    ) else begin
        failures++;
        $error("A15: Reset state");
    end

    // A16: Full replacement

    A16: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        (full && wr_en && rd_en)
        |=> (
            full && rd_valid &&
            !overflow && !underflow
        )
    ) else begin
        failures++;
        $error("A16: Full replacement");
    end

    // A17: No bypass when empty

    A17: assert property (
        @(posedge clk)
        disable iff (!rst_n)
        (empty && wr_en && rd_en)
        |=> (
            occupancy == 1 &&
            !rd_valid &&
            underflow && !overflow
        )
    ) else begin
        failures++;
        $error("A17: Empty concurrent requests");
    end

    // A18: Reset overrides active requests

    A18: assert property (
        @(posedge clk)
        (!rst_n && wr_en && rd_en)
        |=> (
            occupancy == 0 &&
            empty &&
            !rd_valid &&
            !overflow &&
            !underflow
        )
    ) else begin
        failures++;
        $error("A18: Reset priority");
    end

    // Antecedent activation tracking.
    // These are activation counters, not formal proofs.

    always @(posedge clk) begin

        if (!rst_n) begin

            hits[15]++;

            if (wr_en && rd_en)
                hits[18]++;

        end else begin

            for (int i=1; i<=6; i++)
                hits[i]++;

            if (accept_write && !accept_read)
                hits[7]++;

            if (!accept_write && accept_read)
                hits[8]++;

            if (accept_write && accept_read)
                hits[9]++;

            if (!accept_write && !accept_read)
                hits[10]++;

            hits[11]++;
            hits[12]++;
            hits[13]++;

            if (!accept_read)
                hits[14]++;

            if (full && wr_en && rd_en)
                hits[16]++;

            if (empty && wr_en && rd_en)
                hits[17]++;

        end

    end

    task report_results;

        int activated;

        activated = 0;

        for (int i=1; i<=18; i++) begin

            $display(
                "ASSERTION_ID=%0d ACTIVATIONS=%0d",
                i, hits[i]
            );

            if (hits[i] > 0)
                activated++;

        end

        $display("ASSERTIONS_TOTAL=18");
        $display("ASSERTIONS_ACTIVATED=%0d",activated);
        $display("ASSERTION_FAILURES=%0d",failures);

        if (failures != 0 || activated != 18)
            $fatal(1,"Assertion verification failed");

    endtask

endmodule
