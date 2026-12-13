package fifo_u04_test_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_monitor_pkg::*;
    import fifo_uvm_scoreboard_pkg::*;

    `include "uvm_macros.svh"

    class fifo_u04_test extends uvm_test;

        `uvm_component_utils(fifo_u04_test)

        fifo_write_monitor wmon;
        fifo_read_monitor rmon;

        fifo_sync_scoreboard sb;
        fifo_sync_scoreboard negative_sb;

        virtual fifo_write_if #(DATA_WIDTH) wif;
        virtual fifo_read_if #(DATA_WIDTH) rif;

        virtual fifo_reset_if reset_vif;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            wmon = fifo_write_monitor::type_id::create(
                "wmon", this
            );

            rmon = fifo_read_monitor::type_id::create(
                "rmon", this
            );

            sb = fifo_sync_scoreboard::type_id::create(
                "sb", this
            );

            negative_sb =
                fifo_sync_scoreboard::type_id::create(
                    "negative_sb", this
                );

            negative_sb.negative_control = 1;

            if (!uvm_config_db#(
                virtual fifo_write_if #(DATA_WIDTH)
            )::get(this, "", "wif", wif))
                `uvm_fatal("U04", "Missing write interface")

            if (!uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::get(this, "", "rif", rif))
                `uvm_fatal("U04", "Missing read interface")

            if (!uvm_config_db#(
                virtual fifo_reset_if
            )::get(this, "", "reset_vif", reset_vif))
                `uvm_fatal("U04", "Missing reset interface")

        endfunction

        function void connect_phase(uvm_phase phase);

            super.connect_phase(phase);

            wmon.ap.connect(sb.write_imp);
            rmon.ap.connect(sb.read_imp);

        endfunction

        task drive_cycle(
            bit wr,
            bit rd,
            fifo_data_t data
        );

            @(negedge wif.clk);

            wif.wr_en = wr;
            wif.wr_data = data;
            rif.rd_en = rd;

            @(posedge wif.clk);

            // Monitors and scoreboard complete at +1ps.
            #2ps;

        endtask

        task reset_fifo();

            @(negedge wif.clk);

            wif.wr_en = 0;
            rif.rd_en = 0;
            wif.wr_data = '0;

            reset_vif.arst_n = 0;

            repeat (3)
                @(negedge wif.clk);

            reset_vif.arst_n = 1;

        endtask

        task negative_control_test();

            fifo_write_observation w;
            fifo_read_observation r;

            // Inject one incorrect read-data observation
            // into an isolated scoreboard instance.

            w = fifo_write_observation::type_id::create("nw1");
            r = fifo_read_observation::type_id::create("nr1");

            w.sample_time = 1;
            r.sample_time = 1;

            w.rst_n = 1;
            r.rst_n = 1;

            w.ready = 1;
            r.ready = 1;

            w.requested = 1;
            w.accepted = 1;
            w.data = 8'hA5;
            w.full_before = 0;
            w.peer_read_accept = 0;
            w.overflow = 0;

            r.requested = 0;
            r.accepted = 0;
            r.empty_before = 1;
            r.data = 0;
            r.rd_valid = 0;
            r.underflow = 0;

            negative_sb.write_wr(w);
            negative_sb.write_rd(r);

            w = fifo_write_observation::type_id::create("nw2");
            r = fifo_read_observation::type_id::create("nr2");

            w.sample_time = 2;
            r.sample_time = 2;

            w.rst_n = 1;
            r.rst_n = 1;

            w.ready = 1;
            r.ready = 1;

            w.requested = 0;
            w.accepted = 0;
            w.data = 0;
            w.full_before = 0;
            w.peer_read_accept = 1;
            w.overflow = 0;

            r.requested = 1;
            r.accepted = 1;
            r.empty_before = 0;

            // Intentionally wrong data.
            r.data = 8'h5A;

            r.rd_valid = 1;
            r.underflow = 0;

            negative_sb.write_rd(r);
            negative_sb.write_wr(w);

            if (negative_sb.mismatches != 1)
                `uvm_fatal(
                    "NEGATIVE_CONTROL",
                    "Expected exactly one detected mismatch"
                )

            `uvm_info(
                "U04",
                "U04_NEGATIVE_CONTROL=PASS",
                UVM_LOW
            )

        endtask

        task run_phase(uvm_phase phase);

            bit wr;
            bit rd;
            fifo_data_t data;

            phase.raise_objection(this);

            reset_fifo();

            // Empty boundary and underflow.

            drive_cycle(0, 1, 0);

            // Simultaneous read/write at empty:
            // write accepted, read rejected.

            drive_cycle(1, 1, 8'hA5);
            drive_cycle(0, 1, 0);

            // Fill every occupancy level.

            for (int i = 0; i < FIFO_DEPTH; i++)
                drive_cycle(1, 0, DATA_WIDTH'(i));

            // Overflow at full.

            drive_cycle(1, 0, 8'hEE);

            // Full replacement with old-data reads.

            repeat (32)
                drive_cycle(1, 1, DATA_WIDTH'($urandom));

            // Drain completely.

            repeat (FIFO_DEPTH)
                drive_cycle(0, 1, 0);

            drive_cycle(0, 1, 0);

            // Reset while FIFO contains data.

            repeat (8)
                drive_cycle(1, 0, DATA_WIDTH'($urandom));

            reset_fifo();

            drive_cycle(0, 1, 0);

            // Exhaustive 8-bit data transfer.

            for (int i = 0; i < 256; i++) begin

                drive_cycle(1, 0, DATA_WIDTH'(i));
                drive_cycle(0, 1, 0);

            end

            // Randomized independent requests.

            repeat (10000) begin

                wr = ($urandom_range(0, 1) != 0);
                rd = ($urandom_range(0, 1) != 0);
                data = DATA_WIDTH'($urandom);

                drive_cycle(wr, rd, data);

            end

            // Drain the model and DUT.

            repeat (FIFO_DEPTH)
                drive_cycle(0, 1, 0);

            drive_cycle(0, 0, 0);

            negative_control_test();

            if (sb.mismatches != 0)
                `uvm_fatal("U04", "Scoreboard mismatches detected")

            if (sb.remaining() != 0)
                `uvm_fatal("U04", "Final reference queue not empty")

            if (sb.writes != sb.reads + sb.reset_discarded)
                `uvm_fatal("U04", "Data accounting mismatch")

            if (sb.occupancy_seen !== {FIFO_DEPTH+1{1'b1}})
                `uvm_fatal("U04", "Missing occupancy levels")

            if (sb.full_replacements < 32 ||
                sb.empty_simultaneous == 0 ||
                sb.overflow_events == 0 ||
                sb.underflow_events == 0 ||
                sb.reset_discarded < 8)
                `uvm_fatal("U04", "Boundary/reset evidence missing")

            if (wmon.samples != rmon.samples ||
                wmon.samples != sb.paired_cycles)
                `uvm_fatal("U04", "Monitor pairing mismatch")

            if (wmon.accepted_writes != sb.writes ||
                rmon.accepted_reads != sb.reads)
                `uvm_fatal("U04", "Monitor acceptance mismatch")

            if (sb.pending_write != null ||
                sb.pending_read != null)
                `uvm_fatal("U04", "Pending observation remains")

            `uvm_info("U04", $sformatf(
                "U04_PAIRED_CYCLES=%0d",
                sb.paired_cycles
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_SCOREBOARD_CHECKS=%0d",
                sb.checks
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_DATA_COMPARISONS=%0d",
                sb.data_comparisons
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_ACCEPTED_WRITES=%0d",
                sb.writes
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_ACCEPTED_READS=%0d",
                sb.reads
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_OVERFLOW_EVENTS=%0d",
                sb.overflow_events
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_UNDERFLOW_EVENTS=%0d",
                sb.underflow_events
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_FULL_REPLACEMENTS=%0d",
                sb.full_replacements
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_EMPTY_SIMULTANEOUS=%0d",
                sb.empty_simultaneous
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_RESET_DISCARDED=%0d",
                sb.reset_discarded
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_RESET_CYCLES=%0d",
                sb.reset_cycles
            ), UVM_LOW)

            `uvm_info("U04", $sformatf(
                "U04_MAX_OCCUPANCY=%0d",
                sb.max_occupancy
            ), UVM_LOW)

            `uvm_info("U04",
                "U04_OCCUPANCY_LEVELS=17/17",
                UVM_LOW)

            `uvm_info("U04",
                "U04_RANDOM_CYCLES=10000",
                UVM_LOW)

            `uvm_info("U04",
                "U04_EXHAUSTIVE_DATA_VALUES=256",
                UVM_LOW)

            `uvm_info("U04",
                "U04_FINAL_QUEUE=0",
                UVM_LOW)

            `uvm_info("U04",
                "U04_SCOREBOARD_MISMATCHES=0",
                UVM_LOW)

            `uvm_info("U04",
                "U04_DATA_ACCOUNTING=PASS",
                UVM_LOW)

            `uvm_info("U04",
                "U04_MONITOR_PAIRING=PASS",
                UVM_LOW)

            `uvm_info("U04",
                "U04_SYNC_DUT_INTEGRATION=PASS",
                UVM_LOW)

            phase.drop_objection(this);

        endtask

    endclass

endpackage


module fifo_u04_tb;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_u04_test_pkg::*;

    logic clk = 0;

    always #5 clk = ~clk;

    fifo_write_if #(DATA_WIDTH) wif(clk);

    fifo_read_if #(DATA_WIDTH) rif(clk);

    fifo_sync_status_if #(
        FIFO_DEPTH, COUNT_WIDTH
    ) sif(clk);

    fifo_reset_if reset_if(clk, clk);

    assign wif.rst_n = reset_if.arst_n;
    assign rif.rst_n = reset_if.arst_n;
    assign sif.rst_n = reset_if.arst_n;

    assign wif.ready = reset_if.arst_n;
    assign rif.ready = reset_if.arst_n;

    assign reset_if.wr_ready = wif.ready;
    assign reset_if.rd_ready = rif.ready;

    assign wif.peer_read_accept =
        rif.rd_en && !rif.empty;

    assign sif.full = wif.full;
    assign sif.empty = rif.empty;

    sync_fifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(FIFO_DEPTH),
        .ALMOST_FULL_LEVEL(ALMOST_FULL_LEVEL),
        .ALMOST_EMPTY_LEVEL(ALMOST_EMPTY_LEVEL)
    ) dut (
        .clk(clk),
        .rst_n(reset_if.arst_n),

        .wr_en(wif.wr_en),
        .wr_data(wif.wr_data),

        .rd_en(rif.rd_en),
        .rd_data(rif.rd_data),
        .rd_valid(rif.rd_valid),

        .full(wif.full),
        .empty(rif.empty),

        .almost_full(sif.almost_full),
        .almost_empty(sif.almost_empty),

        .overflow(wif.overflow),
        .underflow(rif.underflow),

        .occupancy(sif.occupancy)
    );

    initial begin

        reset_if.arst_n = 0;

        wif.wr_en = 0;
        wif.wr_data = 0;
        rif.rd_en = 0;

        uvm_config_db#(
            virtual fifo_write_if #(DATA_WIDTH)
        )::set(null, "uvm_test_top", "wif", wif);

        uvm_config_db#(
            virtual fifo_read_if #(DATA_WIDTH)
        )::set(null, "uvm_test_top", "rif", rif);

        uvm_config_db#(
            virtual fifo_write_if #(DATA_WIDTH)
        )::set(null, "uvm_test_top.wmon", "vif", wif);

        uvm_config_db#(
            virtual fifo_read_if #(DATA_WIDTH)
        )::set(null, "uvm_test_top.rmon", "vif", rif);

        uvm_config_db#(
            virtual fifo_sync_status_if #(
                FIFO_DEPTH, COUNT_WIDTH
            )
        )::set(null, "uvm_test_top.sb", "status_vif", sif);

        uvm_config_db#(
            virtual fifo_reset_if
        )::set(
            null, "uvm_test_top",
            "reset_vif", reset_if
        );

        uvm_config_db#(fifo_mode_e)::set(
            null, "uvm_test_top.wmon",
            "mode", FIFO_SYNC
        );

        run_test("fifo_u04_test");

    end

    initial begin

        #1000000;

        $fatal(1, "U04 watchdog timeout");

    end

endmodule
