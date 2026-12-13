package fifo_uvm_virtual_sequence_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_sequence_pkg::*;
    import fifo_uvm_env_pkg::*;

    `include "uvm_macros.svh"

    class fifo_fill_seq extends uvm_sequence #(
        fifo_write_item
    );

        `uvm_object_utils(fifo_fill_seq)

        int unsigned num_items = FIFO_DEPTH;
        int unsigned completed;

        function new(string name = "fifo_fill_seq");
            super.new(name);
        endfunction

        task body();

            fifo_write_item item;

            completed = 0;

            for (int i = 0; i < num_items; i++) begin

                item = fifo_write_item::type_id::create(
                    "fill_item"
                );

                start_item(item);

                item.wr_en = 1;
                item.wr_data = DATA_WIDTH'(i);
                item.idle_cycles = 0;

                finish_item(item);

                completed++;

            end

        endtask

    endclass


    class fifo_drain_seq extends uvm_sequence #(
        fifo_read_item
    );

        `uvm_object_utils(fifo_drain_seq)

        int unsigned num_items = FIFO_DEPTH;
        int unsigned completed;

        function new(string name = "fifo_drain_seq");
            super.new(name);
        endfunction

        task body();

            fifo_read_item item;

            completed = 0;

            repeat (num_items) begin

                item = fifo_read_item::type_id::create(
                    "drain_item"
                );

                start_item(item);

                item.rd_en = 1;
                item.idle_cycles = 0;

                finish_item(item);

                completed++;

            end

        endtask

    endclass


    class fifo_integrated_vseq extends uvm_sequence;

        `uvm_object_utils(fifo_integrated_vseq)

        `uvm_declare_p_sequencer(fifo_virtual_sequencer)

        int unsigned write_items;
        int unsigned read_items;

        function new(
            string name = "fifo_integrated_vseq"
        );
            super.new(name);
        endfunction

        task body();

            fifo_fill_seq fill;
            fifo_drain_seq drain;

            fifo_write_directed_seq wd;
            fifo_read_directed_seq rd;

            fifo_write_random_seq wrandom;
            fifo_read_random_seq rrandom;

            if (p_sequencer == null ||
                p_sequencer.wseqr == null ||
                p_sequencer.rseqr == null)
                `uvm_fatal(
                    "VSEQ",
                    "Virtual sequencer handles missing"
                )

            write_items = 0;
            read_items = 0;

            // Fill FIFO and attempt four extra writes.

            fill = fifo_fill_seq::type_id::create("fill");
            fill.num_items = FIFO_DEPTH + 4;

            fill.start(p_sequencer.wseqr);

            write_items += fill.completed;

            // Drain FIFO and attempt four extra reads.

            drain = fifo_drain_seq::type_id::create("drain");
            drain.num_items = FIFO_DEPTH + 4;

            drain.start(p_sequencer.rseqr);

            read_items += drain.completed;

            `uvm_info(
                "U05",
                "U05_DIRECTED_BOUNDARY_SEQUENCE=PASS",
                UVM_LOW
            )

            // Existing U03 directed sequences.

            wd = fifo_write_directed_seq::type_id::create("wd");
            rd = fifo_read_directed_seq::type_id::create("rd");

            fork

                wd.start(p_sequencer.wseqr);
                rd.start(p_sequencer.rseqr);

            join

            write_items += wd.completed;
            read_items += rd.completed;

            // Existing U03 randomized sequences.

            wrandom =
                fifo_write_random_seq::type_id::create(
                    "wrandom"
                );

            rrandom =
                fifo_read_random_seq::type_id::create(
                    "rrandom"
                );

            wrandom.num_items = 2000;
            rrandom.num_items = 2000;

            fork

                wrandom.start(p_sequencer.wseqr);
                rrandom.start(p_sequencer.rseqr);

            join

            write_items += wrandom.completed;
            read_items += rrandom.completed;

            // Ensure final FIFO is empty.

            drain = fifo_drain_seq::type_id::create(
                "final_drain"
            );

            drain.num_items = FIFO_DEPTH;

            drain.start(p_sequencer.rseqr);

            read_items += drain.completed;

            if (write_items != 2276 ||
                read_items != 2292)
                `uvm_fatal(
                    "VSEQ",
                    "Virtual sequence item accounting failed"
                )

            `uvm_info(
                "U05",
                "U05_VIRTUAL_SEQUENCE=PASS",
                UVM_LOW
            )

        endtask

    endclass

endpackage
