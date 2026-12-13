# UVM 1.2 Visual Verification Evidence

Industrial Synchronous and Asynchronous FIFO IP

Simulator: AMD Vivado XSim 2025.1

This gallery contains 11 representative screenshots selected from 24 captured UVM waveforms.

The original qualified regression results are preserved in release v1.2.0.

## Verification Qualification

| Metric | Result |
|---|---:|
| Main UVM regression runs | 26/26 PASS |
| Cumulative scoreboard check executions | 15,119,159 |
| Random sequence items | 520,000 |
| Reset injections | 1,968 |
| Defined functional coverage | 100% |
| SVA activation | 34/34 |
| CDC checker types exercised | 16/16 |
| Unexpected scoreboard mismatches | 0 |
| UVM errors and fatals in qualified regressions | 0 |

## Selected Simulation Waveforms

### Synchronous FIFO Functional Overview

Representative single-clock FIFO waveform showing control signals, data transfer and FIFO status.

![Synchronous FIFO Functional Overview](waveforms/01_U06_Sync_FIFO_Functional_Overview.png)

### Synchronous FIFO Write-Read Data Sequence

Zoomed transaction-level view of synchronous FIFO stimulus and data behavior.

![Synchronous FIFO Write-Read Data Sequence](waveforms/02_U06_Sync_FIFO_Write_Read_Data_Sequence.png)

### Synchronous FIFO Transaction Detail

Detailed clock-cycle view of FIFO transactions and associated control signals.

![Synchronous FIFO Transaction Detail](waveforms/03_U06_Sync_FIFO_Transaction_Detail.png)

### Asynchronous FIFO Dual-Clock Operation

Independent write and read clock domains with reset readiness and FIFO traffic.

![Asynchronous FIFO Dual-Clock Operation](waveforms/04_U07_Async_FIFO_Dual_Clock_Operation.png)

### Asynchronous FIFO Fill and Drain

Representative asynchronous FIFO occupancy transitions and write-read activity.

![Asynchronous FIFO Fill and Drain](waveforms/05_U07_Async_FIFO_Fill_And_Drain.png)

### Asynchronous FIFO Ordered Data Transfer

Zoomed read-write data activity under independent clock domains.

![Asynchronous FIFO Ordered Data Transfer](waveforms/06_U07_Async_FIFO_Ordered_Data_Transfer.png)

### Gray-Code Pointer Transitions

Internal binary and Gray-coded pointer signals used for asynchronous FIFO control.

![Gray-Code Pointer Transitions](waveforms/07_U07_Gray_Code_Pointer_Transitions.png)

### Two-Stage CDC Synchronization

Internal pointer synchronization stages across the write and read clock domains.

![Two-Stage CDC Synchronization](waveforms/08_U07_Two_Stage_CDC_Synchronization.png)

### Synchronous FIFO Reset and Recovery

Repeated reset activity followed by renewed FIFO transactions.

![Synchronous FIFO Reset and Recovery](waveforms/09_U09_Sync_FIFO_Reset_And_Recovery.png)

### Asynchronous FIFO Reset Synchronization

Global reset, local clock-domain resets and readiness signals during reset stress.

![Asynchronous FIFO Reset Synchronization](waveforms/10_U09_Async_FIFO_Reset_Synchronization.png)

### Asynchronous FIFO Post-Reset Recovery

Post-reset write-read activity and FIFO status recovery under independent clocks.

![Asynchronous FIFO Post-Reset Recovery](waveforms/11_U09_Async_FIFO_Post_Reset_Recovery.png)

## Original XSim Waveform Databases

These WDB files preserve the captured simulation data for offline inspection using Vivado XSim.

- [U06_Sync_FIFO_Functional.wdb](waveform_databases/U06_Sync_FIFO_Functional.wdb)
- [U07_Async_FIFO_Functional.wdb](waveform_databases/U07_Async_FIFO_Functional.wdb)
- [U09_Sync_FIFO_Reset_Stress.wdb](waveform_databases/U09_Sync_FIFO_Reset_Stress.wdb)
- [U09_Async_FIFO_Reset_Stress_And_Recovery.wdb](waveform_databases/U09_Async_FIFO_Reset_Stress_And_Recovery.wdb)

## Evidence Integrity

[SHA-256 integrity manifest](SHA256_MANIFEST.csv)

All selected screenshots and waveform databases are byte-for-byte copies of their original files.

## Scope and Limitations

- Waveforms are representative debug captures, not additional completed regression runs.
- Regression totals are supported by the original qualification reports.
- Formal verification remains deferred.
- SDF-annotated timing simulation is not claimed as completed.
- No production RTL, UVM source or FPGA bitstream was modified for this gallery.
- No additional FPGA validation is claimed.

## Offline Waveform Database Qualification

All four WDB files were successfully reopened and manually inspected in Vivado 2025.1.

- [Reopening instructions](offline_qualification/README.md)
- [Technical qualification report](offline_qualification/U12_OFFLINE_WDB_QUALIFICATION.md)
- [Verification records](offline_qualification/U12_offline_wdb_verification.csv)
- [Final qualification summary](offline_qualification/U12_final_summary.txt)
- [SHA256 evidence manifest](offline_qualification/U12_evidence_manifest.csv)
