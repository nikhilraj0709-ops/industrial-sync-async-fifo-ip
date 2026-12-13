package fifo_uvm_agent_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;
    import fifo_uvm_sequencer_pkg::*;
    import fifo_uvm_driver_pkg::*;
    import fifo_uvm_monitor_pkg::*;

    `include "uvm_macros.svh"

    class fifo_write_agent extends uvm_agent;

        `uvm_component_utils(fifo_write_agent)

        fifo_write_sequencer seqr;
        fifo_write_driver drv;
        fifo_write_monitor mon;

        virtual fifo_write_if #(DATA_WIDTH) vif;

        fifo_mode_e mode = FIFO_SYNC;

        uvm_active_passive_enum active_mode = UVM_ACTIVE;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            void'(uvm_config_db#(
                uvm_active_passive_enum
            )::get(this, "", "active_mode", active_mode));

            void'(uvm_config_db#(
                fifo_mode_e
            )::get(this, "", "mode", mode));

            if (!uvm_config_db#(
                virtual fifo_write_if #(DATA_WIDTH)
            )::get(this, "", "vif", vif))
                `uvm_fatal("WRITE_AGENT", "Missing interface")

            uvm_config_db#(
                virtual fifo_write_if #(DATA_WIDTH)
            )::set(this, "mon", "vif", vif);

            uvm_config_db#(
                fifo_mode_e
            )::set(this, "mon", "mode", mode);

            mon = fifo_write_monitor::type_id::create(
                "mon", this
            );

            if (active_mode == UVM_ACTIVE) begin

                uvm_config_db#(
                    virtual fifo_write_if #(DATA_WIDTH)
                )::set(this, "drv", "vif", vif);

                seqr = fifo_write_sequencer::type_id::create(
                    "seqr", this
                );

                drv = fifo_write_driver::type_id::create(
                    "drv", this
                );

            end

        endfunction

        function void connect_phase(uvm_phase phase);

            super.connect_phase(phase);

            if (active_mode == UVM_ACTIVE)
                drv.seq_item_port.connect(
                    seqr.seq_item_export
                );

        endfunction

    endclass


    class fifo_read_agent extends uvm_agent;

        `uvm_component_utils(fifo_read_agent)

        fifo_read_sequencer seqr;
        fifo_read_driver drv;
        fifo_read_monitor mon;

        virtual fifo_read_if #(DATA_WIDTH) vif;

        uvm_active_passive_enum active_mode = UVM_ACTIVE;

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            void'(uvm_config_db#(
                uvm_active_passive_enum
            )::get(this, "", "active_mode", active_mode));

            if (!uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::get(this, "", "vif", vif))
                `uvm_fatal("READ_AGENT", "Missing interface")

            uvm_config_db#(
                virtual fifo_read_if #(DATA_WIDTH)
            )::set(this, "mon", "vif", vif);

            mon = fifo_read_monitor::type_id::create(
                "mon", this
            );

            if (active_mode == UVM_ACTIVE) begin

                uvm_config_db#(
                    virtual fifo_read_if #(DATA_WIDTH)
                )::set(this, "drv", "vif", vif);

                seqr = fifo_read_sequencer::type_id::create(
                    "seqr", this
                );

                drv = fifo_read_driver::type_id::create(
                    "drv", this
                );

            end

        endfunction

        function void connect_phase(uvm_phase phase);

            super.connect_phase(phase);

            if (active_mode == UVM_ACTIVE)
                drv.seq_item_port.connect(
                    seqr.seq_item_export
                );

        endfunction

    endclass

endpackage
