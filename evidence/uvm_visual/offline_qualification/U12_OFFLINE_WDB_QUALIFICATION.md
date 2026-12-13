# U12 - Offline Waveform Database Qualification

## Objective

Verify that the archived waveform databases can be
reopened and inspected independently of a new
simulation execution.

## Tool

AMD Vivado 2025.1 / XSim

## Verification results

| Database | Saved duration | Offline reopening |
|---|---:|---|
| U06 Sync FIFO Functional | 600 ns | PASS |
| U07 Async FIFO Functional | 1000 ns | PASS |
| U09 Sync FIFO Reset Stress | 2000 ns | PASS |
| U09 Async FIFO Reset Recovery | 4000 ns | PASS |

## Evidence inspected

- Synchronous FIFO write and read transactions
- FIFO occupancy and boundary flags
- Read and write pointer behavior
- Asynchronous FIFO independent clock domains
- Binary and Gray-code pointer signals
- Two-stage Gray-pointer synchronization
- Global and local reset behavior
- Cross-domain readiness synchronization
- Post-reset transaction recovery

## Verification method

Saved WDB copies were opened using XSim GUI.
DUT signals were manually added to waveform views.
Representative waveform behavior was visually
inspected using the supplied GUI screenshots.

The original archived WDB files, offline copies,
and existing SHA256 manifest entries were compared.

## Tool observations

The initial Vivado batch attempt did not expose
the open_wave_database command.

An initial XSim invocation using an absolute
database path encountered a working-directory error.

The subsequent filename-based XSim GUI method
successfully reopened all four saved databases.

Board repository warnings for unavailable device
families did not prevent offline waveform inspection.

The unsupported zoom_wave command was bypassed
using the GUI waveform zoom controls.

## Scope and limitations

This qualification verifies offline database
readability and representative waveform inspection.

It is not an additional exhaustive UVM regression,
formal proof, or FPGA hardware validation run.

No new simulation check counts are claimed.

Formal verification remains deferred.
SDF-annotated timing simulation remains incomplete.

## Final result

Offline WDB reopening: 4/4 PASS (manual GUI evidence)
Representative waveform inspection: 4/4 PASS
SHA256 integrity: 4/4 PASS
Production RTL changes: NONE
UVM source changes: NONE
Bitstream changes: NONE
Simulation reruns: NONE in this qualification
FPGA retesting: NONE
