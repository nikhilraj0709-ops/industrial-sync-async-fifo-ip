package fifo_uvm_sync_reset_test_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_driver_pkg::*;
    import fifo_uvm_scoreboard_pkg::*;
    import fifo_uvm_sequence_pkg::*;
    import fifo_uvm_virtual_sequence_pkg::*;
    import fifo_uvm_env_pkg::*;
    import fifo_uvm_reset_driver_pkg::*;
    import fifo_uvm_reset_scoreboard_pkg::*;

    `include "uvm_macros.svh"

    class fifo_u09_sync_test extends uvm_test;

        `uvm_component_utils(fifo_u09_sync_test)

        fifo_sync_env env;

        fifo_reset_write_driver wdrv;
        fifo_reset_read_driver rdrv;

        fifo_reset_sync_scoreboard sb;

        virtual fifo_reset_if reset_vif;

        int unsigned reset_events;
        int unsigned traffic_resets;
        int unsigned fresh_recovery_tests;

        int unsigned write_reset_events;
        int unsigned read_reset_events;
        int unsigned concurrent_reset_events;

        longint unsigned expected_write_items;
        longint unsigned expected_read_items;

        bit [FIFO_DEPTH:0] reset_levels;

        function new(string name,uvm_component parent);
            super.new(name,parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            fifo_write_driver::type_id::set_type_override(
                fifo_reset_write_driver::get_type()
            );

            fifo_read_driver::type_id::set_type_override(
                fifo_reset_read_driver::get_type()
            );

            fifo_sync_scoreboard::type_id::set_type_override(
                fifo_reset_sync_scoreboard::get_type()
            );

            env = fifo_sync_env::type_id::create("env",this);

            if (!uvm_config_db#(
                virtual fifo_reset_if
            )::get(this,"","reset_vif",reset_vif))

                `uvm_fatal("U09","Reset interface missing")

        endfunction

        task automatic verify(
            input bit condition,
            input string message
        );

            if (!condition)
                `uvm_fatal("U09_SYNC",message)

        endtask

        task automatic settle();

            repeat (4) @(posedge reset_vif.wr_clk);
            #5ps;

        endtask

        task automatic write_burst(input int count);

            fifo_fill_seq seq;

            if (count == 0)
                return;

            seq = fifo_fill_seq::type_id::create("fill_seq");

            seq.num_items = count;

            seq.start(env.wa.seqr);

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

            seq.start(env.ra.seqr);

            verify(seq.completed == count,
                   "Read sequence incomplete");

            expected_read_items += count;

        endtask

        task automatic reset_now();

            // Reset is injected away from the monitor
            // post-NBA sampling window.

            reset_levels[sb.remaining()] = 1'b1;

            if (env.wif.wr_en && env.rif.rd_en)
                concurrent_reset_events++;

            else if (env.wif.wr_en)
                write_reset_events++;

            else if (env.rif.rd_en)
                read_reset_events++;

            reset_vif.arst_n = 0;

            reset_events++;

            repeat (3) @(posedge reset_vif.wr_clk);

            #5ps;

            verify(sb.remaining() == 0,
                   "Queue not flushed during reset");

            verify(env.rif.empty === 1'b1,
                   "FIFO not empty during reset");

            verify(env.wif.full === 1'b0,
                   "FIFO full during reset");

            verify(env.rif.rd_valid === 1'b0,
                   "Unexpected read valid during reset");

            @(negedge reset_vif.wr_clk);

            #1ns;

            reset_vif.arst_n = 1;

            settle();

        endtask

        task automatic recovery_test();

            longint unsigned old_reads;

            settle();

            verify(sb.remaining() == 0,
                   "Recovery test requires empty FIFO");

            old_reads = sb.reads;

            // Empty read must not expose discarded data.

            read_burst(1);

            settle();

            verify(sb.reads == old_reads,
                   "Stale pre-reset data was accepted");

            // Verify fresh data after reset.

            write_burst(8);

            settle();

            verify(sb.remaining() == 8,
                   "Fresh write recovery failed");

            read_burst(8);

            settle();

            verify(sb.reads == old_reads + 8,
                   "Fresh read recovery failed");

            verify(sb.remaining() == 0,
                   "Recovery queue not empty");

            fresh_recovery_tests++;

        endtask

        task automatic active_reset(
            input int mode
        );

            // mode 0: write request
            // mode 1: read request
            // mode 2: simultaneous requests

            if (mode == 0)
                wait(env.wif.wr_en === 1'b1);

            else if (mode == 1)
                wait(env.rif.rd_en === 1'b1);

            else
                wait(
                    env.wif.wr_en === 1'b1 &&
                    env.rif.rd_en === 1'b1
                );

            #1ns;

            traffic_resets++;

            reset_now();

        endtask

        task run_phase(uvm_phase phase);

            fifo_write_random_seq wseq;
            fifo_read_random_seq rseq;

            int unsigned random_delay;

            phase.raise_objection(this);

            verify($cast(wdrv,env.wa.drv),
                   "Reset write driver override failed");

            verify($cast(rdrv,env.ra.drv),
                   "Reset read driver override failed");

            verify($cast(sb,env.sb),
                   "Reset scoreboard override failed");

            reset_levels = '0;

            repeat (5) @(negedge reset_vif.wr_clk);

            #1ns;

            reset_vif.arst_n = 1;

            settle();

            // TEST 1: Reset at all 17 occupancy levels.
            // Each occupancy level is exercised twice.

            for (int iteration=0; iteration<2; iteration++) begin

                for (int level=0; level<=FIFO_DEPTH; level++) begin

                    write_burst(level);

                    settle();

                    verify(sb.remaining() == level,
                           "Incorrect pre-reset occupancy");

                    @(negedge reset_vif.wr_clk);
                    #1ns;

                    reset_now();

                    recovery_test();

                end

            end

            `uvm_info("U09","OCCUPANCY_RESET_SWEEP=PASS",UVM_LOW)

            // TEST 2: Reset during active write requests.

            repeat (10) begin

                fork

                    write_burst(32);

                    active_reset(0);

                join

                read_burst(32);

                settle();

                recovery_test();

            end

            `uvm_info("U09","ACTIVE_WRITE_RESET=PASS",UVM_LOW)

            // TEST 3: Reset during active read requests.

            repeat (10) begin

                write_burst(16);

                settle();

                fork

                    read_burst(32);

                    active_reset(1);

                join

                settle();

                recovery_test();

            end

            `uvm_info("U09","ACTIVE_READ_RESET=PASS",UVM_LOW)

            // TEST 4: Reset during concurrent requests.

            repeat (10) begin

                write_burst(8);

                settle();

                fork

                    write_burst(64);

                    read_burst(64);

                    active_reset(2);

                join

                read_burst(32);

                settle();

                recovery_test();

            end

            `uvm_info("U09","CONCURRENT_RESET=PASS",UVM_LOW)

            // TEST 5: Random traffic with repeated reset injection.

            wseq = fifo_write_random_seq::type_id::create(
                "random_write"
            );

            rseq = fifo_read_random_seq::type_id::create(
                "random_read"
            );

            wseq.num_items = 10000;
            rseq.num_items = 10000;

            fork

                begin

                    wseq.start(env.wa.seqr);

                    expected_write_items += wseq.completed;

                end

                begin

                    rseq.start(env.ra.seqr);

                    expected_read_items += rseq.completed;

                end

                begin

                    repeat (100) begin

                        random_delay = $urandom_range(20,80);

                        repeat (random_delay)
                            @(negedge reset_vif.wr_clk);

                        #1ns;

                        reset_now();

                    end

                end

            join

            verify(wseq.completed == 10000,
                   "Random write sequence incomplete");

            verify(rseq.completed == 10000,
                   "Random read sequence incomplete");

            read_burst(32);

            settle();

            recovery_test();

            // TEST 6: Final accounting.

            verify(reset_events == 164,
                   "Reset event count mismatch");

            verify(traffic_resets == 30,
                   "Directed traffic reset count mismatch");

            verify(write_reset_events >= 10,
                   "Write reset coverage incomplete");

            verify(read_reset_events >= 10,
                   "Read reset coverage incomplete");

            verify(concurrent_reset_events >= 10,
                   "Concurrent reset coverage incomplete");

            verify(&reset_levels,
                   "Reset occupancy coverage incomplete");

            verify(fresh_recovery_tests == 65,
                   "Fresh recovery test count mismatch");

            verify(wdrv.fetched_items == expected_write_items,
                   "Write fetched item accounting");

            verify(rdrv.fetched_items == expected_read_items,
                   "Read fetched item accounting");

            verify(
                wdrv.fetched_items ==
                wdrv.completed_items +
                wdrv.cancelled_items,

                "Write cancellation accounting"
            );

            verify(
                rdrv.fetched_items ==
                rdrv.completed_items +
                rdrv.cancelled_items,

                "Read cancellation accounting"
            );

            verify(
                wdrv.items_completed == wdrv.fetched_items,
                "Write item_done accounting"
            );

            verify(
                rdrv.items_completed == rdrv.fetched_items,
                "Read item_done accounting"
            );

            verify(wdrv.active_cancellations > 0,
                   "Write active cancellation not exercised");

            verify(rdrv.active_cancellations > 0,
                   "Read active cancellation not exercised");

            verify(
                wdrv.idle_cancellations +
                rdrv.idle_cancellations > 0,

                "Idle cancellation not exercised"
            );

            verify(
                sb.writes ==
                sb.reads +
                sb.reset_discarded +
                sb.remaining(),

                "Final FIFO data accounting mismatch"
            );

            verify(sb.mismatches == 0,
                   "Scoreboard mismatches");

            verify(sb.remaining() == 0,
                   "Final queue not empty");

            verify(sb.reads == sb.data_comparisons,
                   "Data comparison accounting");

            $display("U09_SYNC_RESET_EVENTS=%0d",reset_events);

            $display("U09_SYNC_TRAFFIC_RESETS=%0d",traffic_resets);

            $display("U09_SYNC_RANDOM_RESETS=100");

            $display("U09_SYNC_RANDOM_ITEMS=20000");

            $display("U09_SYNC_RESET_LEVELS=%0d/17",
                     $countones(reset_levels));

            $display("U09_SYNC_RECOVERY_TESTS=%0d",
                     fresh_recovery_tests);

            $display("U09_SYNC_WRITE_RESET_EVENTS=%0d",
                     write_reset_events);

            $display("U09_SYNC_READ_RESET_EVENTS=%0d",
                     read_reset_events);

            $display("U09_SYNC_CONCURRENT_RESET_EVENTS=%0d",
                     concurrent_reset_events);

            $display("U09_SYNC_WRITE_FETCHED=%0d",
                     wdrv.fetched_items);

            $display("U09_SYNC_READ_FETCHED=%0d",
                     rdrv.fetched_items);

            $display("U09_SYNC_WRITE_COMPLETED=%0d",
                     wdrv.completed_items);

            $display("U09_SYNC_READ_COMPLETED=%0d",
                     rdrv.completed_items);

            $display("U09_SYNC_WRITE_CANCELLED=%0d",
                     wdrv.cancelled_items);

            $display("U09_SYNC_READ_CANCELLED=%0d",
                     rdrv.cancelled_items);

            $display("U09_SYNC_WRITE_ACTIVE_CANCEL=%0d",
                     wdrv.active_cancellations);

            $display("U09_SYNC_READ_ACTIVE_CANCEL=%0d",
                     rdrv.active_cancellations);

            $display("U09_SYNC_WRITE_IDLE_CANCEL=%0d",
                     wdrv.idle_cancellations);

            $display("U09_SYNC_READ_IDLE_CANCEL=%0d",
                     rdrv.idle_cancellations);

            $display("U09_SYNC_SCOREBOARD_CHECKS=%0d",
                     sb.checks);

            $display("U09_SYNC_ACCEPTED_WRITES=%0d",
                     sb.writes);

            $display("U09_SYNC_ACCEPTED_READS=%0d",
                     sb.reads);

            $display("U09_SYNC_DISCARDED_WORDS=%0d",
                     sb.reset_discarded);

            $display("U09_SYNC_DATA_COMPARISONS=%0d",
                     sb.data_comparisons);

            $display("U09_SYNC_OVERFLOW_EVENTS=%0d",
                     sb.overflow_events);

            $display("U09_SYNC_UNDERFLOW_EVENTS=%0d",
                     sb.underflow_events);

            $display("U09_SYNC_FINAL_QUEUE=%0d",
                     sb.remaining());

            $display("U09_SYNC_MISMATCHES=%0d",
                     sb.mismatches);

            $display("U09_SYNC_DRIVER_ACCOUNTING=PASS");
            $display("U09_SYNC_DATA_ACCOUNTING=PASS");
            $display("U09_SYNC_STALE_DATA_CHECK=PASS");
            $display("U09_SYNC_RESET_RECOVERY=PASS");
            $display("U09_SYNC_SEED_RESULT=PASS");

            phase.drop_objection(this);

        endtask

    endclass

endpackage
