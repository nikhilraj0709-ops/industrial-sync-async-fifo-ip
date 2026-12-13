package fifo_uvm_reset_driver_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_driver_pkg::*;

    `include "uvm_macros.svh"

    class fifo_reset_write_driver extends fifo_write_driver;

        `uvm_component_utils(fifo_reset_write_driver)

        longint unsigned fetched_items;
        longint unsigned completed_items;
        longint unsigned cancelled_items;
        longint unsigned reset_wait_cycles;
        longint unsigned active_cancellations;
        longint unsigned idle_cancellations;

        function new(string name, uvm_component parent);
            super.new(name,parent);
        endfunction

        task run_phase(uvm_phase phase);

            fifo_write_item item;
            bit cancelled;

            vif.wr_en = 0;
            vif.wr_data = '0;

            forever begin

                @(negedge vif.clk);

                vif.wr_en = 0;

                if (vif.rst_n !== 1'b1 ||
                    vif.ready !== 1'b1) begin

                    reset_wait_cycles++;
                    continue;

                end

                item = null;
                seq_item_port.try_next_item(item);

                if (item == null)
                    continue;

                fetched_items++;
                cancelled = 0;

                repeat (item.idle_cycles) begin

                    @(posedge vif.clk);

                    if (vif.rst_n !== 1'b1 ||
                        vif.ready !== 1'b1) begin

                        cancelled = 1;
                        break;

                    end

                    idle_cycles_driven++;

                    @(negedge vif.clk);

                    if (vif.rst_n !== 1'b1 ||
                        vif.ready !== 1'b1) begin

                        cancelled = 1;
                        break;

                    end

                end

                if (cancelled ||
                    vif.rst_n !== 1'b1 ||
                    vif.ready !== 1'b1) begin

                    cancelled_items++;
                    idle_cancellations++;
                    items_completed++;

                    vif.wr_en = 0;
                    seq_item_port.item_done();

                    continue;

                end

                vif.wr_en = item.wr_en;
                vif.wr_data = item.wr_data;

                @(posedge vif.clk);

                if (vif.rst_n !== 1'b1 ||
                    vif.ready !== 1'b1) begin

                    cancelled_items++;
                    active_cancellations++;

                end
                else begin

                    if (vif.wr_en !== item.wr_en ||
                        vif.wr_data !== item.wr_data)
                        `uvm_fatal(
                            "RESET_WR",
                            "Write drive mismatch"
                        )

                    completed_items++;
                    signal_checks++;

                    if (item.wr_en)
                        enabled_requests++;
                    else
                        disabled_requests++;

                end

                #2ps;

                vif.wr_en = 0;

                items_completed++;
                seq_item_port.item_done();

            end

        endtask

    endclass


    class fifo_reset_read_driver extends fifo_read_driver;

        `uvm_component_utils(fifo_reset_read_driver)

        longint unsigned fetched_items;
        longint unsigned completed_items;
        longint unsigned cancelled_items;
        longint unsigned reset_wait_cycles;
        longint unsigned active_cancellations;
        longint unsigned idle_cancellations;

        function new(string name, uvm_component parent);
            super.new(name,parent);
        endfunction

        task run_phase(uvm_phase phase);

            fifo_read_item item;
            bit cancelled;

            vif.rd_en = 0;

            forever begin

                @(negedge vif.clk);

                vif.rd_en = 0;

                if (vif.rst_n !== 1'b1 ||
                    vif.ready !== 1'b1) begin

                    reset_wait_cycles++;
                    continue;

                end

                item = null;
                seq_item_port.try_next_item(item);

                if (item == null)
                    continue;

                fetched_items++;
                cancelled = 0;

                repeat (item.idle_cycles) begin

                    @(posedge vif.clk);

                    if (vif.rst_n !== 1'b1 ||
                        vif.ready !== 1'b1) begin

                        cancelled = 1;
                        break;

                    end

                    idle_cycles_driven++;

                    @(negedge vif.clk);

                    if (vif.rst_n !== 1'b1 ||
                        vif.ready !== 1'b1) begin

                        cancelled = 1;
                        break;

                    end

                end

                if (cancelled ||
                    vif.rst_n !== 1'b1 ||
                    vif.ready !== 1'b1) begin

                    cancelled_items++;
                    idle_cancellations++;
                    items_completed++;

                    vif.rd_en = 0;
                    seq_item_port.item_done();

                    continue;

                end

                vif.rd_en = item.rd_en;

                @(posedge vif.clk);

                if (vif.rst_n !== 1'b1 ||
                    vif.ready !== 1'b1) begin

                    cancelled_items++;
                    active_cancellations++;

                end
                else begin

                    if (vif.rd_en !== item.rd_en)
                        `uvm_fatal(
                            "RESET_RD",
                            "Read drive mismatch"
                        )

                    completed_items++;
                    signal_checks++;

                    if (item.rd_en)
                        enabled_requests++;
                    else
                        disabled_requests++;

                end

                #2ps;

                vif.rd_en = 0;

                items_completed++;
                seq_item_port.item_done();

            end

        endtask

    endclass

endpackage

