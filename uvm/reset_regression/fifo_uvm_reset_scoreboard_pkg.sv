package fifo_uvm_reset_scoreboard_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_scoreboard_pkg::*;
    import fifo_uvm_async_regression_pkg::*;

    `include "uvm_macros.svh"

    class fifo_reset_async_scoreboard
        extends fifo_async_scoreboard;

        `uvm_component_utils(fifo_reset_async_scoreboard)

        virtual fifo_reset_if reset_vif;

        longint unsigned reset_events;
        longint unsigned reset_discarded;
        longint unsigned reset_accounting_checks;
        longint unsigned recovery_events;
        longint unsigned reset_guard_checks;

        int unsigned reset_epoch;

        bit [FIFO_DEPTH:0] reset_occupancy_seen;

        function new(
            string name,
            uvm_component parent
        );

            super.new(name,parent);

            reset_occupancy_seen = '0;

        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            if (!uvm_config_db#(
                virtual fifo_reset_if
            )::get(
                this,
                "",
                "reset_vif",
                reset_vif
            ))
                `uvm_fatal(
                    "RESET_SB",
                    "Reset interface missing"
                )

        endfunction

        function void check_accounting();

            reset_accounting_checks++;

            verify(
                writes ==
                reads +
                reset_discarded +
                model_queue.size(),

                $sformatf(
                    "Reset accounting mismatch W=%0d R=%0d D=%0d Q=%0d",
                    writes,
                    reads,
                    reset_discarded,
                    model_queue.size()
                )
            );

        endfunction

        function void flush_reset_queue();

            int unsigned discarded_now;

            verify(
                pending_w == null &&
                pending_r == null,

                "Reset collided with pending monitor observations"
            );

            discarded_now = model_queue.size();

            verify(
                discarded_now <= FIFO_DEPTH,
                "Invalid reset occupancy"
            );

            reset_occupancy_seen[discarded_now] = 1;

            reset_discarded += discarded_now;

            model_queue.delete();

            reset_events++;
            reset_epoch++;

            verify(
                model_queue.size() == 0,
                "Reference queue not empty after reset"
            );

            check_accounting();

            `uvm_info(
                "RESET_SB",
                $sformatf(
                    "RESET_EPOCH=%0d DISCARDED=%0d TOTAL_DISCARDED=%0d",
                    reset_epoch,
                    discarded_now,
                    reset_discarded
                ),
                UVM_LOW
            )

        endfunction

        task watch_reset();

            forever begin

                @(negedge reset_vif.arst_n);

                flush_reset_queue();

                #2ps;

                reset_guard_checks++;

                verify(
                    reset_vif.wr_ready === 1'b0,
                    "Write ready remained high during reset"
                );

                verify(
                    reset_vif.rd_ready === 1'b0,
                    "Read ready remained high during reset"
                );

                wait (
                    reset_vif.arst_n === 1'b1
                );

                wait (
                    reset_vif.wr_ready === 1'b1 &&
                    reset_vif.rd_ready === 1'b1
                );

                recovery_events++;

                check_accounting();

                `uvm_info(
                    "RESET_SB",
                    $sformatf(
                        "RESET_RECOVERY_EPOCH=%0d",
                        reset_epoch
                    ),
                    UVM_LOW
                )

            end

        endtask

        task run_phase(uvm_phase phase);

            fork

                super.run_phase(phase);

                watch_reset();

            join

        endtask

        function void check_phase(uvm_phase phase);

            super.check_phase(phase);

            check_accounting();

            verify(
                pending_w == null &&
                pending_r == null,

                "Pending monitor observations at test completion"
            );

            verify(
                model_queue.size() == 0,
                "Final reference queue not empty"
            );

            verify(
                reset_events == recovery_events,
                "Reset and recovery event mismatch"
            );

            verify(
                reads == comparisons,
                "Read comparison accounting mismatch"
            );

        endfunction

        function void report_phase(uvm_phase phase);

            super.report_phase(phase);

            `uvm_info(
                "RESET_SB",
                $sformatf(
                    "U09_ASYNC_RESET_EVENTS=%0d",
                    reset_events
                ),
                UVM_LOW
            )

            `uvm_info(
                "RESET_SB",
                $sformatf(
                    "U09_ASYNC_RECOVERY_EVENTS=%0d",
                    recovery_events
                ),
                UVM_LOW
            )

            `uvm_info(
                "RESET_SB",
                $sformatf(
                    "U09_ASYNC_RESET_DISCARDED=%0d",
                    reset_discarded
                ),
                UVM_LOW
            )

            `uvm_info(
                "RESET_SB",
                $sformatf(
                    "U09_ASYNC_RESET_LEVELS=%0d/17",
                    $countones(reset_occupancy_seen)
                ),
                UVM_LOW
            )

            `uvm_info(
                "RESET_SB",
                $sformatf(
                    "U09_ASYNC_ACCOUNTING_CHECKS=%0d",
                    reset_accounting_checks
                ),
                UVM_LOW
            )

            `uvm_info(
                "RESET_SB",
                $sformatf(
                    "U09_ASYNC_RESET_GUARD_CHECKS=%0d",
                    reset_guard_checks
                ),
                UVM_LOW
            )

        endfunction

    endclass


    class fifo_reset_sync_scoreboard
        extends fifo_sync_scoreboard;

        `uvm_component_utils(fifo_reset_sync_scoreboard)

        function new(
            string name,
            uvm_component parent
        );

            super.new(name,parent);

        endfunction

        function void check_phase(uvm_phase phase);

            super.check_phase(phase);

            if (writes !=
                reads +
                reset_discarded +
                model_queue.size())

                `uvm_fatal(
                    "SYNC_RESET_SB",
                    "Reset data accounting mismatch"
                )

            if (model_queue.size() != 0)

                `uvm_fatal(
                    "SYNC_RESET_SB",
                    "Final queue not empty"
                )

            if (mismatches != 0)

                `uvm_fatal(
                    "SYNC_RESET_SB",
                    "Scoreboard mismatch"
                )

            if (pending_write != null ||
                pending_read != null)

                `uvm_fatal(
                    "SYNC_RESET_SB",
                    "Unpaired monitor observations"
                )

        endfunction

        function void report_phase(uvm_phase phase);

            super.report_phase(phase);

            `uvm_info(
                "SYNC_RESET_SB",
                $sformatf(
                    "U09_SYNC_RESET_CYCLES=%0d",
                    reset_cycles
                ),
                UVM_LOW
            )

            `uvm_info(
                "SYNC_RESET_SB",
                $sformatf(
                    "U09_SYNC_RESET_DISCARDED=%0d",
                    reset_discarded
                ),
                UVM_LOW
            )

        endfunction

    endclass

endpackage
