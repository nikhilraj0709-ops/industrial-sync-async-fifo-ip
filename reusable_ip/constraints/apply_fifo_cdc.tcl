# Portable asynchronous FIFO CDC constraints.
# Apply after synthesis and before implementation.
# Define the actual write/read clocks before calling.
# Do not override these paths using blanket clock groups.

namespace eval fifo_cdc {}

proc fifo_cdc::pin {cell refpin} {

    set result [get_pins -quiet -of_objects $cell \
        -filter [format {REF_PIN_NAME == "%s"} $refpin]]

    if {[llength $result] != 1} {
        error "Pin lookup failed: $cell/$refpin"
    }

    return $result
}

proc fifo_cdc::source_clock_pin {destination} {

    set sources [all_fanin -flat \
        -startpoints_only -to $destination]

    set candidates {}

    foreach source $sources {

        set ref [get_property -quiet REF_PIN_NAME $source]

        if {$ref eq "C" || $ref eq "CLK"} {
            lappend candidates $source
        }
    }

    set candidates [lsort -unique $candidates]

    if {[llength $candidates] != 1} {
        error "Ambiguous CDC source: $destination"
    }

    return [lindex $candidates 0]
}

proc fifo_cdc::apply {scope wr_clock rd_clock} {

    set wc [get_clocks -quiet $wr_clock]
    set rc [get_clocks -quiet $rd_clock]

    if {[llength $wc] != 1 ||
        [llength $rc] != 1} {

        error "Define unique write and read clocks first"
    }

    set wp [get_property PERIOD $wc]
    set rp [get_property PERIOD $rc]

    set budget [expr {min($wp,$rp)}]

    if {$budget <= 0} {
        error "Invalid clock period"
    }

    set prefix ""

    if {$scope ne ""} {
        set prefix "${scope}/"
    }

    set gray_wr {}
    set gray_rd {}
    set ready {}
    set memory {}

    foreach cell [get_cells -hierarchical -quiet] {

        set name [get_property NAME $cell]

        if {$prefix ne "" && [string first $prefix $name] != 0} {
            continue
        }

        set local [string range $name \
            [string length $prefix] end]

        if {[regexp \
            {^fifo_core/wr_gray_sync1_reg\[[0-9]+\]$} \
            $local]} {

            lappend gray_wr $cell

        } elseif {[regexp \
            {^fifo_core/rd_gray_sync1_reg\[[0-9]+\]$} \
            $local]} {

            lappend gray_rd $cell

        } elseif {[regexp \
            {^(wr_up_in_rd|rd_up_in_wr)_reg\[0\]$} \
            $local]} {

            lappend ready $cell

        } elseif {[regexp \
            {^fifo_core/rd_data_reg(\[[0-9]+\])?$} \
            $local]} {

            lappend memory $cell
        }
    }

    set width [llength $gray_wr]

    if {$width < 3 ||
        [llength $gray_rd] != $width ||
        [llength $ready] != 2 ||
        [llength $memory] == 0} {

        error "FIFO endpoint discovery incomplete"
    }

    set plan {}
    set groups {}

    # Discover both Gray-pointer buses.

    foreach {direction cells} \
        [list wr $gray_wr rd $gray_rd] {

        set sources {}
        set destinations {}

        foreach cell $cells {

            if {![string is true -strict \
                [get_property ASYNC_REG $cell]]} {

                error "Missing ASYNC_REG: $cell"
            }

            set destination [fifo_cdc::pin $cell D]

            set source \
                [fifo_cdc::source_clock_pin $destination]

            lappend plan \
                [list GRAY_$direction $source $destination]

            lappend sources $source
            lappend destinations $destination
        }

        lappend groups [list $sources $destinations]
    }

    # Discover reset readiness crossings.

    foreach cell $ready {

        if {![string is true -strict \
            [get_property ASYNC_REG $cell]]} {

            error "Missing readiness ASYNC_REG"
        }

        set destination [fifo_cdc::pin $cell D]

        set source \
            [fifo_cdc::source_clock_pin $destination]

        lappend plan \
            [list RESET_READY $source $destination]
    }

    # Discover write-clock memory paths to read registers.

    foreach cell $memory {

        set destination [fifo_cdc::pin $cell D]

        set paths [get_timing_paths -quiet \
            -from $wc -to $destination \
            -delay_type max \
            -max_paths 100 \
            -nworst 100]

        set sources {}

        foreach path $paths {

            set source [get_property STARTPOINT_PIN $path]

            set source_cell [get_cells -quiet \
                -of_objects [get_pins -quiet $source]]

            if {[llength $source_cell] != 1} {
                continue
            }

            set ref [get_property REF_NAME $source_cell]

            if {[regexp {^RAM} $ref]} {
                lappend sources $source
            }
        }

        set sources [lsort -unique $sources]

        if {[llength $sources] == 0} {
            error "Memory crossing not discovered: $cell"
        }

        foreach source $sources {

            lappend plan \
                [list MEMORY_DATA $source $destination]
        }
    }

    # Validate discovered paths before applying constraints.

    foreach item $plan {

        lassign $item category source destination

        set path [get_timing_paths -quiet \
            -from $source -to $destination \
            -delay_type max -max_paths 1]

        if {[llength $path] != 1} {
            error "Missing timing path: $source -> $destination"
        }
    }

    foreach item $plan {

        lassign $item category source destination

        set_max_delay -datapath_only $budget \
            -from $source -to $destination
    }

    foreach group $groups {

        lassign $group sources destinations

        set_bus_skew $budget \
            -from $sources -to $destinations
    }

    puts "PORTABLE_POINTER_WIDTH=$width"
    puts "PORTABLE_DATA_WIDTH=[llength $memory]"
    puts "PORTABLE_GRAY_ENDPOINTS=[expr {2*$width}]"
    puts "PORTABLE_READY_ENDPOINTS=[llength $ready]"
    puts "PORTABLE_TOTAL_PATHS=[llength $plan]"
    puts "PORTABLE_BUS_GROUPS=[llength $groups]"
    puts "PORTABLE_BUDGET_NS=$budget"

    return $plan
}

