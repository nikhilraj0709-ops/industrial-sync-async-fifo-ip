# FIFO Architecture

## Synchronous FIFO

The synchronous FIFO operates in a single clock domain.

Main architectural components:

- Parameterized storage memory
- Write and read pointers
- Occupancy counter
- Full and empty detection
- Almost-full and almost-empty thresholds
- Registered read-data interface
- Overflow and underflow reporting

Explicit pointer wraparound supports non-power-of-two depths.

Simultaneous read and write operations are supported.
At full occupancy, an accepted read permits replacement.
At empty occupancy, a concurrent write can be accepted,
but the read is rejected. There is no empty-state bypass.

## Asynchronous FIFO

The asynchronous FIFO uses separate write and read clocks.

Binary pointers address the storage memory.
Gray-coded pointers cross clock domains through
two-stage synchronizers.

Gray conversion:

    gray = binary XOR (binary >> 1)

An additional pointer bit distinguishes pointer wraparound.

Full status is generated in the write clock domain.
Empty status is generated in the read clock domain.

ASYNC_REG attributes identify synchronization registers.

Remote pointer updates become visible after synchronization
latency. Gray coding must be complemented by appropriate
physical CDC constraints.

## Reset-Safe Wrapper

The wrapper contains:

- Common asynchronous reset
- Local reset synchronizers
- Cross-domain readiness synchronization
- Transaction enable gating
- Asynchronous FIFO core

Reset assertion is asynchronous at the reset synchronizers.
Reset release is synchronized to each local clock.

Transactions are blocked until both domains are ready.

Coordinated reset discards queued data.

## FPGA Validation Architecture

    100 MHz oscillator
           |
          MMCM
           |
    100 MHz / 50 MHz clocks
           |
    Board reset controller
           |
    Sync BIST + Async BIST
           |
    Board supervisor
           |
    CDC counter snapshot
           |
    UART report + LED + Seven-segment display

Both hardware clock domains originate from a common
physical oscillator.

The BIST and board infrastructure are separate from
the reusable production FIFO RTL.

## Physical CDC Constraints

The portable constraint script applies targeted
datapath-only maximum delay and Gray-bus skew constraints.

Reference configuration:

- Data width: 16 bits
- FIFO depth: 32
- Write clock: 100 MHz
- Read clock: 50 MHz
- Gray endpoints: 12
- Readiness endpoints: 2
- Memory endpoints: 16
- Total constrained paths: 30

Both packaged and direct RTL hierarchy modes passed
reference endpoint validation.

Other configurations require additional validation.
