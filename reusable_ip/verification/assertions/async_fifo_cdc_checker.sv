`timescale 1ns/1ps

module async_fifo_cdc_checker #(
    parameter int DEPTH = 16,
    parameter int PW = $clog2(DEPTH)+1
)(
    input logic wr_clk,
    input logic wr_rst_n,
    input logic wr_en,
    input logic full,

    input logic rd_clk,
    input logic rd_rst_n,
    input logic rd_en,
    input logic empty,

    input logic [PW-1:0] wr_bin,
    input logic [PW-1:0] wr_gray,

    input logic [PW-1:0] rd_bin,
    input logic [PW-1:0] rd_gray,

    input logic [PW-1:0] rd_gray_sync1,
    input logic [PW-1:0] rd_gray_sync2,

    input logic [PW-1:0] wr_gray_sync1,
    input logic [PW-1:0] wr_gray_sync2
);

    int write_checks = 0;
    int read_checks = 0;

    int write_errors = 0;
    int read_errors = 0;

    int write_advances = 0;
    int read_advances = 0;

    int write_holds = 0;
    int read_holds = 0;

    int write_rejections = 0;
    int read_rejections = 0;

    int write_wraps = 0;
    int read_wraps = 0;

    int write_gray_transitions = 0;
    int read_gray_transitions = 0;

    int write_sync_updates = 0;
    int read_sync_updates = 0;

    int write_reset_checks = 0;
    int read_reset_checks = 0;

    int hits [1:16];

    // Independent reference Gray encoder

    function automatic logic [PW-1:0]
        encode_gray(input logic [PW-1:0] b);

        logic [PW-1:0] g;

        g[PW-1] = b[PW-1];

        for (int i=PW-2; i>=0; i--)
            g[i] = b[i+1] ^ b[i];

        return g;

    endfunction

    // Independent Gray-to-binary decoder

    function automatic logic [PW-1:0]
        decode_gray(input logic [PW-1:0] g);

        logic [PW-1:0] b;

        b[PW-1] = g[PW-1];

        for (int i=PW-2; i>=0; i--)
            b[i] = b[i+1] ^ g[i];

        return b;

    endfunction

    task automatic check_write(
        input int id,
        input logic condition
    );

        write_checks++;
        hits[id]++;

        if (condition !== 1'b1) begin

            write_errors++;

            $error(
                "CDC WRITE CHECK C%0d FAILED time=%0t",
                id,$time
            );

        end

    endtask

    task automatic check_read(
        input int id,
        input logic condition
    );

        read_checks++;
        hits[id]++;

        if (condition !== 1'b1) begin

            read_errors++;

            $error(
                "CDC READ CHECK C%0d FAILED time=%0t",
                id,$time
            );

        end

    endtask

    initial begin

        for (int i=1; i<=16; i++)
            hits[i] = 0;

    end

    // ======================================
    // WRITE DOMAIN INTERNAL CHECKS
    // ======================================

    always @(posedge wr_clk) begin : wr_monitor

        logic [PW-1:0] old_bin;
        logic [PW-1:0] old_gray;

        logic [PW-1:0] source_gray;
        logic [PW-1:0] old_sync1;
        logic [PW-1:0] old_sync2;

        logic [PW-1:0] expected_bin;
        logic [PW-1:0] distance;

        logic accepted;
        logic expected_full;

        if (!wr_rst_n) begin

            #0.1;

            check_write(8,
                wr_bin == '0 &&
                wr_gray == '0 &&
                rd_gray_sync1 == '0 &&
                rd_gray_sync2 == '0 &&
                full == 0
            );

            write_reset_checks++;

        end else begin

            old_bin = wr_bin;
            old_gray = wr_gray;

            source_gray = rd_gray;
            old_sync1 = rd_gray_sync1;
            old_sync2 = rd_gray_sync2;

            accepted = wr_en && !full;

            expected_bin =
                old_bin + PW'(accepted);

            distance =
                expected_bin - decode_gray(old_sync2);

            expected_full =
                (distance == PW'(DEPTH));

            if (accepted)
                write_advances++;
            else
                write_holds++;

            if (wr_en && full)
                write_rejections++;

            if (accepted && (&old_bin))
                write_wraps++;

            #0.1;

            if (wr_rst_n) begin

                // C01: Binary pointer progression

                check_write(1,
                    wr_bin == expected_bin
                );

                // C02: Gray encoding

                check_write(2,
                    wr_gray == encode_gray(expected_bin)
                );

                // C03: Source Gray transitions

                if (accepted) begin

                    check_write(3,
                        $countones(wr_gray ^ old_gray) == 1
                    );

                    write_gray_transitions++;

                end

                // C04: Pointer stability

                if (!accepted)

                    check_write(4,
                        wr_bin == old_bin &&
                        wr_gray == old_gray
                    );

                // C05: First synchronizer stage

                check_write(5,
                    rd_gray_sync1 == source_gray
                );

                // C06: Second synchronizer stage

                check_write(6,
                    rd_gray_sync2 == old_sync1
                );

                if (rd_gray_sync2 != old_sync2)
                    write_sync_updates++;

                // C07: Independent full reference

                check_write(7,
                    full == expected_full
                );

            end

        end

    end

    // ======================================
    // READ DOMAIN INTERNAL CHECKS
    // ======================================

    always @(posedge rd_clk) begin : rd_monitor

        logic [PW-1:0] old_bin;
        logic [PW-1:0] old_gray;

        logic [PW-1:0] source_gray;
        logic [PW-1:0] old_sync1;
        logic [PW-1:0] old_sync2;

        logic [PW-1:0] expected_bin;

        logic accepted;
        logic expected_empty;

        if (!rd_rst_n) begin

            #0.1;

            check_read(16,
                rd_bin == '0 &&
                rd_gray == '0 &&
                wr_gray_sync1 == '0 &&
                wr_gray_sync2 == '0 &&
                empty == 1
            );

            read_reset_checks++;

        end else begin

            old_bin = rd_bin;
            old_gray = rd_gray;

            source_gray = wr_gray;
            old_sync1 = wr_gray_sync1;
            old_sync2 = wr_gray_sync2;

            accepted = rd_en && !empty;

            expected_bin =
                old_bin + PW'(accepted);

            expected_empty =
                (expected_bin == decode_gray(old_sync2));

            if (accepted)
                read_advances++;
            else
                read_holds++;

            if (rd_en && empty)
                read_rejections++;

            if (accepted && (&old_bin))
                read_wraps++;

            #0.1;

            if (rd_rst_n) begin

                // C09: Binary pointer progression

                check_read(9,
                    rd_bin == expected_bin
                );

                // C10: Gray encoding

                check_read(10,
                    rd_gray == encode_gray(expected_bin)
                );

                // C11: Source Gray transitions

                if (accepted) begin

                    check_read(11,
                        $countones(rd_gray ^ old_gray) == 1
                    );

                    read_gray_transitions++;

                end

                // C12: Pointer stability

                if (!accepted)

                    check_read(12,
                        rd_bin == old_bin &&
                        rd_gray == old_gray
                    );

                // C13: First synchronizer stage

                check_read(13,
                    wr_gray_sync1 == source_gray
                );

                // C14: Second synchronizer stage

                check_read(14,
                    wr_gray_sync2 == old_sync1
                );

                if (wr_gray_sync2 != old_sync2)
                    read_sync_updates++;

                // C15: Independent empty reference

                check_read(15,
                    empty == expected_empty
                );

            end

        end

    end

    // ======================================
    // FINAL REPORT
    // ======================================

    task report_results;

        int activated;

        activated = 0;

        for (int i=1; i<=16; i++) begin

            $display(
                "CDC_CHECK_ID=%0d ACTIVATIONS=%0d",
                i,hits[i]
            );

            if (hits[i] > 0)
                activated++;

        end

        $display("CDC_CHECK_TYPES=16");

        $display(
            "CDC_CHECK_TYPES_ACTIVATED=%0d",
            activated
        );

        $display("CDC_WRITE_CHECKS=%0d",write_checks);
        $display("CDC_READ_CHECKS=%0d",read_checks);

        $display(
            "CDC_TOTAL_CHECKS=%0d",
            write_checks+read_checks
        );

        $display(
            "CDC_TOTAL_ERRORS=%0d",
            write_errors+read_errors
        );

        $display("WRITE_POINTER_ADVANCES=%0d",write_advances);
        $display("READ_POINTER_ADVANCES=%0d",read_advances);

        $display("WRITE_POINTER_HOLDS=%0d",write_holds);
        $display("READ_POINTER_HOLDS=%0d",read_holds);

        $display("WRITE_REJECTIONS=%0d",write_rejections);
        $display("READ_REJECTIONS=%0d",read_rejections);

        $display("WRITE_POINTER_WRAPS=%0d",write_wraps);
        $display("READ_POINTER_WRAPS=%0d",read_wraps);

        $display("WRITE_GRAY_TRANSITIONS=%0d",write_gray_transitions);
        $display("READ_GRAY_TRANSITIONS=%0d",read_gray_transitions);

        $display("WRITE_SYNC_UPDATES=%0d",write_sync_updates);
        $display("READ_SYNC_UPDATES=%0d",read_sync_updates);

        $display("WRITE_RESET_CHECKS=%0d",write_reset_checks);
        $display("READ_RESET_CHECKS=%0d",read_reset_checks);

        if (
            activated != 16 ||
            write_errors != 0 ||
            read_errors != 0 ||
            write_advances == 0 ||
            read_advances == 0 ||
            write_holds == 0 ||
            read_holds == 0 ||
            write_rejections == 0 ||
            read_rejections == 0 ||
            write_wraps == 0 ||
            read_wraps == 0 ||
            write_sync_updates == 0 ||
            read_sync_updates == 0 ||
            write_reset_checks == 0 ||
            read_reset_checks == 0 ||
            write_gray_transitions != write_advances ||
            read_gray_transitions != read_advances
        ) begin

            $display("CDC_INTERNAL_RESULT=FAIL");

            $fatal(1,"Internal CDC verification failed");

        end

        $display("GRAY_ENCODING=PASS");
        $display("SOURCE_GRAY_TRANSITIONS=PASS");
        $display("POINTER_PROGRESSION=PASS");
        $display("POINTER_STABILITY=PASS");
        $display("POINTER_WRAPAROUND=PASS");
        $display("SYNCHRONIZER_FUNCTIONAL_CHECKS=PASS");
        $display("FULL_EMPTY_REFERENCE=PASS");
        $display("CDC_RESET_CHECKS=PASS");
        $display("CDC_INTERNAL_RESULT=PASS");

    endtask

endmodule
