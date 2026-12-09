`timescale 1ns/1ps

module async_fifo_assertions #(
    parameter int WIDTH = 8
)(
    input logic wr_clk,
    input logic wr_rst_n,
    input logic wr_en,
    input logic full,
    input logic overflow,

    input logic rd_clk,
    input logic rd_rst_n,
    input logic rd_en,
    input logic empty,
    input logic underflow,
    input logic rd_valid,

    input logic [WIDTH-1:0] rd_data
);

    int failures = 0;

    int hits [1:16];

    // ======================================
    // WRITE CLOCK DOMAIN ASSERTIONS
    // ======================================

    A01: assert property (
        @(posedge wr_clk)
        disable iff (!wr_rst_n)
        (wr_en && full) |=> overflow
    ) else begin
        failures++;
        $error("A01: Missing overflow");
    end

    A02: assert property (
        @(posedge wr_clk)
        disable iff (!wr_rst_n)
        (!wr_en || !full) |=> !overflow
    ) else begin
        failures++;
        $error("A02: Unexpected overflow");
    end

    A03: assert property (
        @(posedge wr_clk)
        disable iff (!wr_rst_n)
        (wr_en && !full) |=> !overflow
    ) else begin
        failures++;
        $error("A03: Accepted write reported overflow");
    end

    A04: assert property (
        @(posedge wr_clk)
        disable iff (!wr_rst_n)
        !wr_en |=> !overflow
    ) else begin
        failures++;
        $error("A04: Idle write overflow");
    end

    A05: assert property (
        @(posedge wr_clk)
        !wr_rst_n |=> (!full && !overflow)
    ) else begin
        failures++;
        $error("A05: Write reset state incorrect");
    end

    A06: assert property (
        @(posedge wr_clk)
        disable iff (!wr_rst_n)
        !$isunknown({full,overflow})
    ) else begin
        failures++;
        $error("A06: Unknown write-domain output");
    end

    // ======================================
    // READ CLOCK DOMAIN ASSERTIONS
    // ======================================

    A07: assert property (
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        (rd_en && empty) |=> underflow
    ) else begin
        failures++;
        $error("A07: Missing underflow");
    end

    A08: assert property (
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        (!rd_en || !empty) |=> !underflow
    ) else begin
        failures++;
        $error("A08: Unexpected underflow");
    end

    A09: assert property (
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        (rd_en && !empty) |=> rd_valid
    ) else begin
        failures++;
        $error("A09: Accepted read missing valid");
    end

    A10: assert property (
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        (!rd_en || empty) |=> !rd_valid
    ) else begin
        failures++;
        $error("A10: Unexpected read valid");
    end

    A11: assert property (
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        (!rd_en || empty) |=> $stable(rd_data)
    ) else begin
        failures++;
        $error("A11: Read data changed without accepted read");
    end

    A12: assert property (
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        !(rd_valid && underflow)
    ) else begin
        failures++;
        $error("A12: Read valid and underflow overlap");
    end

    A13: assert property (
        @(posedge rd_clk)
        !rd_rst_n |=> (
            empty &&
            !underflow &&
            !rd_valid &&
            rd_data == '0
        )
    ) else begin
        failures++;
        $error("A13: Read reset state incorrect");
    end

    A14: assert property (
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        !$isunknown({empty,underflow,rd_valid})
    ) else begin
        failures++;
        $error("A14: Unknown read-domain status");
    end

    A15: assert property (
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        rd_valid |-> !$isunknown(rd_data)
    ) else begin
        failures++;
        $error("A15: Unknown valid read data");
    end

    A16: assert property (
        @(posedge rd_clk)
        disable iff (!rd_rst_n)
        !rd_en |=> (!rd_valid && !underflow)
    ) else begin
        failures++;
        $error("A16: Idle read status incorrect");
    end

    // ======================================
    // WRITE DOMAIN FUNCTIONAL COVERAGE
    // ======================================

    covergroup write_cg;

        option.per_instance = 1;

        cp_request: coverpoint wr_en {
            bins idle = {0};
            bins active = {1};
        }

        cp_full: coverpoint full {
            bins available = {0};
            bins blocked = {1};
        }

        cp_overflow: coverpoint overflow {
            bins inactive = {0};
            bins active = {1};
        }

        write_request_cross:
            cross cp_request,cp_full;

    endgroup

    write_cg write_cov = new();

    // ======================================
    // READ DOMAIN FUNCTIONAL COVERAGE
    // ======================================

    covergroup read_cg;

        option.per_instance = 1;

        cp_request: coverpoint rd_en {
            bins idle = {0};
            bins active = {1};
        }

        cp_empty: coverpoint empty {
            bins available = {0};
            bins blocked = {1};
        }

        cp_underflow: coverpoint underflow {
            bins inactive = {0};
            bins active = {1};
        }

        cp_valid: coverpoint rd_valid {
            bins inactive = {0};
            bins active = {1};
        }

        read_request_cross:
            cross cp_request,cp_empty;

    endgroup

    read_cg read_cov = new();

    // ======================================
    // ANTECEDENT ACTIVATION TRACKING
    // ======================================

    initial begin

        for (int i=1; i<=16; i++)
            hits[i] = 0;

    end

    always @(posedge wr_clk) begin

        if (!wr_rst_n) begin

            hits[5]++;

        end else begin

            if (wr_en && full)
                hits[1]++;

            if (!wr_en || !full)
                hits[2]++;

            if (wr_en && !full)
                hits[3]++;

            if (!wr_en)
                hits[4]++;

            hits[6]++;

            write_cov.sample();

        end

    end

    always @(posedge rd_clk) begin

        if (!rd_rst_n) begin

            hits[13]++;

        end else begin

            if (rd_en && empty)
                hits[7]++;

            if (!rd_en || !empty)
                hits[8]++;

            if (rd_en && !empty)
                hits[9]++;

            if (!rd_en || empty) begin

                hits[10]++;
                hits[11]++;

            end

            hits[12]++;
            hits[14]++;

            if (rd_valid)
                hits[15]++;

            if (!rd_en)
                hits[16]++;

            read_cov.sample();

        end

    end

    // ======================================
    // FINAL ASSERTION REPORT
    // ======================================

    task report_results;

        int activated;

        real write_coverage;
        real read_coverage;

        activated = 0;

        for (int i=1; i<=16; i++) begin

            $display(
                "ASYNC_ASSERTION_ID=%0d ACTIVATIONS=%0d",
                i,hits[i]
            );

            if (hits[i] > 0)
                activated++;

        end

        write_coverage =
            write_cov.get_inst_coverage();

        read_coverage =
            read_cov.get_inst_coverage();

        $display("ASYNC_ASSERTIONS_TOTAL=16");

        $display(
            "ASYNC_ASSERTIONS_ACTIVATED=%0d",
            activated
        );

        $display(
            "ASYNC_ASSERTION_FAILURES=%0d",
            failures
        );

        $display(
            "WRITE_FUNCTIONAL_COVERAGE=%0.2f",
            write_coverage
        );

        $display(
            "READ_FUNCTIONAL_COVERAGE=%0.2f",
            read_coverage
        );

        if (
            activated != 16 ||
            failures != 0 ||
            write_coverage < 99.999 ||
            read_coverage < 99.999
        ) begin

            $display("ASYNC_SVA_RESULT=FAIL");

            $fatal(1,"Async FIFO assertion or coverage failure");

        end

        $display("ASYNC_SVA_RESULT=PASS");

    endtask

endmodule
