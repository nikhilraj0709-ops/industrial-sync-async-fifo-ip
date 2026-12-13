# Industrial FIFO IP - UVM Verification

## Overview

This release adds a SystemVerilog UVM 1.2 verification
environment for the parameterized synchronous and
asynchronous FIFO IP.

The existing production RTL and FPGA bitstreams are
preserved without modification.

## Verification architecture

    Test
      |
      +-- Virtual sequence / independent sequences
      |
      +-- Write sequencer --> Write driver --> DUT
      |                                         |
      +-- Read sequencer ---> Read driver -----> |
                                                |
           Write monitor <----------------------+
           Read monitor  <----------------------+
                |
                v
           Reference scoreboard

## Source organization

| Directory | Purpose |
|---|---|
| foundation | Configuration, interfaces and transactions |
| stimulus | Sequences, sequencers and drivers |
| checking | Monitors and reference scoreboard |
| environment | Agents, environment and virtual sequences |
| regression | High-throughput synchronous regression |
| async_regression | Independent-clock asynchronous regression |
| reset_regression | Reset-aware drivers, scoreboards and tests |

## Verification methodology

The synchronous scoreboard models FIFO ordering,
occupancy, accepted requests, full-boundary replacement,
overflow, underflow and registered read-data behavior.

The asynchronous scoreboard processes observations from
independent write and read clock domains. Coincident
observations are resolved in deterministic order.

Reset-aware verification tracks completed and cancelled
sequence items separately. The reference model accounts
for data discarded by reset.

Data conservation:

Accepted writes = Accepted reads + Reset discarded words
                  + Remaining words

## Clock configurations

| Configuration | Write period | Read period |
|---|---:|---:|
| WRITE_FAST | 10 ns | 14 ns |
| READ_FAST | 14 ns | 10 ns |
| ASYMMETRIC | 6 ns | 22 ns |

## Qualification stages

- U01: UVM tool qualification
- U02: Interfaces and transaction qualification
- U03: Sequences, sequencers and drivers
- U04: Monitor and scoreboard integration
- U05: Agents and environment
- U06: Synchronous FIFO regression
- U07: Asynchronous FIFO regression
- U08: Functional coverage, assertions and CDC checks
- U09: Reset-stress qualification

All nine technical qualification stages passed in the
original Vivado 2025.1 / XSim environment.

## Simulator-specific sampling

The XSim qualification identified stale registered
response values through clocking-block input #0 sampling.

The qualified monitors therefore use pre-edge request
observations and a positive post-edge delay for registered
response sampling.

## Reproduction

See scripts/uvm/run_uvm_regression.ps1.

The script is designed to rebuild U06, U07 and U09
regression snapshots from the released source files.

Example from the repository root:

    powershell -ExecutionPolicy Bypass -File scripts/uvm/run_uvm_regression.ps1 -Suite U06

Use -Vivado to specify the Vivado installation directory.

Use -RtlRoot to specify the qualified RTL source directory
if conflicting RTL copies exist.

The historical U01-U05 and U08 evidence is provided
separately. U08 integration sources are preserved with
their qualification evidence.

The release-relative reproduction script is supplied
for future execution. It was not rerun as part of release
staging.

## Qualification boundaries

This is an industry-oriented engineering portfolio IP,
not a claim of commercial production certification.

Formal verification remains deferred.

Physical metastability, arbitrary reset glitches and
overlapping reset pulses are not qualified.

Existing SDF timing simulation limitations remain open.

The asynchronous scoreboard does not constitute a formal
proof of exact full/empty flag timing.

The previously qualified FPGA evidence remains unchanged.
