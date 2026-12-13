# Offline Waveform Reopening Guide

Tool: AMD Vivado 2025.1 / XSim

All four archived WDB files were manually reopened and inspected.

## Reopening instructions

1. Copy the WDB into a writable temporary directory.
2. Open the Vivado command prompt.
3. Change to the temporary directory.
4. Launch XSim using the WDB filename.

Example command:

    xsim U06_Sync_FIFO_Functional.wdb -gui

If no waveform configuration is loaded, use the GUI Tcl console:

    create_wave_config
    add_wave /fifo_u06_tb/dut/*

Use Zoom Fit to display the saved waveform.

## DUT hierarchy

| Database | DUT scope |
|---|---|
| U06 Sync Functional | /fifo_u06_tb/dut |
| U07 Async Functional | /fifo_u07_tb/dut |
| U09 Sync Reset Stress | /fifo_u09_sync_tb/dut |
| U09 Async Reset Recovery | /fifo_u09_async_tb/dut |

For asynchronous Gray-pointer and CDC signals, inspect the fifo_core child scope.

## Qualification evidence

- [Technical report](U12_OFFLINE_WDB_QUALIFICATION.md)
- [Verification records](U12_offline_wdb_verification.csv)
- [Final summary](U12_final_summary.txt)
- [SHA256 manifest](U12_evidence_manifest.csv)

These are representative saved debug waveforms.
Offline reopening does not execute a new regression.

Formal verification remains deferred.
SDF-annotated timing simulation remains incomplete.
