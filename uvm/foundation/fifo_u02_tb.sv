package fifo_u02_test_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;

    `include "uvm_macros.svh"

    class fifo_u02_test extends uvm_test;

        `uvm_component_utils(fifo_u02_test)

        virtual fifo_write_if #(DATA_WIDTH) wvif;
        virtual fifo_read_if #(DATA_WIDTH) rvif;
        virtual fifo_sync_status_if #(FIFO_DEPTH) svif;
        virtual fifo_reset_if reset_vif;

        fifo_write_item w;
        fifo_read_item r;

        fifo_write_item wcopy;
        fifo_read_item rcopy;

        fifo_write_observation wo;
        fifo_read_observation ro;

        fifo_write_observation wo_copy;
        fifo_read_observation ro_copy;

        uvm_object cloned;

        int unsigned random_checks;
        int unsigned clone_checks;

        int unsigned write_enabled;
        int unsigned write_disabled;

        int unsigned read_enabled;
        int unsigned read_disabled;

        bit [255:0] data_seen;

        function new(
            string name = "fifo_u02_test",
            uvm_component parent = null
        );
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            if (!uvm_config_db#(
                virtual fifo_write_if #(DATA_WIDTH)
            )::get(this, "", "wvif", wvif))
                `uvm_fatal("U02", "Missing write interface")

            if (!uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::get(this, "", "rvif", rvif))
                `uvm_fatal("U02", "Missing read interface")

            if (!uvm_config_db#(
                virtual fifo_sync_status_if #(FIFO_DEPTH)
            )::get(this, "", "svif", svif))
                `uvm_fatal("U02", "Missing status interface")

            if (!uvm_config_db#(
                virtual fifo_reset_if
            )::get(this, "", "reset_vif", reset_vif))
                `uvm_fatal("U02", "Missing reset interface")

            w = fifo_write_item::type_id::create("w");
            r = fifo_read_item::type_id::create("r");

            wo = fifo_write_observation::type_id::create("wo");
            ro = fifo_read_observation::type_id::create("ro");

            if (w == null || r == null ||
                wo == null || ro == null)
                `uvm_fatal("U02", "Factory creation failed")

            `uvm_info(
                "U02",
                "U02_FACTORY_CREATION=PASS",
                UVM_NONE
            )

            `uvm_info(
                "U02",
                "U02_VIRTUAL_INTERFACES=PASS",
                UVM_NONE
            )

        endfunction

        task run_phase(uvm_phase phase);

            phase.raise_objection(this);

            random_checks = 0;
            clone_checks = 0;
            data_seen = '0;

            // Randomization and transaction-copy checks

            repeat (4096) begin

                if (!w.randomize())
                    `uvm_fatal("U02", "Write randomization failed")

                if (!r.randomize())
                    `uvm_fatal("U02", "Read randomization failed")

                if (w.idle_cycles > 4 ||
                    r.idle_cycles > 4)
                    `uvm_fatal("U02", "Constraint violation")

                random_checks += 2;

                if (w.wr_en)
                    write_enabled++;
                else
                    write_disabled++;

                if (r.rd_en)
                    read_enabled++;
                else
                    read_disabled++;

                data_seen[w.wr_data] = 1'b1;

                cloned = w.clone();

                if (!$cast(wcopy, cloned))
                    `uvm_fatal("U02", "Write clone cast failed")

                if (!w.compare(wcopy))
                    `uvm_fatal("U02", "Write clone mismatch")

                cloned = r.clone();

                if (!$cast(rcopy, cloned))
                    `uvm_fatal("U02", "Read clone cast failed")

                if (!r.compare(rcopy))
                    `uvm_fatal("U02", "Read clone mismatch")

                clone_checks += 2;

            end

            if (write_enabled == 0 ||
                write_disabled == 0 ||
                read_enabled == 0 ||
                read_disabled == 0)
                `uvm_fatal("U02", "Request diversity missing")

            // Check monitor observation object copying

            wo.rst_n = 1;
            wo.ready = 1;
            wo.requested = 1;
            wo.accepted = 1;
            wo.data = 8'hA5;
            wo.full_before = 1;
            wo.peer_read_accept = 1;
            wo.overflow = 0;
            wo.sample_time = 100;

            cloned = wo.clone();

            if (!$cast(wo_copy, cloned))
                `uvm_fatal("U02", "Write observation cast failed")

            if (!wo.compare(wo_copy))
                `uvm_fatal("U02", "Write observation mismatch")

            ro.rst_n = 1;
            ro.ready = 1;
            ro.requested = 1;
            ro.accepted = 1;
            ro.data = 8'hA5;
            ro.empty_before = 0;
            ro.rd_valid = 1;
            ro.underflow = 0;
            ro.sample_time = 100;

            cloned = ro.clone();

            if (!$cast(ro_copy, cloned))
                `uvm_fatal("U02", "Read observation cast failed")

            if (!ro.compare(ro_copy))
                `uvm_fatal("U02", "Read observation mismatch")

            clone_checks += 2;

            // Check interface clocking block access

            @(wvif.drv_cb);
            wvif.drv_cb.wr_en <= 1'b1;
            wvif.drv_cb.wr_data <= 8'hA5;

            @(wvif.mon_cb);

            if (wvif.mon_cb.wr_en !== 1'b1 ||
                wvif.mon_cb.wr_data !== 8'hA5)
                `uvm_fatal("U02", "Write interface sampling failed")

            @(rvif.drv_cb);
            rvif.drv_cb.rd_en <= 1'b1;

            @(rvif.mon_cb);

            if (rvif.mon_cb.rd_en !== 1'b1)
                `uvm_fatal("U02", "Read interface sampling failed")

                        // Diagnose clocking block response sampling.

            `uvm_info(
                "U02_SAMPLE",
                $sformatf(
                    "EDGE_SAMPLE cb_valid=%b cb_data=%h raw_valid=%b raw_data=%h",
                    rvif.mon_cb.rd_valid,
                    rvif.mon_cb.rd_data,
                    rvif.rd_valid,
                    rvif.rd_data
                ),
                UVM_NONE
            )

            // Positive delay advances beyond the NBA region.
            // Simulator resolution is 1 ps.

            #1ps;

            `uvm_info(
                "U02_SAMPLE",
                $sformatf(
                    "DELAYED_SAMPLE cb_valid=%b cb_data=%h raw_valid=%b raw_data=%h",
                    rvif.mon_cb.rd_valid,
                    rvif.mon_cb.rd_data,
                    rvif.rd_valid,
                    rvif.rd_data
                ),
                UVM_NONE
            )

            if (rvif.rd_valid !== 1'b1 ||
                rvif.rd_data !== 8'hA5)
                `uvm_fatal(
                    "U02",
                    "Delayed registered response sampling failed"
                )

            `uvm_info(
                "U02",
                "U02_DELAYED_RESPONSE_SAMPLING=PASS",
                UVM_NONE
            )

            @(svif.mon_cb);

            if (svif.mon_cb.occupancy !== 0)
                `uvm_fatal("U02", "Status interface mismatch")

            if (reset_vif.arst_n !== 1'b1)
                `uvm_fatal("U02", "Reset interface mismatch")

            `uvm_info(
                "U02",
                $sformatf(
                    "U02_RANDOMIZATION_CHECKS=%0d",
                    random_checks
                ),
                UVM_NONE
            )

            `uvm_info(
                "U02",
                $sformatf(
                    "U02_CLONE_CHECKS=%0d",
                    clone_checks
                ),
                UVM_NONE
            )

            `uvm_info(
                "U02",
                $sformatf(
                    "U02_DATA_VALUES_SEEN=%0d",
                    $countones(data_seen)
                ),
                UVM_NONE
            )

            `uvm_info(
                "U02",
                "U02_CLOCKING_BLOCK_ACCESS=PASS",
                UVM_NONE
            )

            `uvm_info(
                "U02",
                "U02_REGISTERED_RESPONSE_SAMPLING=PASS",
                UVM_NONE
            )

            `uvm_info(
                "U02",
                "U02_FOUNDATION_RESULT=PASS",
                UVM_NONE
            )

            phase.drop_objection(this);

        endtask

    endclass

endpackage

module fifo_u02_tb;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_u02_test_pkg::*;

    logic wr_clk = 0;
    logic rd_clk = 0;

    always #5 wr_clk = ~wr_clk;
    always #7 rd_clk = ~rd_clk;

    fifo_write_if #(DATA_WIDTH) wif(wr_clk);
    fifo_read_if #(DATA_WIDTH) rif(rd_clk);

    fifo_sync_status_if #(FIFO_DEPTH) sif(wr_clk);

    fifo_reset_if rstif(wr_clk, rd_clk);

    // Synthetic registered response.
    // This is not the production FIFO DUT.

    always @(posedge rd_clk) begin
        rif.rd_valid <= rif.rd_en;

        if (rif.rd_en)
            rif.rd_data <= 8'hA5;
    end

    initial begin

        wif.rst_n = 1;
        wif.ready = 1;
        wif.wr_en = 0;
        wif.wr_data = 0;
        wif.full = 0;
        wif.overflow = 0;
        wif.peer_read_accept = 0;

        rif.rst_n = 1;
        rif.ready = 1;
        rif.rd_en = 0;
        rif.rd_data = 0;
        rif.rd_valid = 0;
        rif.empty = 0;
        rif.underflow = 0;

        sif.rst_n = 1;
        sif.full = 0;
        sif.empty = 1;
        sif.almost_full = 0;
        sif.almost_empty = 1;
        sif.occupancy = 0;

        rstif.arst_n = 1;
        rstif.wr_ready = 1;
        rstif.rd_ready = 1;

        uvm_config_db#(
            virtual fifo_write_if #(DATA_WIDTH)
        )::set(null, "*", "wvif", wif);

        uvm_config_db#(
            virtual fifo_read_if #(DATA_WIDTH)
        )::set(null, "*", "rvif", rif);

        uvm_config_db#(
            virtual fifo_sync_status_if #(FIFO_DEPTH)
        )::set(null, "*", "svif", sif);

        uvm_config_db#(
            virtual fifo_reset_if
        )::set(null, "*", "reset_vif", rstif);

        run_test("fifo_u02_test");

    end

    initial begin
        #100000;
        $fatal(1, "U02 timeout");
    end

endmodule

