package fifo_uvm_driver_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;

    `include "uvm_macros.svh"

    class fifo_write_driver extends
        uvm_driver #(fifo_write_item);

        `uvm_component_utils(fifo_write_driver)

        virtual fifo_write_if #(DATA_WIDTH) vif;

        int unsigned items_completed;
        int unsigned enabled_requests;
        int unsigned disabled_requests;
        int unsigned idle_cycles_driven;
        int unsigned signal_checks;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            if (!uvm_config_db#(
                virtual fifo_write_if #(DATA_WIDTH)
            )::get(this, "", "vif", vif))
                `uvm_fatal(
                    "WRITE_DRV",
                    "Missing virtual interface"
                )

        endfunction

        task run_phase(uvm_phase phase);

            fifo_write_item item;

            forever begin

                seq_item_port.get_next_item(item);

                // Hold requests low while reset/not ready.
                @(negedge vif.clk);
                vif.wr_en = 0;
                vif.wr_data = 0;

                while (vif.rst_n !== 1'b1 ||
                       vif.ready !== 1'b1) begin

                    @(negedge vif.clk);

                    vif.wr_en = 0;
                    vif.wr_data = 0;

                end

                repeat (item.idle_cycles) begin

                    @(posedge vif.clk);

                    if (vif.wr_en !== 1'b0)
                        `uvm_fatal(
                            "WRITE_DRV",
                            "Unexpected idle request"
                        )

                    idle_cycles_driven++;

                    @(negedge vif.clk);

                end

                // Drive on falling edge.
                vif.wr_en = item.wr_en;
                vif.wr_data = item.wr_data;

                // Confirm stable request at sampling edge.
                @(posedge vif.clk);

                if (vif.wr_en !== item.wr_en ||
                    vif.wr_data !== item.wr_data)
                    `uvm_fatal(
                        "WRITE_DRV",
                        "Driven request mismatch"
                    )

                signal_checks++;

                if (item.wr_en)
                    enabled_requests++;
                else
                    disabled_requests++;

                // Deassert before the next sampling edge.
                @(negedge vif.clk);

                vif.wr_en = 0;

                items_completed++;

                seq_item_port.item_done();

            end

        endtask

    endclass

    class fifo_read_driver extends
        uvm_driver #(fifo_read_item);

        `uvm_component_utils(fifo_read_driver)

        virtual fifo_read_if #(DATA_WIDTH) vif;

        int unsigned items_completed;
        int unsigned enabled_requests;
        int unsigned disabled_requests;
        int unsigned idle_cycles_driven;
        int unsigned signal_checks;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            if (!uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::get(this, "", "vif", vif))
                `uvm_fatal(
                    "READ_DRV",
                    "Missing virtual interface"
                )

        endfunction

        task run_phase(uvm_phase phase);

            fifo_read_item item;

            forever begin

                seq_item_port.get_next_item(item);

                @(negedge vif.clk);
                vif.rd_en = 0;

                while (vif.rst_n !== 1'b1 ||
                       vif.ready !== 1'b1) begin

                    @(negedge vif.clk);

                    vif.rd_en = 0;

                end

                repeat (item.idle_cycles) begin

                    @(posedge vif.clk);

                    if (vif.rd_en !== 1'b0)
                        `uvm_fatal(
                            "READ_DRV",
                            "Unexpected idle request"
                        )

                    idle_cycles_driven++;

                    @(negedge vif.clk);

                end

                vif.rd_en = item.rd_en;

                @(posedge vif.clk);

                if (vif.rd_en !== item.rd_en)
                    `uvm_fatal(
                        "READ_DRV",
                        "Driven request mismatch"
                    )

                signal_checks++;

                if (item.rd_en)
                    enabled_requests++;
                else
                    disabled_requests++;

                @(negedge vif.clk);

                vif.rd_en = 0;

                items_completed++;

                seq_item_port.item_done();

            end

        endtask

    endclass

endpackage
