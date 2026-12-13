package fifo_uvm_async_regression_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_driver_pkg::*;
    import fifo_uvm_fast_driver_pkg::*;
    import fifo_uvm_sequencer_pkg::*;
    import fifo_uvm_sequence_pkg::*;
    import fifo_uvm_agent_pkg::*;
    import fifo_uvm_env_pkg::*;
    import fifo_uvm_virtual_sequence_pkg::*;

    `include "uvm_macros.svh"

    `uvm_analysis_imp_decl(_async_wr)
    `uvm_analysis_imp_decl(_async_rd)

    class fifo_async_scoreboard extends uvm_scoreboard;

        `uvm_component_utils(fifo_async_scoreboard)

        uvm_analysis_imp_async_wr #(
            fifo_write_observation,
            fifo_async_scoreboard
        ) write_imp;

        uvm_analysis_imp_async_rd #(
            fifo_read_observation,
            fifo_async_scoreboard
        ) read_imp;

        fifo_write_observation pending_w;
        fifo_read_observation pending_r;

        fifo_data_t model_queue[$];

        longint unsigned checks;
        longint unsigned mismatches;
        longint unsigned writes;
        longint unsigned reads;
        longint unsigned comparisons;
        longint unsigned overflow_events;
        longint unsigned underflow_events;
        longint unsigned write_requests;
        longint unsigned read_requests;
        longint unsigned write_samples;
        longint unsigned read_samples;
        longint unsigned coincident_edges;
        longint unsigned simultaneous_accepts;

        int unsigned max_occupancy;

        bit [FIFO_DEPTH:0] occupancy_seen;

        function new(
            string name,
            uvm_component parent
        );

            super.new(name, parent);

            write_imp = new("write_imp", this);
            read_imp = new("read_imp", this);

            occupancy_seen = '0;
            occupancy_seen[0] = 1;

        endfunction

        function void verify(
            bit condition,
            string message
        );

            checks++;

            if (!condition) begin

                mismatches++;

                `uvm_fatal(
                    "ASYNC_SB",
                    message
                )

            end

        endfunction

        function void record_occupancy();

            verify(
                model_queue.size() <= FIFO_DEPTH,
                "Reference queue exceeded FIFO depth"
            );

            occupancy_seen[model_queue.size()] = 1;

            if (model_queue.size() > max_occupancy)
                max_occupancy = model_queue.size();

        endfunction

        function void process_write(
            fifo_write_observation t
        );

            bit expected_accept;
            bit expected_overflow;

            write_samples++;

            if (t.rst_n !== 1'b1 ||
                t.ready !== 1'b1)
                return;

            verify(
                !$isunknown({
                    t.requested,
                    t.full_before,
                    t.overflow,
                    t.accepted
                }),
                "Unknown write control signal"
            );

            expected_accept =
                t.requested && !t.full_before;

            expected_overflow =
                t.requested && t.full_before;

            verify(
                t.accepted === expected_accept,
                "Write acceptance mismatch"
            );

            verify(
                t.overflow === expected_overflow,
                "Overflow response mismatch"
            );

            if (t.requested)
                write_requests++;

            if (expected_overflow)
                overflow_events++;

            if (expected_accept) begin

                verify(
                    model_queue.size() < FIFO_DEPTH,
                    "Write accepted into physically full FIFO"
                );

                verify(
                    !$isunknown(t.data),
                    "Unknown accepted write data"
                );

                model_queue.push_back(t.data);

                writes++;

                record_occupancy();

            end

        endfunction

        function void process_read(
            fifo_read_observation t
        );

            bit expected_accept;
            bit expected_underflow;

            fifo_data_t expected_data;

            read_samples++;

            if (t.rst_n !== 1'b1 ||
                t.ready !== 1'b1)
                return;

            verify(
                !$isunknown({
                    t.requested,
                    t.empty_before,
                    t.rd_valid,
                    t.underflow,
                    t.accepted
                }),
                "Unknown read control signal"
            );

            expected_accept =
                t.requested && !t.empty_before;

            expected_underflow =
                t.requested && t.empty_before;

            verify(
                t.accepted === expected_accept,
                "Read acceptance mismatch"
            );

            verify(
                t.rd_valid === expected_accept,
                "Read-valid response mismatch"
            );

            verify(
                t.underflow === expected_underflow,
                "Underflow response mismatch"
            );

            if (t.requested)
                read_requests++;

            if (expected_underflow)
                underflow_events++;

            if (expected_accept) begin

                verify(
                    model_queue.size() > 0,
                    "Read accepted from physically empty FIFO"
                );

                expected_data = model_queue.pop_front();

                verify(
                    t.data === expected_data,
                    $sformatf(
                        "Data mismatch expected=%h actual=%h",
                        expected_data,
                        t.data
                    )
                );

                reads++;
                comparisons++;

                record_occupancy();

            end

        endfunction

        function void write_async_wr(
            fifo_write_observation t
        );

            verify(
                pending_w == null,
                "Unprocessed write observation"
            );

            if (!$cast(pending_w, t.clone()))
                `uvm_fatal("ASYNC_SB", "Write clone failed")

        endfunction

        function void write_async_rd(
            fifo_read_observation t
        );

            verify(
                pending_r == null,
                "Unprocessed read observation"
            );

            if (!$cast(pending_r, t.clone()))
                `uvm_fatal("ASYNC_SB", "Read clone failed")

        endfunction

        task run_phase(uvm_phase phase);

            forever begin

                wait (
                    pending_w != null ||
                    pending_r != null
                );

                // Allow both domain monitors to publish
                // observations from coincident clock edges.

                #1ps;

                if (pending_w != null &&
                    pending_r != null) begin

                    if (pending_w.sample_time ==
                        pending_r.sample_time) begin

                        coincident_edges++;

                        if (pending_w.accepted === 1'b1 &&
                            pending_r.accepted === 1'b1)
                            simultaneous_accepts++;

                        // Async FIFO has no same-edge bypass.
                        // Read old queued data before appending.

                        process_read(pending_r);
                        process_write(pending_w);

                    end else if (
                        pending_w.sample_time <
                        pending_r.sample_time
                    ) begin

                        process_write(pending_w);
                        process_read(pending_r);

                    end else begin

                        process_read(pending_r);
                        process_write(pending_w);

                    end

                end else if (pending_w != null) begin

                    process_write(pending_w);

                end else begin

                    process_read(pending_r);

                end

                pending_w = null;
                pending_r = null;

            end

        endtask

        function int remaining();

            return model_queue.size();

        endfunction

    endclass


    // ------------------------------------------
    // Dedicated async monitors
    // ------------------------------------------

    class fifo_async_write_monitor extends uvm_monitor;

        `uvm_component_utils(fifo_async_write_monitor)

        virtual fifo_write_if #(DATA_WIDTH) vif;

        uvm_analysis_port #(fifo_write_observation) ap;

        function new(
            string name,
            uvm_component parent
        );

            super.new(name, parent);
            ap = new("ap", this);

        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            if (!uvm_config_db#(
                virtual fifo_write_if #(DATA_WIDTH)
            )::get(this, "", "vif", vif))
                `uvm_fatal("ASYNC_WMON", "Missing write interface")

        endfunction

        task run_phase(uvm_phase phase);

            fifo_write_observation t;

            forever begin

                @(posedge vif.clk);

                t = fifo_write_observation::type_id::create("t");

                t.sample_time = $time;
                t.rst_n = vif.rst_n;
                t.ready = vif.ready;
                t.requested = vif.wr_en;
                t.data = vif.wr_data;
                t.full_before = vif.full;
                t.peer_read_accept = 0;

                t.accepted =
                    t.rst_n &&
                    t.ready &&
                    t.requested &&
                    !t.full_before;

                #1ps;

                t.overflow = vif.overflow;

                ap.write(t);

            end

        endtask

    endclass


    class fifo_async_read_monitor extends uvm_monitor;

        `uvm_component_utils(fifo_async_read_monitor)

        virtual fifo_read_if #(DATA_WIDTH) vif;

        uvm_analysis_port #(fifo_read_observation) ap;

        function new(
            string name,
            uvm_component parent
        );

            super.new(name, parent);
            ap = new("ap", this);

        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            if (!uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::get(this, "", "vif", vif))
                `uvm_fatal("ASYNC_RMON", "Missing read interface")

        endfunction

        task run_phase(uvm_phase phase);

            fifo_read_observation t;

            forever begin

                @(posedge vif.clk);

                t = fifo_read_observation::type_id::create("t");

                t.sample_time = $time;
                t.rst_n = vif.rst_n;
                t.ready = vif.ready;
                t.requested = vif.rd_en;
                t.empty_before = vif.empty;

                t.accepted =
                    t.rst_n &&
                    t.ready &&
                    t.requested &&
                    !t.empty_before;

                #1ps;

                t.data = vif.rd_data;
                t.rd_valid = vif.rd_valid;
                t.underflow = vif.underflow;

                ap.write(t);

            end

        endtask

    endclass


    // ------------------------------------------
    // Async environment
    // ------------------------------------------

    class fifo_async_env extends uvm_env;

        `uvm_component_utils(fifo_async_env)

        fifo_write_sequencer wseqr;
        fifo_read_sequencer rseqr;

        fifo_fast_write_driver wdrv;
        fifo_fast_read_driver rdrv;

        fifo_async_write_monitor wmon;
        fifo_async_read_monitor rmon;

        fifo_async_scoreboard sb;

        function new(
            string name,
            uvm_component parent
        );

            super.new(name, parent);

        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            wseqr = fifo_write_sequencer::type_id::create(
                "wseqr", this
            );

            rseqr = fifo_read_sequencer::type_id::create(
                "rseqr", this
            );

            wdrv = fifo_fast_write_driver::type_id::create(
                "wdrv", this
            );

            rdrv = fifo_fast_read_driver::type_id::create(
                "rdrv", this
            );

            wmon = fifo_async_write_monitor::type_id::create(
                "wmon", this
            );

            rmon = fifo_async_read_monitor::type_id::create(
                "rmon", this
            );

            sb = fifo_async_scoreboard::type_id::create(
                "sb", this
            );

        endfunction

        function void connect_phase(uvm_phase phase);

            super.connect_phase(phase);

            wdrv.seq_item_port.connect(
                wseqr.seq_item_export
            );

            rdrv.seq_item_port.connect(
                rseqr.seq_item_export
            );

            wmon.ap.connect(sb.write_imp);
            rmon.ap.connect(sb.read_imp);

        endfunction

    endclass


    // ------------------------------------------
    // U07 regression test
    // ------------------------------------------

    class fifo_u07_test extends uvm_test;

        `uvm_component_utils(fifo_u07_test)

        fifo_async_env env;

        virtual fifo_reset_if reset_vif;
        virtual fifo_write_if #(DATA_WIDTH) wvif;
        virtual fifo_read_if #(DATA_WIDTH) rvif;

        int unsigned write_items;
        int unsigned read_items;

        function new(
            string name,
            uvm_component parent
        );

            super.new(name, parent);

        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            env = fifo_async_env::type_id::create(
                "env", this
            );

            if (!uvm_config_db#(
                virtual fifo_reset_if
            )::get(this, "", "reset_vif", reset_vif))
                `uvm_fatal("U07", "Missing reset interface")

            if (!uvm_config_db#(
                virtual fifo_write_if #(DATA_WIDTH)
            )::get(this, "", "write_vif", wvif))
                `uvm_fatal("U07", "Missing write interface")

            if (!uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::get(this, "", "read_vif", rvif))
                `uvm_fatal("U07", "Missing read interface")

        endfunction

        task settle_domains();

            fork

                repeat (8)
                    @(posedge reset_vif.wr_clk);

                repeat (8)
                    @(posedge reset_vif.rd_clk);

            join

            #5ps;

        endtask

        task write_burst(int unsigned count);

            fifo_fill_seq seq;

            seq = fifo_fill_seq::type_id::create("fill");

            seq.num_items = count;

            seq.start(env.wseqr);

            if (seq.completed != count)
                `uvm_fatal("U07", "Write burst incomplete")

            write_items += seq.completed;

        endtask

        task read_burst(int unsigned count);

            fifo_drain_seq seq;

            seq = fifo_drain_seq::type_id::create("drain");

            seq.num_items = count;

            seq.start(env.rseqr);

            if (seq.completed != count)
                `uvm_fatal("U07", "Read burst incomplete")

            read_items += seq.completed;

        endtask

        function void metric(
            string name,
            longint unsigned value
        );

            `uvm_info(
                "U07",
                $sformatf("%s=%0d", name, value),
                UVM_LOW
            )

        endfunction

        task run_phase(uvm_phase phase);

            fifo_write_random_seq wrandom;
            fifo_read_random_seq rrandom;

            phase.raise_objection(this);

            // Initial reset-safe wrapper qualification.

            #100ns;

            if (reset_vif.wr_ready !== 1'b0 ||
                reset_vif.rd_ready !== 1'b0 ||
                wvif.full !== 1'b1 ||
                rvif.empty !== 1'b1 ||
                rvif.rd_valid !== 1'b0)
                `uvm_fatal("U07", "Reset-safe output mismatch")

            #1ns;

            reset_vif.arst_n = 1;

            wait (
                reset_vif.wr_ready === 1'b1 &&
                reset_vif.rd_ready === 1'b1
            );

            settle_domains();

            if (wvif.full !== 1'b0 ||
                rvif.empty !== 1'b1)
                `uvm_fatal("U07", "Initial flag mismatch")

            `uvm_info(
                "U07",
                "U07_INITIAL_RESET_RELEASE=PASS",
                UVM_LOW
            )

            // Directed underflow.

            read_burst(8);

            // Fill and deliberately overflow.

            write_burst(FIFO_DEPTH + 8);

            settle_domains();

            if (env.sb.remaining() != FIFO_DEPTH ||
                wvif.full !== 1'b1 ||
                rvif.empty !== 1'b0)
                `uvm_fatal("U07", "Full boundary mismatch")

            // Drain and deliberately underflow.

            read_burst(FIFO_DEPTH + 8);

            settle_domains();

            if (env.sb.remaining() != 0 ||
                rvif.empty !== 1'b1 ||
                wvif.full !== 1'b0)
                `uvm_fatal("U07", "Empty boundary mismatch")

            // Repeated pointer wraparound.

            repeat (64) begin

                write_burst(FIFO_DEPTH);

                settle_domains();

                if (env.sb.remaining() != FIFO_DEPTH ||
                    wvif.full !== 1'b1)
                    `uvm_fatal("U07", "Fill boundary mismatch")

                read_burst(FIFO_DEPTH);

                settle_domains();

                if (env.sb.remaining() != 0 ||
                    rvif.empty !== 1'b1)
                    `uvm_fatal("U07", "Drain boundary mismatch")

            end

            `uvm_info(
                "U07",
                "U07_DIRECTED_BOUNDARIES=PASS",
                UVM_LOW
            )

            // Concurrent traffic across independent clocks.

            fork

                write_burst(2048);
                read_burst(2048);

            join

            settle_domains();

            read_burst(FIFO_DEPTH + 8);

            settle_domains();

            if (env.sb.remaining() != 0)
                `uvm_fatal("U07", "Concurrent drain failed")

            // Independent constrained-random traffic.

            wrandom =
                fifo_write_random_seq::type_id::create(
                    "wrandom"
                );

            rrandom =
                fifo_read_random_seq::type_id::create(
                    "rrandom"
                );

            wrandom.num_items = 10000;
            rrandom.num_items = 10000;

            fork

                wrandom.start(env.wseqr);
                rrandom.start(env.rseqr);

            join

            if (wrandom.completed != 10000 ||
                rrandom.completed != 10000)
                `uvm_fatal("U07", "Random sequence incomplete")

            write_items += wrandom.completed;
            read_items += rrandom.completed;

            settle_domains();

            read_burst(FIFO_DEPTH + 8);

            settle_domains();

            // ----------------------------------
            // Final independent accounting
            // ----------------------------------

            if (write_items != 13096 ||
                read_items != 13152)
                `uvm_fatal("U07", "Sequence accounting failed")

            if (env.sb.mismatches != 0 ||
                env.sb.remaining() != 0)
                `uvm_fatal("U07", "Final scoreboard failure")

            if (env.sb.writes != env.sb.reads ||
                env.sb.comparisons != env.sb.reads)
                `uvm_fatal("U07", "Data accounting failed")

            if (env.sb.write_requests !=
                env.sb.writes + env.sb.overflow_events)
                `uvm_fatal("U07", "Write accounting failed")

            if (env.sb.read_requests !=
                env.sb.reads + env.sb.underflow_events)
                `uvm_fatal("U07", "Read accounting failed")

            if (env.wdrv.items_completed != write_items ||
                env.rdrv.items_completed != read_items)
                `uvm_fatal("U07", "Driver item mismatch")

            if (env.wdrv.signal_checks != write_items ||
                env.rdrv.signal_checks != read_items)
                `uvm_fatal("U07", "Driver check mismatch")

            if (env.wdrv.enabled_requests !=
                env.sb.write_requests ||
                env.rdrv.enabled_requests !=
                env.sb.read_requests)
                `uvm_fatal("U07", "Monitor accounting failed")

            if (env.sb.overflow_events < 8 ||
                env.sb.underflow_events < 16)
                `uvm_fatal("U07", "Boundary coverage missing")

            if (env.sb.occupancy_seen !==
                {FIFO_DEPTH+1{1'b1}})
                `uvm_fatal("U07", "Occupancy levels missing")

            if (env.sb.coincident_edges == 0 ||
                env.sb.simultaneous_accepts == 0)
                `uvm_fatal("U07", "Coincident traffic missing")

            if (env.sb.pending_w != null ||
                env.sb.pending_r != null)
                `uvm_fatal("U07", "Pending observations remain")

            if (rvif.empty !== 1'b1 ||
                wvif.full !== 1'b0)
                `uvm_fatal("U07", "Final flag mismatch")

            metric("U07_WRITE_ITEMS", write_items);
            metric("U07_READ_ITEMS", read_items);
            metric("U07_RANDOM_ITEMS", 20000);
            metric("U07_SCOREBOARD_CHECKS", env.sb.checks);
            metric("U07_ACCEPTED_WRITES", env.sb.writes);
            metric("U07_ACCEPTED_READS", env.sb.reads);
            metric("U07_DATA_COMPARISONS", env.sb.comparisons);
            metric("U07_WRITE_REQUESTS", env.sb.write_requests);
            metric("U07_READ_REQUESTS", env.sb.read_requests);
            metric("U07_OVERFLOW_EVENTS", env.sb.overflow_events);
            metric("U07_UNDERFLOW_EVENTS", env.sb.underflow_events);
            metric("U07_WRITE_SAMPLES", env.sb.write_samples);
            metric("U07_READ_SAMPLES", env.sb.read_samples);
            metric("U07_COINCIDENT_EDGES", env.sb.coincident_edges);
            metric("U07_SIMULTANEOUS_ACCEPTS", env.sb.simultaneous_accepts);
            metric("U07_MAX_OCCUPANCY", env.sb.max_occupancy);
            metric("U07_FINAL_QUEUE", env.sb.remaining());
            metric("U07_MISMATCHES", env.sb.mismatches);

            `uvm_info(
                "U07",
                "U07_OCCUPANCY_LEVELS=17/17",
                UVM_LOW
            )

            `uvm_info(
                "U07",
                "U07_DATA_ACCOUNTING=PASS",
                UVM_LOW
            )

            `uvm_info(
                "U07",
                "U07_MONITOR_ACCOUNTING=PASS",
                UVM_LOW
            )

            `uvm_info(
                "U07",
                "U07_SEED_RESULT=PASS",
                UVM_LOW
            )

            phase.drop_objection(this);

        endtask

    endclass

endpackage

