package fifo_uvm_fast_driver_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_driver_pkg::*;

    `include "uvm_macros.svh"

    class fifo_fast_write_driver extends fifo_write_driver;

        `uvm_component_utils(fifo_fast_write_driver)

        int unsigned consecutive_requests;
        int unsigned current_streak;
        int unsigned max_streak;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);

            fifo_write_item item;

            vif.wr_en = 0;
            vif.wr_data = '0;

            forever begin

                @(negedge vif.clk);

                vif.wr_en = 0;

                if (vif.rst_n !== 1'b1 ||
                    vif.ready !== 1'b1) begin

                    current_streak = 0;
                    continue;

                end

                item = null;

                seq_item_port.try_next_item(item);

                if (item == null) begin

                    current_streak = 0;
                    continue;

                end

                repeat (item.idle_cycles) begin

                    vif.wr_en = 0;
                    current_streak = 0;

                    @(posedge vif.clk);

                    if (vif.wr_en !== 1'b0)
                        `uvm_fatal(
                            "FAST_WR",
                            "Idle signal mismatch"
                        )

                    idle_cycles_driven++;

                    @(negedge vif.clk);

                end

                if (vif.rst_n !== 1'b1 ||
                    vif.ready !== 1'b1)
                    `uvm_fatal(
                        "FAST_WR",
                        "Unexpected reset during U06 item"
                    )

                vif.wr_en = item.wr_en;
                vif.wr_data = item.wr_data;

                @(posedge vif.clk);

                if (vif.wr_en !== item.wr_en ||
                    vif.wr_data !== item.wr_data)
                    `uvm_fatal(
                        "FAST_WR",
                        "Write signal mismatch"
                    )

                signal_checks++;

                if (item.wr_en) begin

                    enabled_requests++;

                    if (current_streak != 0)
                        consecutive_requests++;

                    current_streak++;

                    if (current_streak > max_streak)
                        max_streak = current_streak;

                end else begin

                    disabled_requests++;
                    current_streak = 0;

                end

                items_completed++;

                // Complete the item after the DUT sampling edge.
                // The next item can be driven at the next negedge.

                #2ps;

                seq_item_port.item_done();

            end

        endtask

    endclass


    class fifo_fast_read_driver extends fifo_read_driver;

        `uvm_component_utils(fifo_fast_read_driver)

        int unsigned consecutive_requests;
        int unsigned current_streak;
        int unsigned max_streak;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);

            fifo_read_item item;

            vif.rd_en = 0;

            forever begin

                @(negedge vif.clk);

                vif.rd_en = 0;

                if (vif.rst_n !== 1'b1 ||
                    vif.ready !== 1'b1) begin

                    current_streak = 0;
                    continue;

                end

                item = null;

                seq_item_port.try_next_item(item);

                if (item == null) begin

                    current_streak = 0;
                    continue;

                end

                repeat (item.idle_cycles) begin

                    vif.rd_en = 0;
                    current_streak = 0;

                    @(posedge vif.clk);

                    if (vif.rd_en !== 1'b0)
                        `uvm_fatal(
                            "FAST_RD",
                            "Idle signal mismatch"
                        )

                    idle_cycles_driven++;

                    @(negedge vif.clk);

                end

                if (vif.rst_n !== 1'b1 ||
                    vif.ready !== 1'b1)
                    `uvm_fatal(
                        "FAST_RD",
                        "Unexpected reset during U06 item"
                    )

                vif.rd_en = item.rd_en;

                @(posedge vif.clk);

                if (vif.rd_en !== item.rd_en)
                    `uvm_fatal(
                        "FAST_RD",
                        "Read signal mismatch"
                    )

                signal_checks++;

                if (item.rd_en) begin

                    enabled_requests++;

                    if (current_streak != 0)
                        consecutive_requests++;

                    current_streak++;

                    if (current_streak > max_streak)
                        max_streak = current_streak;

                end else begin

                    disabled_requests++;
                    current_streak = 0;

                end

                items_completed++;

                #2ps;

                seq_item_port.item_done();

            end

        endtask

    endclass

endpackage
