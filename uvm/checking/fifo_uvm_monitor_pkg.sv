package fifo_uvm_monitor_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;

    `include "uvm_macros.svh"

    class fifo_write_monitor extends uvm_monitor;

        `uvm_component_utils(fifo_write_monitor)

        virtual fifo_write_if #(DATA_WIDTH) vif;

        uvm_analysis_port #(fifo_write_observation) ap;

        fifo_mode_e mode = FIFO_SYNC;

        int unsigned samples;
        int unsigned requests;
        int unsigned accepted_writes;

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
                `uvm_fatal("WRITE_MON", "Missing write interface")

            void'(uvm_config_db#(fifo_mode_e)::get(
                this, "", "mode", mode
            ));

        endfunction

        task run_phase(uvm_phase phase);

            fifo_write_observation tr;

            forever begin

                @(posedge vif.clk);

                tr = fifo_write_observation::type_id::create(
                    "write_observation"
                );

                // Capture pre-edge request and status.

                tr.sample_time = $time;
                tr.rst_n = vif.rst_n;
                tr.ready = vif.ready;
                tr.requested = vif.wr_en;
                tr.data = vif.wr_data;
                tr.full_before = vif.full;
                tr.peer_read_accept = vif.peer_read_accept;

                tr.accepted = 1'b0;

                if (tr.rst_n === 1'b1 &&
                    tr.ready === 1'b1 &&
                    tr.requested === 1'b1) begin

                    if (mode == FIFO_SYNC)
                        tr.accepted =
                            !tr.full_before ||
                            tr.peer_read_accept;
                    else
                        tr.accepted = !tr.full_before;

                end

                // Explicit positive delay avoids stale
                // XSim clocking-block post-NBA samples.

                #1ps;

                tr.overflow = vif.overflow;

                samples++;

                if (tr.requested === 1'b1)
                    requests++;

                if (tr.accepted === 1'b1)
                    accepted_writes++;

                ap.write(tr);

            end

        endtask

    endclass


    class fifo_read_monitor extends uvm_monitor;

        `uvm_component_utils(fifo_read_monitor)

        virtual fifo_read_if #(DATA_WIDTH) vif;

        uvm_analysis_port #(fifo_read_observation) ap;

        int unsigned samples;
        int unsigned requests;
        int unsigned accepted_reads;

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
                `uvm_fatal("READ_MON", "Missing read interface")

        endfunction

        task run_phase(uvm_phase phase);

            fifo_read_observation tr;

            forever begin

                @(posedge vif.clk);

                tr = fifo_read_observation::type_id::create(
                    "read_observation"
                );

                tr.sample_time = $time;
                tr.rst_n = vif.rst_n;
                tr.ready = vif.ready;
                tr.requested = vif.rd_en;
                tr.empty_before = vif.empty;

                tr.accepted = 1'b0;

                if (tr.rst_n === 1'b1 &&
                    tr.ready === 1'b1 &&
                    tr.requested === 1'b1)
                    tr.accepted = !tr.empty_before;

                #1ps;

                tr.data = vif.rd_data;
                tr.rd_valid = vif.rd_valid;
                tr.underflow = vif.underflow;

                samples++;

                if (tr.requested === 1'b1)
                    requests++;

                if (tr.accepted === 1'b1)
                    accepted_reads++;

                ap.write(tr);

            end

        endtask

    endclass

endpackage
