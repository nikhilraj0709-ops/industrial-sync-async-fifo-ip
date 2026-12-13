package fifo_u05_test_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_env_pkg::*;
    import fifo_uvm_virtual_sequence_pkg::*;

    `include "uvm_macros.svh"

    class fifo_u05_test extends uvm_test;

        `uvm_component_utils(fifo_u05_test)

        fifo_sync_env env;

        virtual fifo_reset_if reset_vif;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            env = fifo_sync_env::type_id::create(
                "env", this
            );

            if (!uvm_config_db#(
                virtual fifo_reset_if
            )::get(this, "", "reset_vif", reset_vif))
                `uvm_fatal(
                    "U05",
                    "Missing reset interface"
                )

        endfunction

        function void end_of_elaboration_phase(
            uvm_phase phase
        );

            super.end_of_elaboration_phase(phase);

            uvm_top.print_topology();

        endfunction

        task run_phase(uvm_phase phase);

            fifo_integrated_vseq vseq;

            phase.raise_objection(this);

            repeat (5)
                @(negedge reset_vif.wr_clk);

            reset_vif.arst_n = 1;

            vseq =
                fifo_integrated_vseq::type_id::create(
                    "vseq"
                );

            vseq.start(env.vseqr);

            repeat (4)
                @(posedge reset_vif.wr_clk);

            #2ps;

            if (env.sb.mismatches != 0)
                `uvm_fatal(
                    "U05",
                    "Unexpected scoreboard mismatches"
                )

            if (env.sb.remaining() != 0)
                `uvm_fatal(
                    "U05",
                    "Final queue is not empty"
                )

            if (env.sb.writes !=
                env.sb.reads + env.sb.reset_discarded)
                `uvm_fatal(
                    "U05",
                    "Data accounting mismatch"
                )

            if (env.sb.data_comparisons != env.sb.reads)
                `uvm_fatal(
                    "U05",
                    "Read comparison accounting failed"
                )

            if (env.wa.drv.items_completed !=
                vseq.write_items ||
                env.ra.drv.items_completed !=
                vseq.read_items)
                `uvm_fatal(
                    "U05",
                    "Driver item accounting mismatch"
                )

            if (env.wa.drv.signal_checks !=
                vseq.write_items ||
                env.ra.drv.signal_checks !=
                vseq.read_items)
                `uvm_fatal(
                    "U05",
                    "Driver signal accounting mismatch"
                )

            if (env.wa.mon.requests !=
                env.wa.drv.enabled_requests ||
                env.ra.mon.requests !=
                env.ra.drv.enabled_requests)
                `uvm_fatal(
                    "U05",
                    "Driver-monitor request mismatch"
                )

            if (env.wa.mon.accepted_writes !=
                env.sb.writes ||
                env.ra.mon.accepted_reads !=
                env.sb.reads)
                `uvm_fatal(
                    "U05",
                    "Monitor-scoreboard accounting mismatch"
                )

            if (env.passive_wa.mon.samples !=
                env.wa.mon.samples ||
                env.passive_ra.mon.samples !=
                env.ra.mon.samples)
                `uvm_fatal(
                    "U05",
                    "Passive monitor sample mismatch"
                )

            if (env.passive_wa.mon.requests !=
                env.wa.mon.requests ||
                env.passive_ra.mon.requests !=
                env.ra.mon.requests)
                `uvm_fatal(
                    "U05",
                    "Passive monitor request mismatch"
                )

            if (env.passive_wa.mon.accepted_writes !=
                env.sb.writes ||
                env.passive_ra.mon.accepted_reads !=
                env.sb.reads)
                `uvm_fatal(
                    "U05",
                    "Passive acceptance mismatch"
                )

            if (env.wa.mon.samples !=
                env.sb.paired_cycles ||
                env.ra.mon.samples !=
                env.sb.paired_cycles)
                `uvm_fatal(
                    "U05",
                    "Scoreboard cycle pairing mismatch"
                )

            if (env.sb.pending_write != null ||
                env.sb.pending_read != null)
                `uvm_fatal(
                    "U05",
                    "Pending observations remain"
                )

            if (env.sb.overflow_events < 4 ||
                env.sb.underflow_events < 4)
                `uvm_fatal(
                    "U05",
                    "Boundary evidence missing"
                )

            if (env.sb.occupancy_seen !==
                {FIFO_DEPTH+1{1'b1}})
                `uvm_fatal(
                    "U05",
                    "Occupancy levels missing"
                )

            if (env.sb.reset_discarded != 0)
                `uvm_fatal(
                    "U05",
                    "Unexpected reset data discard"
                )

            `uvm_info("U05", $sformatf(
                "U05_WRITE_ITEMS=%0d",
                vseq.write_items
            ), UVM_LOW)

            `uvm_info("U05", $sformatf(
                "U05_READ_ITEMS=%0d",
                vseq.read_items
            ), UVM_LOW)

            `uvm_info("U05", $sformatf(
                "U05_SCOREBOARD_CHECKS=%0d",
                env.sb.checks
            ), UVM_LOW)

            `uvm_info("U05", $sformatf(
                "U05_PAIRED_CYCLES=%0d",
                env.sb.paired_cycles
            ), UVM_LOW)

            `uvm_info("U05", $sformatf(
                "U05_ACCEPTED_WRITES=%0d",
                env.sb.writes
            ), UVM_LOW)

            `uvm_info("U05", $sformatf(
                "U05_ACCEPTED_READS=%0d",
                env.sb.reads
            ), UVM_LOW)

            `uvm_info("U05", $sformatf(
                "U05_DATA_COMPARISONS=%0d",
                env.sb.data_comparisons
            ), UVM_LOW)

            `uvm_info("U05", $sformatf(
                "U05_OVERFLOW_EVENTS=%0d",
                env.sb.overflow_events
            ), UVM_LOW)

            `uvm_info("U05", $sformatf(
                "U05_UNDERFLOW_EVENTS=%0d",
                env.sb.underflow_events
            ), UVM_LOW)

            `uvm_info("U05", $sformatf(
                "U05_WRITE_REQUESTS=%0d",
                env.wa.mon.requests
            ), UVM_LOW)

            `uvm_info("U05", $sformatf(
                "U05_READ_REQUESTS=%0d",
                env.ra.mon.requests
            ), UVM_LOW)

            `uvm_info(
                "U05",
                "U05_DRIVER_MONITOR_ACCOUNTING=PASS",
                UVM_LOW
            )

            `uvm_info(
                "U05",
                "U05_PASSIVE_MONITOR_ACCOUNTING=PASS",
                UVM_LOW
            )

            `uvm_info(
                "U05",
                "U05_DATA_ACCOUNTING=PASS",
                UVM_LOW
            )

            `uvm_info(
                "U05",
                "U05_OCCUPANCY_LEVELS=17/17",
                UVM_LOW
            )

            `uvm_info(
                "U05",
                "U05_FINAL_QUEUE=0",
                UVM_LOW
            )

            `uvm_info(
                "U05",
                "U05_SCOREBOARD_MISMATCHES=0",
                UVM_LOW
            )

            `uvm_info(
                "U05",
                "U05_END_TO_END_INTEGRATION=PASS",
                UVM_LOW
            )

            phase.drop_objection(this);

        endtask

    endclass

endpackage


module fifo_u05_tb;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_u05_test_pkg::*;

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

        run_test("fifo_u05_test");

    end

    initial begin

        #2000000;

        $fatal(1, "U05 watchdog timeout");

    end

endmodule
