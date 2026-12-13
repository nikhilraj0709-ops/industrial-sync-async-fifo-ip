package fifo_uvm_sequence_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;

    `include "uvm_macros.svh"

    class fifo_write_directed_seq extends
        uvm_sequence #(fifo_write_item);

        `uvm_object_utils(fifo_write_directed_seq)

        int unsigned completed;

        function new(
            string name = "fifo_write_directed_seq"
        );
            super.new(name);
        endfunction

        task body();

            fifo_write_item item;

            completed = 0;

            for (int i = 0; i < 256; i++) begin

                item = fifo_write_item::type_id::create(
                    "directed_write_item"
                );

                start_item(item);

                item.wr_en = 1'b1;
                item.wr_data = DATA_WIDTH'(i);
                item.idle_cycles = 0;

                finish_item(item);

                completed++;

            end

        endtask

    endclass

    class fifo_read_directed_seq extends
        uvm_sequence #(fifo_read_item);

        `uvm_object_utils(fifo_read_directed_seq)

        int unsigned completed;

        function new(
            string name = "fifo_read_directed_seq"
        );
            super.new(name);
        endfunction

        task body();

            fifo_read_item item;

            completed = 0;

            repeat (256) begin

                item = fifo_read_item::type_id::create(
                    "directed_read_item"
                );

                start_item(item);

                item.rd_en = 1'b1;
                item.idle_cycles = 0;

                finish_item(item);

                completed++;

            end

        endtask

    endclass

    class fifo_write_random_seq extends
        uvm_sequence #(fifo_write_item);

        `uvm_object_utils(fifo_write_random_seq)

        int unsigned num_items = 1000;
        int unsigned completed;

        function new(
            string name = "fifo_write_random_seq"
        );
            super.new(name);
        endfunction

        task body();

            fifo_write_item item;

            completed = 0;

            repeat (num_items) begin

                item = fifo_write_item::type_id::create(
                    "random_write_item"
                );

                start_item(item);

                if (!item.randomize())
                    `uvm_fatal(
                        "WRITE_SEQ",
                        "Randomization failed"
                    )

                finish_item(item);

                completed++;

            end

        endtask

    endclass

    class fifo_read_random_seq extends
        uvm_sequence #(fifo_read_item);

        `uvm_object_utils(fifo_read_random_seq)

        int unsigned num_items = 1000;
        int unsigned completed;

        function new(
            string name = "fifo_read_random_seq"
        );
            super.new(name);
        endfunction

        task body();

            fifo_read_item item;

            completed = 0;

            repeat (num_items) begin

                item = fifo_read_item::type_id::create(
                    "random_read_item"
                );

                start_item(item);

                if (!item.randomize())
                    `uvm_fatal(
                        "READ_SEQ",
                        "Randomization failed"
                    )

                finish_item(item);

                completed++;

            end

        endtask

    endclass

endpackage
