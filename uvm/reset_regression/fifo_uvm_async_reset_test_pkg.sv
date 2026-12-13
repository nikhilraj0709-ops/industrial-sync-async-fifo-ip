package fifo_uvm_async_reset_test_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_sequencer_pkg::*;
    import fifo_uvm_sequence_pkg::*;
    import fifo_uvm_virtual_sequence_pkg::*;
    import fifo_uvm_async_regression_pkg::*;
    import fifo_uvm_reset_driver_pkg::*;
    import fifo_uvm_reset_scoreboard_pkg::*;

    `include "uvm_macros.svh"

    // Independent environment preserves the qualified
    // U07 asynchronous environment.

    class fifo_async_reset_env extends uvm_env;

        `uvm_component_utils(fifo_async_reset_env)

        fifo_write_sequencer wseqr;
        fifo_read_sequencer rseqr;

        fifo_reset_write_driver wdrv;
        fifo_reset_read_driver rdrv;

        fifo_async_write_monitor wmon;
        fifo_async_read_monitor rmon;

        fifo_reset_async_scoreboard sb;

        function new(string name,uvm_component parent);
            super.new(name,parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            wseqr = fifo_write_sequencer::type_id::create(
                "wseqr",this);

            rseqr = fifo_read_sequencer::type_id::create(
                "rseqr",this);

            wdrv = fifo_reset_write_driver::type_id::create(
                "wdrv",this);

            rdrv = fifo_reset_read_driver::type_id::create(
                "rdrv",this);

            wmon = fifo_async_write_monitor::type_id::create(
                "wmon",this);

            rmon = fifo_async_read_monitor::type_id::create(
                "rmon",this);

            sb = fifo_reset_async_scoreboard::type_id::create(
                "sb",this);

        endfunction

        function void connect_phase(uvm_phase phase);

            super.connect_phase(phase);

            wdrv.seq_item_port.connect(
                wseqr.seq_item_export);

            rdrv.seq_item_port.connect(
                rseqr.seq_item_export);

            wmon.ap.connect(sb.write_imp);
            rmon.ap.connect(sb.read_imp);

        endfunction

    endclass


    class fifo_u09_async_test extends uvm_test;

        `uvm_component_utils(fifo_u09_async_test)

        fifo_async_reset_env env;

        virtual fifo_reset_if reset_vif;

        virtual fifo_write_if #(DATA_WIDTH) wvif;
        virtual fifo_read_if #(DATA_WIDTH) rvif;

        longint unsigned expected_write_items;
        longint unsigned expected_read_items;

        int unsigned reset_events;
        int unsigned recovery_tests;
        int unsigned guard_checks;

        int unsigned directed_write_resets;
        int unsigned directed_read_resets;
        int unsigned directed_concurrent_resets;

        bit [FIFO_DEPTH:0] reset_levels;

        function new(string name,uvm_component parent);
            super.new(name,parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            if (!uvm_config_db#(
                virtual fifo_reset_if
            )::get(this,"","reset_vif",reset_vif))
                `uvm_fatal("U09","Missing reset interface")

            if (!uvm_config_db#(
                virtual fifo_write_if #(DATA_WIDTH)
            )::get(this,"","write_vif",wvif))
                `uvm_fatal("U09","Missing write interface")

            if (!uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::get(this,"","read_vif",rvif))
                `uvm_fatal("U09","Missing read interface")

            uvm_config_db#(
                virtual fifo_reset_if
            )::set(this,"env.sb","reset_vif",reset_vif);

            env = fifo_async_reset_env::type_id::create(
                "env",this);

        endfunction

        task automatic verify(
            input bit condition,
            input string message
        );

            if (!condition)
                `uvm_fatal("U09_ASYNC",message)

        endtask

        task automatic settle();

            fork
                repeat (8) @(posedge reset_vif.wr_clk);
                repeat (8) @(posedge reset_vif.rd_clk);
            join

            #5ps;

        endtask

        task automatic write_burst(input int count);

            fifo_fill_seq seq;

            if (count == 0)
                return;

            seq = fifo_fill_seq::type_id::create("fill_seq");

            seq.num_items = count;

            seq.start(env.wseqr);

            verify(seq.completed == count,
                   "Write sequence incomplete");

            expected_write_items += count;

        endtask

        task automatic read_burst(input int count);

            fifo_drain_seq seq;

            if (count == 0)
                return;

            seq = fifo_drain_seq::type_id::create("drain_seq");

            seq.num_items = count;

            seq.start(env.rseqr);

            verify(seq.completed == count,
                   "Read sequence incomplete");

            expected_read_items += count;

        endtask

        task automatic check_reset_outputs();

            verify(wvif.ready === 1'b0,
                   "Write ready high during reset");

            verify(rvif.ready === 1'b0,
                   "Read ready high during reset");

            verify(wvif.full === 1'b1,
                   "Write reset guard failed");

            verify(rvif.empty === 1'b1,
                   "Read reset guard failed");

            verify(wvif.overflow === 1'b0,
                   "Overflow exposed during reset");

            verify(rvif.underflow === 1'b0,
                   "Underflow exposed during reset");

            verify(rvif.rd_valid === 1'b0,
                   "Read valid exposed during reset");

            verify(rvif.rd_data === '0,
                   "Read data exposed during reset");

            guard_checks += 8;

        endtask

        task automatic reset_now();

            // Caller selects a fractional-nanosecond phase,
            // outside monitor observation processing windows.

            reset_levels[env.sb.remaining()] = 1'b1;

            reset_vif.arst_n = 0;

            reset_events++;

            #5ps;

            check_reset_outputs();

            verify(env.sb.remaining() == 0,
                   "Reference queue not flushed");

            // Hold reset across both clock domains.

            fork

                repeat (4) @(posedge reset_vif.wr_clk);

                repeat (4) @(posedge reset_vif.rd_clk);

            join

            #5ps;

            check_reset_outputs();

            #1.251ns;

            reset_vif.arst_n = 1;

            wait (
                reset_vif.wr_ready === 1'b1 &&
                reset_vif.rd_ready === 1'b1
            );

            #5ps;

            settle();

        endtask

        task automatic drain_all();

            int attempts;

            attempts = 0;

            settle();

            while (env.sb.remaining() != 0 &&
                   attempts < 8) begin

                read_burst(32);

                settle();

                attempts++;

            end

            verify(env.sb.remaining() == 0,
                   "Final drain failed");

            verify(rvif.empty === 1'b1,
                   "Empty flag failed after drain");

        endtask

        task automatic recovery_test();

            longint unsigned old_reads;
            longint unsigned old_underflows;

            settle();

            verify(env.sb.remaining() == 0,
                   "Recovery requires empty queue");

            verify(rvif.empty === 1'b1,
                   "Empty flag missing after recovery");

            old_reads = env.sb.reads;

            old_underflows = env.sb.underflow_events;

            read_burst(1);

            settle();

            verify(env.sb.reads == old_reads,
                   "Stale pre-reset data accepted");

            verify(
                env.sb.underflow_events == old_underflows + 1,
                "Post-reset underflow missing"
            );

            write_burst(FIFO_DEPTH);

            settle();

            verify(env.sb.remaining() == FIFO_DEPTH,
                   "Fresh data fill failed");

            verify(wvif.full === 1'b1,
                   "Post-reset full flag failed");

            // Verify overflow after reset.

            begin

                longint unsigned old_overflows;

                old_overflows = env.sb.overflow_events;

                write_burst(1);

                settle();

                verify(
                    env.sb.overflow_events == old_overflows + 1,
                    "Post-reset overflow missing"
                );

            end

            read_burst(FIFO_DEPTH);

            settle();

            verify(env.sb.reads == old_reads + FIFO_DEPTH,
                   "Fresh data read failed");

            verify(env.sb.remaining() == 0,
                   "Recovery queue not empty");

            recovery_tests++;

        endtask

        task automatic active_reset(input int mode);

            case (mode)

                0: begin

                    wait(wvif.wr_en === 1'b1);

                    #0.251ns;

                    verify(wvif.wr_en === 1'b1,
                           "Write request not active");

                    directed_write_resets++;

                end

                1: begin

                    wait(rvif.rd_en === 1'b1);

                    #0.251ns;

                    verify(rvif.rd_en === 1'b1,
                           "Read request not active");

                    directed_read_resets++;

                end

                2: begin

                    wait(
                        wvif.wr_en === 1'b1 &&
                        rvif.rd_en === 1'b1
                    );

                    #0.251ns;

                    verify(
                        wvif.wr_en === 1'b1 &&
                        rvif.rd_en === 1'b1,
                        "Concurrent requests not active"
                    );

                    directed_concurrent_resets++;

                end

                default:
                    `uvm_fatal("U09","Invalid reset mode")

            endcase

            reset_now();

        endtask

        task run_phase(uvm_phase phase);

            fifo_write_random_seq wseq;
            fifo_read_random_seq rseq;

            int unsigned random_delay;

            phase.raise_objection(this);

            reset_levels = '0;

            // Initial reset release.

            #100ns;

            check_reset_outputs();

            #1.251ns;

            reset_vif.arst_n = 1;

            wait(
                reset_vif.wr_ready === 1'b1 &&
                reset_vif.rd_ready === 1'b1
            );

            settle();

            verify(wvif.full === 1'b0,
                   "Initial full flag invalid");

            verify(rvif.empty === 1'b1,
                   "Initial empty flag invalid");

            // TEST 1: Every occupancy level, twice.

            for (int iteration=0; iteration<2; iteration++) begin

                for (int level=0; level<=FIFO_DEPTH; level++) begin

                    write_burst(level);

                    settle();

                    verify(env.sb.remaining() == level,
                           "Pre-reset occupancy mismatch");

                    @(negedge reset_vif.wr_clk);

                    #0.251ns;

                    reset_now();

                    recovery_test();

                end

            end

            `uvm_info(
                "U09",
                "ASYNC_OCCUPANCY_RESET_SWEEP=PASS",
                UVM_LOW
            )

            // TEST 2: Active write reset.

            repeat (10) begin

                fork

                    write_burst(64);

                    active_reset(0);

                join

                drain_all();

                recovery_test();

            end

            // TEST 3: Active read reset.

            repeat (10) begin

                write_burst(FIFO_DEPTH);

                settle();

                fork

                    read_burst(64);

                    active_reset(1);

                join

                drain_all();

                recovery_test();

            end

            // TEST 4: Concurrent write/read reset.

            repeat (10) begin

                write_burst(8);

                settle();

                fork

                    write_burst(128);

                    read_burst(128);

                    active_reset(2);

                join

                drain_all();

                recovery_test();

            end

            `uvm_info(
                "U09",
                "ASYNC_DIRECTED_TRAFFIC_RESETS=PASS",
                UVM_LOW
            )

            // TEST 5: Randomized traffic and reset injection.

            wseq = fifo_write_random_seq::type_id::create(
                "random_write");

            rseq = fifo_read_random_seq::type_id::create(
                "random_read");

            wseq.num_items = 10000;
            rseq.num_items = 10000;

            fork

                begin

                    wseq.start(env.wseqr);

                    expected_write_items += wseq.completed;

                end

                begin

                    rseq.start(env.rseqr);

                    expected_read_items += rseq.completed;

                end

                begin

                    repeat (100) begin

                        random_delay = $urandom_range(10,40);

                        // Alternate reset reference domains.

                        if ($urandom_range(0,1)) begin

                            repeat (random_delay)
                                @(negedge reset_vif.wr_clk);

                        end
                        else begin

                            repeat (random_delay)
                                @(negedge reset_vif.rd_clk);

                        end

                        case ($urandom_range(0,2))

                            0: #0.251ns;

                            1: #0.751ns;

                            2: #1.251ns;

                        endcase

                        reset_now();

                    end

                end

            join

            verify(wseq.completed == 10000,
                   "Random write incomplete");

            verify(rseq.completed == 10000,
                   "Random read incomplete");

            drain_all();

            recovery_test();

            settle();

            // TEST 6: Final qualification gates.

            verify(reset_events == 164,
                   "Reset event count mismatch");

            verify(env.sb.reset_events == reset_events,
                   "Scoreboard reset event mismatch");

            verify(env.sb.recovery_events == reset_events,
                   "Scoreboard recovery count mismatch");

            verify(&reset_levels,
                   "Reset occupancy coverage incomplete");

            verify(&env.sb.reset_occupancy_seen,
                   "Scoreboard reset coverage incomplete");

            verify(recovery_tests == 65,
                   "Recovery test count mismatch");

            verify(directed_write_resets == 10,
                   "Directed write reset coverage");

            verify(directed_read_resets == 10,
                   "Directed read reset coverage");

            verify(directed_concurrent_resets == 10,
                   "Concurrent reset coverage");

            verify(
                env.wdrv.fetched_items == expected_write_items,
                "Write sequence accounting mismatch"
            );

            verify(
                env.rdrv.fetched_items == expected_read_items,
                "Read sequence accounting mismatch"
            );

            verify(
                env.wdrv.fetched_items ==
                env.wdrv.completed_items +
                env.wdrv.cancelled_items,
                "Write cancellation accounting mismatch"
            );

            verify(
                env.rdrv.fetched_items ==
                env.rdrv.completed_items +
                env.rdrv.cancelled_items,
                "Read cancellation accounting mismatch"
            );

            verify(
                env.wdrv.items_completed ==
                env.wdrv.fetched_items,
                "Write handshake accounting mismatch"
            );

            verify(
                env.rdrv.items_completed ==
                env.rdrv.fetched_items,
                "Read handshake accounting mismatch"
            );

            verify(env.wdrv.active_cancellations > 0,
                   "Write active cancellation missing");

            verify(env.rdrv.active_cancellations > 0,
                   "Read active cancellation missing");

            verify(
                env.wdrv.idle_cancellations +
                env.rdrv.idle_cancellations > 0,
                "Idle cancellation coverage missing"
            );

            verify(
                env.sb.writes ==
                env.sb.reads +
                env.sb.reset_discarded +
                env.sb.remaining(),
                "FIFO reset data accounting mismatch"
            );

            verify(env.sb.reads == env.sb.comparisons,
                   "Read comparison mismatch");

            verify(env.sb.reset_discarded > 0,
                   "No discarded data exercised");

            verify(env.sb.remaining() == 0,
                   "Final queue not empty");

            verify(env.sb.mismatches == 0,
                   "Scoreboard mismatch");

            verify(
                env.sb.pending_w == null &&
                env.sb.pending_r == null,
                "Pending monitor observations"
            );

            $display("U09_ASYNC_RESET_INJECTIONS=%0d",
                     reset_events);

            $display("U09_ASYNC_RECOVERY_TESTS=%0d",
                     recovery_tests);

            $display("U09_ASYNC_RESET_OCCUPANCY=%0d/17",
                     $countones(reset_levels));

            $display("U09_ASYNC_RANDOM_RESETS=100");

            $display("U09_ASYNC_RANDOM_ITEMS=20000");

            $display("U09_ASYNC_DIRECTED_TRAFFIC_RESETS=30");

            $display("U09_ASYNC_WRITE_FETCHED=%0d",
                     env.wdrv.fetched_items);

            $display("U09_ASYNC_READ_FETCHED=%0d",
                     env.rdrv.fetched_items);

            $display("U09_ASYNC_WRITE_COMPLETED=%0d",
                     env.wdrv.completed_items);

            $display("U09_ASYNC_READ_COMPLETED=%0d",
                     env.rdrv.completed_items);

            $display("U09_ASYNC_WRITE_CANCELLED=%0d",
                     env.wdrv.cancelled_items);

            $display("U09_ASYNC_READ_CANCELLED=%0d",
                     env.rdrv.cancelled_items);

            $display("U09_ASYNC_WRITE_ACTIVE_CANCEL=%0d",
                     env.wdrv.active_cancellations);

            $display("U09_ASYNC_READ_ACTIVE_CANCEL=%0d",
                     env.rdrv.active_cancellations);

            $display("U09_ASYNC_WRITE_IDLE_CANCEL=%0d",
                     env.wdrv.idle_cancellations);

            $display("U09_ASYNC_READ_IDLE_CANCEL=%0d",
                     env.rdrv.idle_cancellations);

            $display("U09_ASYNC_SCOREBOARD_CHECKS=%0d",
                     env.sb.checks);

            $display("U09_ASYNC_ACCEPTED_WRITES=%0d",
                     env.sb.writes);

            $display("U09_ASYNC_ACCEPTED_READS=%0d",
                     env.sb.reads);

            $display("U09_ASYNC_DISCARDED_WORDS=%0d",
                     env.sb.reset_discarded);

            $display("U09_ASYNC_DATA_COMPARISONS=%0d",
                     env.sb.comparisons);

            $display("U09_ASYNC_OVERFLOW_EVENTS=%0d",
                     env.sb.overflow_events);

            $display("U09_ASYNC_UNDERFLOW_EVENTS=%0d",
                     env.sb.underflow_events);

            $display("U09_ASYNC_GUARD_CHECKS=%0d",
                     guard_checks);

            $display("U09_ASYNC_FINAL_QUEUE=%0d",
                     env.sb.remaining());

            $display("U09_ASYNC_MISMATCHES=%0d",
                     env.sb.mismatches);

            $display("U09_ASYNC_DRIVER_ACCOUNTING=PASS");
            $display("U09_ASYNC_DATA_ACCOUNTING=PASS");
            $display("U09_ASYNC_STALE_DATA_CHECK=PASS");
            $display("U09_ASYNC_READY_RECOVERY=PASS");
            $display("U09_ASYNC_SEED_RESULT=PASS");

            phase.drop_objection(this);

        endtask

    endclass

endpackage
