package fifo_uvm_sequencer_pkg;

    import uvm_pkg::*;
    import fifo_uvm_item_pkg::*;

    `include "uvm_macros.svh"

    class fifo_write_sequencer extends
        uvm_sequencer #(fifo_write_item);

        `uvm_component_utils(fifo_write_sequencer)

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

    endclass

    class fifo_read_sequencer extends
        uvm_sequencer #(fifo_read_item);

        `uvm_component_utils(fifo_read_sequencer)

        function new(
            string name,
            uvm_component parent
        );
            super.new(name, parent);
        endfunction

    endclass

endpackage
