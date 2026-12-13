package fifo_u03_test_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_sequencer_pkg::*;
    import fifo_uvm_sequence_pkg::*;
    import fifo_uvm_driver_pkg::*;

    `include "uvm_macros.svh"

    class fifo_u03_test extends uvm_test;

        `uvm_component_utils(fifo_u03_test)

        fifo_write_sequencer wseqr;
        fifo_read_sequencer rseqr;

        fifo_write_driver wdrv;
        fifo_read_driver rdrv;

        fifo_write_directed_seq wdirect;
        fifo_read_directed_seq rdirect;

        fifo_write_random_seq wrandom;
        fifo_read_random_seq rrandom;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            wseqr = fifo_write_sequencer::type_id::create(
                "wseqr", this
            );

            rseqr = fifo_read_sequencer::type_id::create(
                "rseqr", this
            );

            wdrv = fifo_write_driver::type_id::create(
                "wdrv", this
            );

            rdrv = fifo_read_driver::type_id::create(
                "rdrv", this
            );

        endfunction

        function void connect_phase(uvm_phase phase);

            super.connect_phase(phase);

            wdrv.seq_item_port.connect(
                wseqr.seq_item_export
            );

            rdrv.seq_item_port.connect(
                rseqr.seq_item_export
            );

        endfunction

        task run_phase(uvm_phase phase);

            phase.raise_objection(this);

            wdirect =
                fifo_write_directed_seq::type_id::create(
                    "wdirect"
                );

            rdirect =
                fifo_read_directed_seq::type_id::create(
                    "rdirect"
                );

            wrandom =
                fifo_write_random_seq::type_id::create(
                    "wrandom"
                );

            rrandom =
                fifo_read_random_seq::type_id::create(
                    "rrandom"
                );

            fork
                wdirect.start(wseqr);
                rdirect.start(rseqr);
            join

            if (wdirect.completed != 256 ||
                rdirect.completed != 256)
                `uvm_fatal(
                    "U03",
                    "Directed sequence count mismatch"
                )

            if (wdrv.items_completed != 256 ||
                rdrv.items_completed != 256)
                `uvm_fatal(
                    "U03",
                    "Directed driver count mismatch"
                )

            `uvm_info(
                "U03",
                "U03_DIRECTED_SEQUENCES=PASS",
                UVM_NONE
            )

            fork
                wrandom.start(wseqr);
                rrandom.start(rseqr);
            join

            if (wrandom.completed != 1000 ||
                rrandom.completed != 1000)
                `uvm_fatal(
                    "U03",
                    "Random sequence count mismatch"
                )

            if (wdrv.items_completed != 1256 ||
                rdrv.items_completed != 1256)
                `uvm_fatal(
                    "U03",
                    "Total driver count mismatch"
                )

            if (wdrv.signal_checks != 1256 ||
                rdrv.signal_checks != 1256)
                `uvm_fatal(
                    "U03",
                    "Signal check count mismatch"
                )

            if (wdrv.disabled_requests == 0 ||
                rdrv.disabled_requests == 0 ||
                wdrv.idle_cycles_driven == 0 ||
                rdrv.idle_cycles_driven == 0)
                `uvm_fatal(
                    "U03",
                    "Stimulus diversity missing"
                )

            if (wdrv.enabled_requests +
                wdrv.disabled_requests != 1256 ||
                rdrv.enabled_requests +
                rdrv.disabled_requests != 1256)
                `uvm_fatal(
                    "U03",
                    "Request accounting mismatch"
                )

            `uvm_info(
                "U03",
                $sformatf(
                    "U03_WRITE_ITEMS=%0d",
                    wdrv.items_completed
                ),
                UVM_NONE
            )

            `uvm_info(
                "U03",
                $sformatf(
                    "U03_READ_ITEMS=%0d",
                    rdrv.items_completed
                ),
                UVM_NONE
            )

            `uvm_info(
                "U03",
                $sformatf(
                    "U03_WRITE_ENABLED=%0d WRITE_DISABLED=%0d WRITE_IDLE=%0d",
                    wdrv.enabled_requests,
                    wdrv.disabled_requests,
                    wdrv.idle_cycles_driven
                ),
                UVM_NONE
            )

            `uvm_info(
                "U03",
                $sformatf(
                    "U03_READ_ENABLED=%0d READ_DISABLED=%0d READ_IDLE=%0d",
                    rdrv.enabled_requests,
                    rdrv.disabled_requests,
                    rdrv.idle_cycles_driven
                ),
                UVM_NONE
            )

            `uvm_info(
                "U03",
                "U03_RANDOM_SEQUENCES=PASS",
                UVM_NONE
            )

            `uvm_info(
                "U03",
                "U03_DRIVER_HANDSHAKE=PASS",
                UVM_NONE
            )

            // Allow independent harness to finish checking.
            #20;

            phase.drop_objection(this);

        endtask

    endclass

endpackage

module fifo_u03_tb;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_u03_test_pkg::*;

    logic wr_clk = 0;
    logic rd_clk = 0;

    always #5 wr_clk = ~wr_clk;
    always #7 rd_clk = ~rd_clk;

    fifo_write_if #(DATA_WIDTH) wif(wr_clk);
    fifo_read_if #(DATA_WIDTH) rif(rd_clk);

    int unsigned observed_writes;
    int unsigned observed_reads;

    bit [255:0] directed_values;

    // Independent signal-level stimulus observation.
    // This harness does not implement a FIFO.

    always @(posedge wr_clk) begin

        if (wif.rst_n && wif.ready &&
            wif.wr_en) begin

            if (observed_writes < 256) begin

                if (wif.wr_data !==
                    DATA_WIDTH'(observed_writes))
                    $fatal(
                        1,
                        "Directed write order mismatch"
                    );

                directed_values[wif.wr_data] = 1;

            end

            observed_writes++;

        end

    end

    always @(posedge rd_clk) begin

        if (rif.rst_n && rif.ready &&
            rif.rd_en)
            observed_reads++;

    end

    initial begin

        observed_writes = 0;
        observed_reads = 0;
        directed_values = '0;

        wif.rst_n = 0;
        wif.ready = 0;
        wif.wr_en = 0;
        wif.wr_data = 0;
        wif.full = 0;
        wif.overflow = 0;
        wif.peer_read_accept = 0;

        rif.rst_n = 0;
        rif.ready = 0;
        rif.rd_en = 0;
        rif.rd_data = 0;
        rif.rd_valid = 0;
        rif.empty = 0;
        rif.underflow = 0;

        uvm_config_db#(
            virtual fifo_write_if #(DATA_WIDTH)
        )::set(
            null, "uvm_test_top.wdrv", "vif", wif
        );

        uvm_config_db#(
            virtual fifo_read_if #(DATA_WIDTH)
        )::set(
            null, "uvm_test_top.rdrv", "vif", rif
        );

        run_test("fifo_u03_test");

    end

    initial begin

        #43;

        wif.rst_n = 1;
        rif.rst_n = 1;

        #20;

        wif.ready = 1;
        rif.ready = 1;

    end

    always @(posedge wr_clk) begin

        if ((!wif.rst_n || !wif.ready) &&
            wif.wr_en)
            $fatal(
                1,
                "Write request during initial reset"
            );

    end

    always @(posedge rd_clk) begin

        if ((!rif.rst_n || !rif.ready) &&
            rif.rd_en)
            $fatal(
                1,
                "Read request during initial reset"
            );

    end

    final begin

        $display(
            "U03_OBSERVED_WRITES=%0d",
            observed_writes
        );

        $display(
            "U03_OBSERVED_READS=%0d",
            observed_reads
        );

        $display(
            "U03_DIRECTED_DATA_VALUES=%0d",
            $countones(directed_values)
        );

    end

    initial begin

        #1000000;

        $fatal(1, "U03 simulation timeout");

    end

endmodule
