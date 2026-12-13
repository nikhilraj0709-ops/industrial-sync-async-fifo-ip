package fifo_uvm_env_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_sequencer_pkg::*;
    import fifo_uvm_agent_pkg::*;
    import fifo_uvm_scoreboard_pkg::*;

    `include "uvm_macros.svh"

    class fifo_virtual_sequencer extends uvm_sequencer;

        `uvm_component_utils(fifo_virtual_sequencer)

        fifo_write_sequencer wseqr;
        fifo_read_sequencer rseqr;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

    endclass


    class fifo_sync_env extends uvm_env;

        `uvm_component_utils(fifo_sync_env)

        fifo_write_agent wa;
        fifo_read_agent ra;

        // Passive observers must never drive the DUT.
        fifo_write_agent passive_wa;
        fifo_read_agent passive_ra;

        fifo_sync_scoreboard sb;
        fifo_virtual_sequencer vseqr;

        virtual fifo_write_if #(DATA_WIDTH) wif;
        virtual fifo_read_if #(DATA_WIDTH) rif;

        virtual fifo_sync_status_if #(
            FIFO_DEPTH, COUNT_WIDTH
        ) sif;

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
            )::get(this, "", "wif", wif))
                `uvm_fatal("ENV", "Missing write interface")

            if (!uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::get(this, "", "rif", rif))
                `uvm_fatal("ENV", "Missing read interface")

            if (!uvm_config_db#(
                virtual fifo_sync_status_if #(
                    FIFO_DEPTH, COUNT_WIDTH
                )
            )::get(this, "", "sif", sif))
                `uvm_fatal("ENV", "Missing status interface")

            uvm_config_db#(
                virtual fifo_write_if #(DATA_WIDTH)
            )::set(this, "wa", "vif", wif);

            uvm_config_db#(
                virtual fifo_write_if #(DATA_WIDTH)
            )::set(this, "passive_wa", "vif", wif);

            uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::set(this, "ra", "vif", rif);

            uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::set(this, "passive_ra", "vif", rif);

            uvm_config_db#(
                uvm_active_passive_enum
            )::set(this, "wa", "active_mode", UVM_ACTIVE);

            uvm_config_db#(
                uvm_active_passive_enum
            )::set(this, "ra", "active_mode", UVM_ACTIVE);

            uvm_config_db#(
                uvm_active_passive_enum
            )::set(
                this, "passive_wa",
                "active_mode", UVM_PASSIVE
            );

            uvm_config_db#(
                uvm_active_passive_enum
            )::set(
                this, "passive_ra",
                "active_mode", UVM_PASSIVE
            );

            uvm_config_db#(
                fifo_mode_e
            )::set(this, "wa", "mode", FIFO_SYNC);

            uvm_config_db#(
                fifo_mode_e
            )::set(this, "passive_wa", "mode", FIFO_SYNC);

            uvm_config_db#(
                virtual fifo_sync_status_if #(
                    FIFO_DEPTH, COUNT_WIDTH
                )
            )::set(this, "sb", "status_vif", sif);

            wa = fifo_write_agent::type_id::create(
                "wa", this
            );

            ra = fifo_read_agent::type_id::create(
                "ra", this
            );

            passive_wa = fifo_write_agent::type_id::create(
                "passive_wa", this
            );

            passive_ra = fifo_read_agent::type_id::create(
                "passive_ra", this
            );

            sb = fifo_sync_scoreboard::type_id::create(
                "sb", this
            );

            vseqr = fifo_virtual_sequencer::type_id::create(
                "vseqr", this
            );

        endfunction

        function void connect_phase(uvm_phase phase);

            super.connect_phase(phase);

            wa.mon.ap.connect(sb.write_imp);
            ra.mon.ap.connect(sb.read_imp);

            vseqr.wseqr = wa.seqr;
            vseqr.rseqr = ra.seqr;

        endfunction

        function void end_of_elaboration_phase(
            uvm_phase phase
        );

            super.end_of_elaboration_phase(phase);

            if (wa.drv == null ||
                wa.seqr == null ||
                ra.drv == null ||
                ra.seqr == null)
                `uvm_fatal(
                    "ENV",
                    "Active agent construction failed"
                )

            if (passive_wa.drv != null ||
                passive_wa.seqr != null ||
                passive_ra.drv != null ||
                passive_ra.seqr != null)
                `uvm_fatal(
                    "ENV",
                    "Passive agent contains active components"
                )

            if (passive_wa.mon == null ||
                passive_ra.mon == null)
                `uvm_fatal(
                    "ENV",
                    "Passive monitor construction failed"
                )

            if (vseqr.wseqr != wa.seqr ||
                vseqr.rseqr != ra.seqr)
                `uvm_fatal(
                    "ENV",
                    "Virtual sequencer binding failed"
                )

            if (wa.drv.seq_item_port.size() != 1 ||
                ra.drv.seq_item_port.size() != 1)
                `uvm_fatal(
                    "ENV",
                    "Driver TLM connection failed"
                )

            if (wa.mon.ap.size() != 1 ||
                ra.mon.ap.size() != 1)
                `uvm_fatal(
                    "ENV",
                    "Monitor analysis connection failed"
                )

            `uvm_info(
                "U05",
                "U05_ACTIVE_PASSIVE_TOPOLOGY=PASS",
                UVM_LOW
            )

            `uvm_info(
                "U05",
                "U05_TLM_CONNECTIONS=PASS",
                UVM_LOW
            )

        endfunction

    endclass

endpackage
