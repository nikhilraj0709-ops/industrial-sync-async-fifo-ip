package fifo_uvm_sync_regression_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_sequence_pkg::*;
    import fifo_uvm_env_pkg::*;
    import fifo_uvm_virtual_sequence_pkg::*;

    `include "uvm_macros.svh"

    class fifo_u06_vseq extends uvm_sequence;

        `uvm_object_utils(fifo_u06_vseq)

        `uvm_declare_p_sequencer(fifo_virtual_sequencer)

        int unsigned write_items;
        int unsigned read_items;

        function new(string name = "fifo_u06_vseq");
            super.new(name);
        endfunction

        task write_burst(int unsigned count);

            fifo_fill_seq seq;

            seq = fifo_fill_seq::type_id::create(
                "write_burst"
            );

            seq.num_items = count;

            seq.start(p_sequencer.wseqr);

            if (seq.completed != count)
                `uvm_fatal(
                    "U06_SEQ",
                    "Write burst accounting mismatch"
                )

            write_items += seq.completed;

        endtask

        task read_burst(int unsigned count);

            fifo_drain_seq seq;

            seq = fifo_drain_seq::type_id::create(
                "read_burst"
            );

            seq.num_items = count;

            seq.start(p_sequencer.rseqr);

            if (seq.completed != count)
                `uvm_fatal(
                    "U06_SEQ",
                    "Read burst accounting mismatch"
                )

            read_items += seq.completed;

        endtask

        task body();

            fifo_write_random_seq wrandom;
            fifo_read_random_seq rrandom;

            write_items = 0;
            read_items = 0;

            if (p_sequencer == null ||
                p_sequencer.wseqr == null ||
                p_sequencer.rseqr == null)
                `uvm_fatal(
                    "U06_SEQ",
                    "Virtual sequencer binding missing"
                )

            // Empty FIFO underflow.

            read_burst(8);

            // Fill FIFO and deliberately generate overflow.

            write_burst(FIFO_DEPTH + 8);

            // Sustained full-boundary replacement.
            // Both sides issue one request per clock.

            fork

                write_burst(1024);
                read_burst(1024);

            join

            // Drain and deliberately generate underflow.

            read_burst(FIFO_DEPTH + 8);

            // Repeated fill/drain cycles exercise pointer wrap.

            repeat (64) begin

                write_burst(FIFO_DEPTH);
                read_burst(FIFO_DEPTH);

            end

            `uvm_info(
                "U06",
                "U06_DIRECTED_BURST_SEQUENCE=PASS",
                UVM_LOW
            )

            // Random independent write/read sequences.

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

                wrandom.start(p_sequencer.wseqr);
                rrandom.start(p_sequencer.rseqr);

            join

            if (wrandom.completed != 10000 ||
                rrandom.completed != 10000)
                `uvm_fatal(
                    "U06_SEQ",
                    "Random sequence incomplete"
                )

            write_items += wrandom.completed;
            read_items += rrandom.completed;

            // Final complete drain.

            read_burst(FIFO_DEPTH);

            if (write_items != 12072 ||
                read_items != 12096)
                `uvm_fatal(
                    "U06_SEQ",
                    $sformatf(
                        "Item accounting failed W=%0d R=%0d",
                        write_items,
                        read_items
                    )
                )

            `uvm_info(
                "U06",
                "U06_RANDOM_SEQUENCE=PASS",
                UVM_LOW
            )

        endtask

    endclass

endpackage
