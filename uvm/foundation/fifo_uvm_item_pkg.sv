package fifo_uvm_item_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;

    `include "uvm_macros.svh"

    // Write request transaction

    class fifo_write_item extends uvm_sequence_item;

        rand bit wr_en;
        rand bit [DATA_WIDTH-1:0] wr_data;
        rand int unsigned idle_cycles;

        constraint c_idle {
            idle_cycles inside {[0:4]};
        }

        constraint c_enable {
            wr_en dist {1 := 80, 0 := 20};
        }

        `uvm_object_utils_begin(fifo_write_item)
            `uvm_field_int(wr_en, UVM_ALL_ON)
            `uvm_field_int(wr_data, UVM_ALL_ON)
            `uvm_field_int(idle_cycles, UVM_ALL_ON)
        `uvm_object_utils_end

        function new(string name = "fifo_write_item");
            super.new(name);
        endfunction

    endclass

    // Read request transaction

    class fifo_read_item extends uvm_sequence_item;

        rand bit rd_en;
        rand int unsigned idle_cycles;

        constraint c_idle {
            idle_cycles inside {[0:4]};
        }

        constraint c_enable {
            rd_en dist {1 := 80, 0 := 20};
        }

        `uvm_object_utils_begin(fifo_read_item)
            `uvm_field_int(rd_en, UVM_ALL_ON)
            `uvm_field_int(idle_cycles, UVM_ALL_ON)
        `uvm_object_utils_end

        function new(string name = "fifo_read_item");
            super.new(name);
        endfunction

    endclass

    // Write-domain monitor observation

    class fifo_write_observation extends uvm_sequence_item;

        logic rst_n;
        logic ready;
        logic requested;
        logic accepted;

        logic [DATA_WIDTH-1:0] data;

        logic full_before;
        logic peer_read_accept;
        logic overflow;

        time sample_time;

        `uvm_object_utils_begin(fifo_write_observation)
            `uvm_field_int(rst_n, UVM_ALL_ON)
            `uvm_field_int(ready, UVM_ALL_ON)
            `uvm_field_int(requested, UVM_ALL_ON)
            `uvm_field_int(accepted, UVM_ALL_ON)
            `uvm_field_int(data, UVM_ALL_ON)
            `uvm_field_int(full_before, UVM_ALL_ON)
            `uvm_field_int(peer_read_accept, UVM_ALL_ON)
            `uvm_field_int(overflow, UVM_ALL_ON)
            `uvm_field_int(sample_time, UVM_ALL_ON)
        `uvm_object_utils_end

        function new(
            string name = "fifo_write_observation"
        );
            super.new(name);
        endfunction

    endclass

    // Read-domain monitor observation

    class fifo_read_observation extends uvm_sequence_item;

        logic rst_n;
        logic ready;
        logic requested;
        logic accepted;

        logic [DATA_WIDTH-1:0] data;

        logic empty_before;
        logic rd_valid;
        logic underflow;

        time sample_time;

        `uvm_object_utils_begin(fifo_read_observation)
            `uvm_field_int(rst_n, UVM_ALL_ON)
            `uvm_field_int(ready, UVM_ALL_ON)
            `uvm_field_int(requested, UVM_ALL_ON)
            `uvm_field_int(accepted, UVM_ALL_ON)
            `uvm_field_int(data, UVM_ALL_ON)
            `uvm_field_int(empty_before, UVM_ALL_ON)
            `uvm_field_int(rd_valid, UVM_ALL_ON)
            `uvm_field_int(underflow, UVM_ALL_ON)
            `uvm_field_int(sample_time, UVM_ALL_ON)
        `uvm_object_utils_end

        function new(
            string name = "fifo_read_observation"
        );
            super.new(name);
        endfunction

    endclass

endpackage
