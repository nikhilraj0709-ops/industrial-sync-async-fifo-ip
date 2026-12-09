# Verification Guide

## Verification Methodology

- Directed functional testing
- Randomized traffic generation
- Independent reference scoreboards
- Parameterized regression testing
- SystemVerilog assertions
- Functional coverage
- CDC structural and procedural checks
- Negative-control checker testing
- Synthesized functional netlist simulation
- Physical timing analysis
- On-chip BIST
- Actual FPGA UART report verification

## Available Testbenches

- sync_fifo_tb.sv
- sync_fifo_parameter_tb.sv
- sync_fifo_assertion_tb.sv
- async_fifo_tb.sv
- async_fifo_parameter_tb.sv
- async_fifo_assertion_tb.sv
- async_fifo_cdc_tb.sv
- async_fifo_negative_tb.sv

## Verification Checkers

- sync_fifo_assertions.sv
- async_fifo_assertions.sv
- async_fifo_cdc_checker.sv

## Packaged IP Regression

Reference configuration: 16-bit data, depth 32.

- Functional checks: 635201
- Functional errors: 0
- Synchronous data comparisons: 33000
- Asynchronous data comparisons: 32000
- Full-state replacements: 1000
- Reset tests: 21

## Physical Board Validation

- Successful hardware runs: 11
- Accepted FIFO write/read operations: 44000000
- Asynchronous internal data comparisons: 11000000
- Completed-run manual reset tests: 10
- Host UART field checks: 209/209

The hardware operation count includes accepted writes
and reads across both FIFO implementations.

The hardware tests use on-chip BIST and host-side
UART report verification.

## Simulation Environment

AMD Vivado 2025.1 and XSim.

General simulation flow:

    xvlog -sv RTL_FILES TESTBENCH_FILES
    xelab TESTBENCH_TOP -s fifo_sim
    xsim fifo_sim -runall

Include the relevant assertion and checker files.

Review functional counters and completion markers.
A simulator exit code of zero alone is insufficient.

## Qualification Limitations

Formal verification was deferred.

Post-route functional simulation passed, but
SDF-annotated startup behavior remains unresolved.

The optional ILA build is excluded from the
hardware-qualified release.

Independent external payload verification and
active-traffic physical reset qualification
are not claimed.

See KNOWN_LIMITATIONS.txt for complete limitations.
