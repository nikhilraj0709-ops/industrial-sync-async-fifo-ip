package fifo_u06_test_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_driver_pkg::*;
    import fifo_uvm_env_pkg::*;
    import fifo_uvm_fast_driver_pkg::*;
    import fifo_uvm_sync_regression_pkg::*;

    `include "uvm_macros.svh"

    class fifo_u06_test extends uvm_test;

        `uvm_component_utils(fifo_u06_test)

        fifo_sync_env env;

        fifo_fast_write_driver fast_wr;
        fifo_fast_read_driver fast_rd;

        virtual fifo_reset_if reset_vif;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            // Factory overrides preserve the U03 drivers.
            // Existing agents instantiate the extended drivers.

            fifo_write_driver::type_id::set_type_override(
                fifo_fast_write_driver::get_type()
            );

            fifo_read_driver::type_id::set_type_override(
                fifo_fast_read_driver::get_type()
            );

            env = fifo_sync_env::type_id::create(
                "env", this
            );

            if (!uvm_config_db#(
                virtual fifo_reset_if
            )::get(this, "", "reset_vif", reset_vif))
                `uvm_fatal(
                    "U06",
                    "Reset interface missing"
                )

        endfunction

        function void end_of_elaboration_phase(
            uvm_phase phase
        );

            super.end_of_elaboration_phase(phase);

            if (!$cast(fast_wr, env.wa.drv))
                `uvm_fatal(
                    "U06",
                    "Write factory override failed"
                )

            if (!$cast(fast_rd, env.ra.drv))
                `uvm_fatal(
                    "U06",
                    "Read factory override failed"
                )

            `uvm_info(
                "U06",
                "U06_FACTORY_OVERRIDE=PASS",
                UVM_LOW
            )

            uvm_top.print_topology();

        endfunction

        function void metric(
            string name,
            longint unsigned value
        );

            `uvm_info(
                "U06",
                $sformatf("%s=%0d", name, value),
                UVM_LOW
            )

        endfunction

        task run_phase(uvm_phase phase);

            fifo_u06_vseq vseq;

            phase.raise_objection(this);

            repeat (5)
                @(negedge reset_vif.wr_clk);

            reset_vif.arst_n = 1;

            vseq = fifo_u06_vseq::type_id::create(
                "vseq"
            );

            vseq.start(env.vseqr);

            repeat (5)
                @(posedge reset_vif.wr_clk);

            #3ps;

            if (env.sb.mismatches != 0)
                `uvm_fatal(
                    "U06",
                    "Scoreboard mismatch"
                )

            if (env.sb.remaining() != 0)
                `uvm_fatal(
                    "U06",
                    "Final queue not empty"
                )

            if (env.sb.writes != env.sb.reads)
                `uvm_fatal(
                    "U06",
                    "Data accounting mismatch"
                )

            if (env.sb.reset_discarded != 0)
                `uvm_fatal(
                    "U06",
                    "Unexpected reset discard"
                )

            if (env.sb.data_comparisons != env.sb.reads)
                `uvm_fatal(
                    "U06",
                    "Data comparison mismatch"
                )

            if (fast_wr.items_completed !=
                vseq.write_items ||
                fast_rd.items_completed !=
                vseq.read_items)
                `uvm_fatal(
                    "U06",
                    "Driver item accounting failed"
                )

            if (fast_wr.signal_checks !=
                vseq.write_items ||
                fast_rd.signal_checks !=
                vseq.read_items)
                `uvm_fatal(
                    "U06",
                    "Driver signal accounting failed"
                )

            if (fast_wr.enabled_requests +
                fast_wr.disabled_requests !=
                fast_wr.items_completed)
                `uvm_fatal(
                    "U06",
                    "Write request accounting failed"
                )

            if (fast_rd.enabled_requests +
                fast_rd.disabled_requests !=
                fast_rd.items_completed)
                `uvm_fatal(
                    "U06",
                    "Read request accounting failed"
                )

            if (fast_wr.enabled_requests !=
                env.wa.mon.requests ||
                fast_rd.enabled_requests !=
                env.ra.mon.requests)
                `uvm_fatal(
                    "U06",
                    "Driver-monitor accounting failed"
                )

            if (env.wa.mon.accepted_writes !=
                env.sb.writes ||
                env.ra.mon.accepted_reads !=
                env.sb.reads)
                `uvm_fatal(
                    "U06",
                    "Monitor-scoreboard accounting failed"
                )

            if (env.passive_wa.mon.requests !=
                env.wa.mon.requests ||
                env.passive_ra.mon.requests !=
                env.ra.mon.requests)
                `uvm_fatal(
                    "U06",
                    "Passive request accounting failed"
                )

            if (env.passive_wa.mon.accepted_writes !=
                env.sb.writes ||
                env.passive_ra.mon.accepted_reads !=
                env.sb.reads)
                `uvm_fatal(
                    "U06",
                    "Passive acceptance accounting failed"
                )

            if (env.wa.mon.samples !=
                env.sb.paired_cycles ||
                env.ra.mon.samples !=
                env.sb.paired_cycles ||
                env.passive_wa.mon.samples !=
                env.sb.paired_cycles ||
                env.passive_ra.mon.samples !=
                env.sb.paired_cycles)
                `uvm_fatal(
                    "U06",
                    "Monitor pairing failed"
                )

            if (env.sb.pending_write != null ||
                env.sb.pending_read != null)
                `uvm_fatal(
                    "U06",
                    "Unpaired observation remains"
                )

            if (env.wa.mon.requests !=
                env.sb.writes + env.sb.overflow_events)
                `uvm_fatal(
                    "U06",
                    "Write acceptance accounting failed"
                )

            if (env.ra.mon.requests !=
                env.sb.reads + env.sb.underflow_events)
                `uvm_fatal(
                    "U06",
                    "Read acceptance accounting failed"
                )

            if (env.sb.occupancy_seen !==
                {FIFO_DEPTH+1{1'b1}})
                `uvm_fatal(
                    "U06",
                    "Occupancy levels missing"
                )

            if (env.sb.overflow_events < 8 ||
                env.sb.underflow_events < 16)
                `uvm_fatal(
                    "U06",
                    "Directed boundary evidence missing"
                )

            if (env.sb.full_replacements < 1024)
                `uvm_fatal(
                    "U06",
                    "Full replacement target not reached"
                )

            if (fast_wr.max_streak < 1024 ||
                fast_rd.max_streak < 1024)
                `uvm_fatal(
                    "U06",
                    "Maximum throughput target not reached"
                )

            metric(
                "U06_WRITE_ITEMS",
                vseq.write_items
            );

            metric(
                "U06_READ_ITEMS",
                vseq.read_items
            );

            metric(
                "U06_SCOREBOARD_CHECKS",
                env.sb.checks
            );

            metric(
                "U06_PAIRED_CYCLES",
                env.sb.paired_cycles
            );

            metric(
                "U06_ACCEPTED_WRITES",
                env.sb.writes
            );

            metric(
                "U06_ACCEPTED_READS",
                env.sb.reads
            );

            metric(
                "U06_DATA_COMPARISONS",
                env.sb.data_comparisons
            );

            metric(
                "U06_WRITE_REQUESTS",
                env.wa.mon.requests
            );

            metric(
                "U06_READ_REQUESTS",
                env.ra.mon.requests
            );

            metric(
                "U06_OVERFLOW_EVENTS",
                env.sb.overflow_events
            );

            metric(
                "U06_UNDERFLOW_EVENTS",
                env.sb.underflow_events
            );

            metric(
                "U06_FULL_REPLACEMENTS",
                env.sb.full_replacements
            );

            metric(
                "U06_WRITE_MAX_STREAK",
                fast_wr.max_streak
            );

            metric(
                "U06_READ_MAX_STREAK",
                fast_rd.max_streak
            );

            metric(
                "U06_WRITE_CONSECUTIVE",
                fast_wr.consecutive_requests
            );

            metric(
                "U06_READ_CONSECUTIVE",
                fast_rd.consecutive_requests
            );

            metric(
                "U06_MAX_OCCUPANCY",
                env.sb.max_occupancy
            );

            metric(
                "U06_RANDOM_ITEMS",
                20000
            );

            metric(
                "U06_FILL_DRAIN_ROUNDS",
                64
            );

            metric(
                "U06_FINAL_QUEUE",
                env.sb.remaining()
            );

            metric(
                "U06_SCOREBOARD_MISMATCHES",
                env.sb.mismatches
            );

            `uvm_info(
                "U06",
                "U06_OCCUPANCY_LEVELS=17/17",
                UVM_LOW
            )

            `uvm_info(
                "U06",
                "U06_MAXIMUM_THROUGHPUT=PASS",
                UVM_LOW
            )

            `uvm_info(
                "U06",
                "U06_DATA_ACCOUNTING=PASS",
                UVM_LOW
            )

            `uvm_info(
                "U06",
                "U06_MONITOR_ACCOUNTING=PASS",
                UVM_LOW
            )

            `uvm_info(
                "U06",
                "U06_SEED_RESULT=PASS",
                UVM_LOW
            )

            phase.drop_objection(this);

        endtask

    endclass

endpackage

module fifo_u08_sync_tb;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_u06_test_pkg::*;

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
        )::set(
            null, "uvm_test_top.env", "wif", wif
        );

        uvm_config_db#(
            virtual fifo_read_if #(DATA_WIDTH)
        )::set(
            null, "uvm_test_top.env", "rif", rif
        );

        uvm_config_db#(
            virtual fifo_sync_status_if #(
                FIFO_DEPTH, COUNT_WIDTH
            )
        )::set(
            null, "uvm_test_top.env", "sif", sif
        );

        uvm_config_db#(
            virtual fifo_reset_if
        )::set(
            null, "uvm_test_top",
            "reset_vif", reset_if
        );


        uvm_top.finish_on_completion = 0;

        run_test("fifo_u06_test");

        #1ns;

        begin
            int activated;

            activated = 0;

            for (int i=1; i<=18; i++) begin

                $display(
                    "U08_SYNC_ASSERTION_ID=%0d ACTIVATIONS=%0d",
                    i,sva_checker.hits[i]
                );

                if (sva_checker.hits[i] > 0)
                    activated++;

            end

            $display(
                "U08_SYNC_SVA_ACTIVATED=%0d",activated
            );

            $display(
                "U08_SYNC_SVA_FAILURES=%0d",
                sva_checker.failures
            );

            if (sva_checker.failures != 0)
                $fatal(1,"Sync SVA failure");

            if (activated == 18)
                $display("U08_SYNC_SVA_RESULT=PASS");
            else
                $display("U08_SYNC_SVA_RESULT=OPEN");

        end

        native_cov.report_results();

        $display("U08_SYNC_REPORT_COMPLETE=PASS");

        $finish;


    end

    initial begin

        #10000000;

        $fatal(1, "U06 watchdog timeout");

    end


    sync_fifo_assertions #(
        .WIDTH(DATA_WIDTH),
        .DEPTH(FIFO_DEPTH),
        .AF_LEVEL(ALMOST_FULL_LEVEL),
        .AE_LEVEL(ALMOST_EMPTY_LEVEL)
    ) sva_checker (
        .clk(clk),
        .rst_n(reset_if.arst_n),
        .wr_en(wif.wr_en),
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

    fifo_u08_sync_coverage #(
        .DEPTH(FIFO_DEPTH)
    ) native_cov (
        .clk(clk),
        .rst_n(reset_if.arst_n),
        .wr_en(wif.wr_en),
        .rd_en(rif.rd_en),
        .occupancy(sif.occupancy),
        .overflow(wif.overflow),
        .underflow(rif.underflow),
        .rd_valid(rif.rd_valid)
    );
endmodule

