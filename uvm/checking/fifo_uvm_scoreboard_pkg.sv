package fifo_uvm_scoreboard_pkg;

    import uvm_pkg::*;
    import fifo_uvm_cfg_pkg::*;
    import fifo_uvm_item_pkg::*;

    `include "uvm_macros.svh"

    `uvm_analysis_imp_decl(_wr)
    `uvm_analysis_imp_decl(_rd)

    class fifo_sync_scoreboard extends uvm_scoreboard;

        `uvm_component_utils(fifo_sync_scoreboard)

        uvm_analysis_imp_wr #(
            fifo_write_observation,
            fifo_sync_scoreboard
        ) write_imp;

        uvm_analysis_imp_rd #(
            fifo_read_observation,
            fifo_sync_scoreboard
        ) read_imp;

        virtual fifo_sync_status_if #(
            FIFO_DEPTH, COUNT_WIDTH
        ) status_vif;

        fifo_data_t model_queue[$];

        fifo_write_observation pending_write;
        fifo_read_observation pending_read;

        fifo_data_t expected_rd_data = '0;

        int unsigned paired_cycles;
        int unsigned checks;
        int unsigned mismatches;

        int unsigned writes;
        int unsigned reads;
        int unsigned data_comparisons;

        int unsigned overflow_events;
        int unsigned underflow_events;

        int unsigned full_replacements;
        int unsigned empty_simultaneous;

        int unsigned reset_cycles;
        int unsigned reset_discarded;

        int unsigned max_occupancy;

        bit [FIFO_DEPTH:0] occupancy_seen;

        // Used only by the isolated negative-control test.
        bit negative_control = 0;

        function new(
            string name,
            uvm_component parent
        );

            super.new(name, parent);

            write_imp = new("write_imp", this);
            read_imp = new("read_imp", this);

        endfunction

        function void build_phase(uvm_phase phase);

            super.build_phase(phase);

            void'(uvm_config_db#(
                virtual fifo_sync_status_if #(
                    FIFO_DEPTH, COUNT_WIDTH
                )
            )::get(this, "", "status_vif", status_vif));

        endfunction

        function void verify(
            bit condition,
            string description
        );

            checks++;

            if (!condition) begin

                mismatches++;

                if (negative_control)
                    `uvm_info(
                        "EXPECTED_MISMATCH",
                        description,
                        UVM_LOW
                    )
                else
                    `uvm_error("FIFO_SCOREBOARD", description)

            end

        endfunction

        function void write_wr(
            fifo_write_observation tr
        );

            if (pending_write != null)
                `uvm_fatal("PAIRING", "Unpaired write observation")

            pending_write = tr;

            process_pair();

        endfunction

        function void write_rd(
            fifo_read_observation tr
        );

            if (pending_read != null)
                `uvm_fatal("PAIRING", "Unpaired read observation")

            pending_read = tr;

            process_pair();

        endfunction

        function void process_pair();

            fifo_write_observation w;
            fifo_read_observation r;

            bit expected_write;
            bit expected_read;

            bit expected_overflow;
            bit expected_underflow;

            int unsigned old_count;
            int unsigned new_count;

            fifo_data_t popped_data;

            if (pending_write == null ||
                pending_read == null)
                return;

            w = pending_write;
            r = pending_read;

            pending_write = null;
            pending_read = null;

            paired_cycles++;

            verify(
                w.sample_time == r.sample_time,
                "Write/read timestamps differ"
            );

            verify(
                (w.rst_n === r.rst_n) &&
                !$isunknown(w.rst_n),
                "Reset observation mismatch"
            );

            if (w.rst_n === 1'b0) begin

                reset_cycles++;

                reset_discarded += model_queue.size();

                model_queue.delete();

                expected_rd_data = '0;

                verify(
                    w.accepted === 1'b0,
                    "Write accepted during reset"
                );

                verify(
                    r.accepted === 1'b0,
                    "Read accepted during reset"
                );

                verify(
                    w.overflow === 1'b0,
                    "Overflow during reset"
                );

                verify(
                    r.underflow === 1'b0,
                    "Underflow during reset"
                );

                verify(
                    r.rd_valid === 1'b0,
                    "Read valid during reset"
                );

                verify(
                    r.data === '0,
                    "Read data not cleared by reset"
                );

            end else begin

                old_count = model_queue.size();

                verify(
                    !$isunknown({
                        w.ready, r.ready,
                        w.requested, r.requested,
                        w.full_before,
                        r.empty_before
                    }),
                    "Unknown request/status signal"
                );

                verify(
                    w.ready === 1'b1 &&
                    r.ready === 1'b1,
                    "Sync FIFO unexpectedly not ready"
                );

                verify(
                    w.full_before ===
                    (old_count == FIFO_DEPTH),
                    "Pre-edge full flag mismatch"
                );

                verify(
                    r.empty_before ===
                    (old_count == 0),
                    "Pre-edge empty flag mismatch"
                );

                // Independent predictions from queue size.
                // Actual DUT flags are not the oracle.

                expected_read =
                    r.requested && (old_count != 0);

                expected_write =
                    w.requested &&
                    ((old_count < FIFO_DEPTH) ||
                     expected_read);

                expected_overflow =
                    w.requested && !expected_write;

                expected_underflow =
                    r.requested && !expected_read;

                verify(
                    w.accepted === expected_write,
                    "Write acceptance mismatch"
                );

                verify(
                    r.accepted === expected_read,
                    "Read acceptance mismatch"
                );

                verify(
                    w.overflow === expected_overflow,
                    "Overflow prediction mismatch"
                );

                verify(
                    r.underflow === expected_underflow,
                    "Underflow prediction mismatch"
                );

                verify(
                    r.rd_valid === expected_read,
                    "Read-valid prediction mismatch"
                );

                if (expected_overflow)
                    overflow_events++;

                if (expected_underflow)
                    underflow_events++;

                if (old_count == FIFO_DEPTH &&
                    expected_write && expected_read)
                    full_replacements++;

                if (old_count == 0 &&
                    w.requested && r.requested)
                    empty_simultaneous++;

                // Read before write preserves old-data
                // semantics at the full boundary.

                if (expected_read) begin

                    popped_data = model_queue.pop_front();

                    expected_rd_data = popped_data;

                    reads++;
                    data_comparisons++;

                end

                verify(
                    r.data === expected_rd_data,
                    $sformatf(
                        "Read data mismatch expected=%h actual=%h",
                        expected_rd_data,
                        r.data
                    )
                );

                if (expected_write) begin

                    verify(
                        !$isunknown(w.data),
                        "Unknown accepted write data"
                    );

                    model_queue.push_back(w.data);

                    writes++;

                end

            end

            new_count = model_queue.size();

            verify(
                new_count <= FIFO_DEPTH,
                "Reference queue capacity exceeded"
            );

            if (new_count <= FIFO_DEPTH)
                occupancy_seen[new_count] = 1'b1;

            if (new_count > max_occupancy)
                max_occupancy = new_count;

            // Optional status interface checks.

            if (status_vif != null) begin

                verify(
                    status_vif.occupancy ===
                    COUNT_WIDTH'(new_count),
                    "Occupancy mismatch"
                );

                verify(
                    status_vif.full ===
                    (new_count == FIFO_DEPTH),
                    "Post-edge full flag mismatch"
                );

                verify(
                    status_vif.empty ===
                    (new_count == 0),
                    "Post-edge empty flag mismatch"
                );

                verify(
                    status_vif.almost_full ===
                    (new_count >= ALMOST_FULL_LEVEL),
                    "Almost-full flag mismatch"
                );

                verify(
                    status_vif.almost_empty ===
                    (new_count <= ALMOST_EMPTY_LEVEL),
                    "Almost-empty flag mismatch"
                );

            end

        endfunction

        function int unsigned remaining();

            return model_queue.size();

        endfunction

    endclass

endpackage
