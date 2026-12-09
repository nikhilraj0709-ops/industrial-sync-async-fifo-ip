# Portable FIFO synthesis flow.
# Usage: vivado -mode batch -source build_fifo.tcl
# Optional arguments: FPGA part, output directory.

proc main {} {

    global argv

    set script_dir [file dirname \
        [file normalize [info script]]]

    set root [file normalize \
        [file join $script_dir ../..]]

    set part xc7s50csga324-1
    set output [file join $root reports]

    if {[llength $argv] >= 1} {
        set part [lindex $argv 0]
    }

    if {[llength $argv] >= 2} {
        set output [file normalize [lindex $argv 1]]
    }

    if {![file isdirectory $output]} {
        error "Output directory does not exist"
    }

    set completed 0

    foreach top {
        sync_fifo
        async_fifo
        async_fifo_reset_safe
    } {

        puts "RELEASE_BUILD_BEGIN=$top"

        create_project -in_memory \
            -part $part

        read_verilog -sv [list \
            [file join $root rtl/fifo/sync_fifo.sv] \
            [file join $root rtl/fifo/async_fifo.sv] \
            [file join $root rtl/common/reset_synchronizer.sv] \
            [file join $root rtl/fifo/async_fifo_reset_safe.sv]]

        synth_design \
            -top $top \
            -part $part \
            -mode out_of_context \
            -flatten_hierarchy none \
            -generic {DATA_WIDTH=16 DEPTH=32}

        if {$top eq "sync_fifo"} {

            create_clock -name sync_clk \
                -period 10.000 [get_ports clk]

        } else {

            create_clock -name wr_clk_ref \
                -period 10.000 [get_ports wr_clk]

            create_clock -name rd_clk_ref \
                -period 20.000 [get_ports rd_clk]
        }

        if {$top eq "async_fifo_reset_safe"} {

            source [file join \
                $root constraints/apply_fifo_cdc.tcl]

            set plan [fifo_cdc::apply \
                "" wr_clk_ref rd_clk_ref]

            if {[llength $plan] != 30} {
                error "Reference CDC endpoint mismatch"
            }

            foreach item $plan {

                lassign $item category src dst

                set p [get_timing_paths -quiet \
                    -from $src -to $dst \
                    -delay_type max -max_paths 1]

                if {[llength $p] != 1} {
                    error "CDC timing path missing"
                }

                if {[get_property SLACK $p] < 0} {
                    error "CDC timing violation"
                }
            }

            report_bus_skew -file \
                [file join $output release_bus_skew.rpt]

            puts "RELEASE_CDC_VALIDATION=PASS"
        }

        set cells [get_cells -hierarchical -quiet]

        if {[llength $cells] == 0} {
            error "Empty synthesized design"
        }

        set blackboxes [get_cells \
            -hierarchical -quiet \
            -filter {IS_BLACKBOX == 1}]

        if {[llength $blackboxes] != 0} {
            error "Blackboxes detected: $top"
        }

        report_utilization -file \
            [file join $output ${top}_release_utilization.rpt]

        report_timing_summary -file \
            [file join $output ${top}_release_timing.rpt]

        write_checkpoint -force \
            [file join $output ${top}_release_synth.dcp]

        write_verilog -force -mode funcsim \
            [file join $output ${top}_release_funcsim.v]

        puts "RELEASE_SYNTH_CELLS=$top/[llength $cells]"
        puts "RELEASE_BLACKBOX_COUNT=$top/0"
        puts "RELEASE_BUILD_PASS=$top"

        incr completed

        close_project
    }

    puts "RELEASE_MODULES_BUILT=$completed"

    if {$completed != 3} {
        error "Incomplete release build"
    }

    puts "STEP_23A_BUILD=PASS"
}

if {[catch {main} msg options]} {

    puts "RELEASE_BUILD_ERROR=$msg"
    puts [dict get $options -errorinfo]
    puts "STEP_23A_BUILD=FAIL"

    exit 1
}

exit 0
