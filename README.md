# Industrial-Grade Synchronous and Asynchronous FIFO IP

**Author:** Nikhil Raj

**Language:** SystemVerilog

**Tools:** AMD Vivado 2025.1, XSim

**Hardware:** Spartan-7 Boolean Board

**FPGA:** xc7s50csga324-1

## Overview

Reusable parameterized synchronous and asynchronous FIFO IP
with Gray-coded pointer synchronization, coordinated reset,
assertion-based verification, CDC constraints, Vivado IP
packaging and actual FPGA hardware validation.

## Key Features

- Parameterized data width and FIFO depth
- Synchronous FIFO with occupancy monitoring
- Configurable almost-full and almost-empty thresholds
- Non-power-of-two synchronous FIFO depths
- Simultaneous read and write operations
- Full-state replacement support
- Asynchronous FIFO with Gray-coded pointers
- Two-stage CDC synchronizers
- Reset-safe asynchronous FIFO wrapper
- Overflow and underflow detection
- Registered read-data interface
- Portable synthesis automation
- Reusable Vivado IP packages
- On-chip BIST and UART reporting

## Verification Results

| Verification | Result |
|---|---:|
| Synchronous parameter configurations | 10/10 PASS |
| Asynchronous parameter configurations | 8/8 PASS |
| Synchronous assertions activated | 18/18 |
| Asynchronous assertions activated | 16/16 |
| Packaged IP functional checks | 635,201 |
| Packaged IP functional errors | 0 |
| Packaged IP data comparisons | 65,000 |
| Packaged IP reset tests | 21 |
| Fresh source synthesis | 3/3 PASS |
| Portable CDC endpoints per hierarchy | 30/30 |

## Actual FPGA Hardware Results

| Metric | Result |
|---|---:|
| Successful hardware runs | 11/11 |
| Accepted FIFO write/read operations | 44,000,000 |
| Asynchronous internal data comparisons | 11,000,000 |
| Completed-run manual reset tests | 10/10 |
| Host UART field checks | 209/209 |

Hardware results were obtained using on-chip BIST
and host-side UART report verification.

## Physical Implementation

| Metric | Result |
|---|---:|
| Setup slack | +2.193 ns |
| Hold slack | +0.050 ns |
| Total negative slack | 0 ns |
| Total hold slack | 0 ns |
| DRC violations | 0 |
| Routing errors | 0 |
| LUTs | 1,301 |
| Flip-flops | 2,147 |

## Repository Structure

- reusable_ip/rtl : Production FIFO RTL
- reusable_ip/verification : Testbenches and assertions
- reusable_ip/constraints : Portable CDC constraints
- reusable_ip/scripts : Build automation
- reusable_ip/ip : Vivado IP packages
- reusable_ip/reports : Verification evidence
- reusable_ip/docs : Technical documentation
- hardware : Spartan-7 board implementation
- evidence : Actual hardware validation results

## Vivado IP Integration

Add reusable_ip/ip to the Vivado IP repository paths.
Refresh the IP Catalog and select the required FIFO.
Configure parameters and generate output products.
Apply and validate constraints for the target design.

For the synchronous packaged IP, explicitly configure
COUNT_WIDTH as ceil(log2(DEPTH+1)) and adjust thresholds.

## Hardware Demonstration

The supplied bitstream targets the Spartan-7 Boolean board.

UART configuration: 115200 baud, 8N1, no flow control.

Other FPGA boards require their own constraints,
implementation and hardware validation.

## Qualification Scope

Formal verification, SDF startup closure and optional
ILA timing closure remain outside the qualified scope.

The 44 million operation count includes accepted writes
and reads, not independent external payload comparisons.

See KNOWN_LIMITATIONS.txt for complete limitations.

## Author

Nikhil Raj

GitHub: https://github.com/nikhilraj0709-ops

## License

Pending author approval.

## Technical Documentation

- [Architecture](reusable_ip/docs/ARCHITECTURE.md)
- [Integration Guide](reusable_ip/docs/INTEGRATION_GUIDE.md)
- [Verification Guide](reusable_ip/docs/VERIFICATION_GUIDE.md)
- [Known Limitations](KNOWN_LIMITATIONS.txt)

## Reproducing the Results

### Requirements

- AMD Vivado 2025.1
- Spartan-7 device support
- XSim simulator
- Windows PowerShell

### Portable Source Build

Run from the repository root:

    & ".\reusable_ip\scripts\synthesis\build_fifo.ps1"

Review the build script parameters for the local
Vivado installation path.

### Reference Functional Simulation

Run from the repository root:

    & ".\reusable_ip\scripts\simulation\run_fifo_regression.ps1" -VivadoBin "C:\Path\To\Vivado\bin" -Test all

Expected reference results:

| Test | Checks | Errors |
|---|---:|---:|
| Synchronous FIFO | 103185 | 0 |
| Asynchronous FIFO | 123039 | 0 |
| Total | 226224 | 0 |

Both reference regressions passed through interactive
PowerShell execution.

Standalone PS1 execution was blocked by the local
Windows execution policy and remains unvalidated.

Do not weaken system security settings to run scripts.

### Release Qualification

The supplied hardware bitstream completed 11 successful
FPGA runs and 44 million accepted write/read operations.

Independent clean repository checkout validation
remains pending.

Original local engineering evidence is preserved.
Private paths and generated cache files are excluded
from public distribution.

## Independent GitHub Checkout Validation

The published repository was independently cloned and
validated using AMD Vivado 2025.1.

| Verification | Result |
|---|---:|
| Downloaded source files verified | 80/80 |
| Reference RTL synthesis modules | 3/3 PASS |
| Synchronous FIFO functional checks | 103,185 |
| Asynchronous FIFO functional checks | 123,039 |
| Total functional check executions | 226,224 |
| Functional errors | 0 |
| Pre/post simulation source integrity | PASS |
| Downloaded FPGA bitstream integrity | PASS |

These results demonstrate reference source-build and
functional-simulation reproducibility for the tested
Vivado configuration. They do not establish universal
FPGA compatibility or bit-identical board regeneration.

See KNOWN_LIMITATIONS.txt for the remaining engineering
limitations.

## Architecture Diagrams

The following conceptual diagrams illustrate the FIFO
architecture, clock-domain crossings, reset strategy
and FPGA validation system.

### 1. Synchronous FIFO Architecture

![Synchronous FIFO](reusable_ip/docs/sync_fifo_architecture.svg)

### 2. Asynchronous FIFO Architecture

![Asynchronous FIFO](reusable_ip/docs/async_fifo_architecture.svg)

### 3. CDC and Reset Engineering

![CDC and Reset](reusable_ip/docs/fifo_cdc_reset_architecture.svg)

### 4. FPGA Hardware Validation Architecture

![FPGA Validation](reusable_ip/docs/fifo_fpga_validation_architecture.svg)

These diagrams are conceptual illustrations, not
tool-generated synthesized netlist schematics.

<!-- ENGINEERING_V1_1_START -->

## Engineering Evidence Update - v1.1.0 Candidate

The expanded engineering evidence includes:

- 223,575 functional scoreboard checks.
- 34 activated SystemVerilog assertions.
- Zero reported scoreboard and assertion failures.
- 100% defined functional coverage.
- 44 million accepted FPGA FIFO read/write operations.
- 11 successful hardware runs.
- 10 successful hardware reset regression runs.
- Original FPGA BIST timing closure.
- Manual diagnostic FPGA bitstream.
- CDC and physical implementation reports.
- Documented engineering limitations.

### Detailed Evidence

- [Consolidated verification results](evidence/engineering_v1_1/VERIFICATION_RESULTS.md)
- [Engineering evidence directory](evidence/engineering_v1_1/)
- [Evidence integrity manifest](evidence/engineering_v1_1/evidence_manifest.csv)
- [Qualification scope](evidence/engineering_v1_1/README.md)

The original v1.0.0 release is preserved.

UVM, formal verification, SDF timing startup closure,
experimental ILA hold closure and additional hardware
qualification remain separate engineering milestones.

<!-- ENGINEERING_V1_1_END -->

<!-- FIFO_VISUAL_EVIDENCE_START -->

## Visual Verification and FPGA Validation

The visual evidence collection contains 65
SHA-256 verified captures:

- 20 Vivado simulation screenshots.
- 45 actual Spartan-7 FPGA board photographs.

### Synchronous FIFO Functional Verification

![Synchronous FIFO waveform](evidence/visual_validation/simulation/00_sync_fifo_functional_waveform_01.webp)

### Synchronous FIFO Assertion Results

![Synchronous FIFO verification](evidence/visual_validation/simulation/07_sync_fifo_verification_summary.webp)

### Asynchronous FIFO Functional Verification

![Asynchronous FIFO waveform](evidence/visual_validation/simulation/08_async_fifo_functional_waveform_01.webp)

### Asynchronous FIFO Verification Summary

![Asynchronous FIFO results](evidence/visual_validation/simulation/12_async_fifo_verification_summary.webp)

### Asynchronous FIFO Assertions

![Asynchronous FIFO assertions](evidence/visual_validation/simulation/15_async_fifo_assertion_results.webp)

### Reset Synchronization

![Reset synchronizer waveform](evidence/visual_validation/simulation/16_reset_synchronizer_waveform_01.webp)

### Actual Spartan-7 FPGA Hardware

![Physical FPGA board](evidence/visual_validation/fpga_board/33_fpga_physical_board_setup.webp)

### Manual FIFO Hardware Observations

| Board observation | Photograph |
|---|---|
| Display 0000 0001 | ![Observation](evidence/visual_validation/fpga_board/25_fpga_display_0000_0001.webp) |
| Display 0000 0010 | ![Observation](evidence/visual_validation/fpga_board/32_fpga_display_0000_0010.webp) |
| Display 00FF 000F | ![Observation](evidence/visual_validation/fpga_board/36_fpga_display_00FF_000F.webp) |
| Display 007E 0000 | ![Observation](evidence/visual_validation/fpga_board/57_fpga_display_007E_0000_status_leds.webp) |

Photographs include intermediate diagnostic states.
Display readings alone do not establish a test PASS.

### Complete Visual Evidence

- [Full gallery - all 65 images](evidence/visual_validation/README.md)
- [Simulation screenshots](evidence/visual_validation/simulation/)
- [FPGA board photographs](evidence/visual_validation/fpga_board/)
- [Image integrity manifest](evidence/visual_validation/manifest.csv)
- [Engineering verification reports](evidence/engineering_v1_1/VERIFICATION_RESULTS.md)

<!-- FIFO_VISUAL_EVIDENCE_END -->

<!-- FIFO_VIDEO_EVIDENCE_START -->

## Actual FPGA Hardware Demonstration Videos

Two original FPGA hardware demonstration recordings
are available below.

| Demonstration | Video |
|---|---|
| FPGA Hardware Demonstration 01 | [Watch Video 01](evidence/visual_validation/hardware_demonstration/fifo_fpga_demonstration_01.mp4) |
| FPGA Hardware Demonstration 02 | [Watch Video 02](evidence/visual_validation/hardware_demonstration/fifo_fpga_demonstration_02.mp4) |

[Video documentation and integrity manifest](evidence/visual_validation/hardware_demonstration/README.md)

<!-- FIFO_VIDEO_EVIDENCE_END -->

---

## UVM 1.2 Verification - v1.2.0

The FIFO IP includes a structured SystemVerilog UVM
verification environment with transaction-level stimulus,
active/passive agents, independent-clock monitoring,
reference scoreboards and reset-aware verification.

| Qualification metric | Result |
|---|---:|
| Cumulative UVM scoreboard checks | 15,119,159 |
| Main regression runs | 26/26 PASS |
| Reset injections | 1,968 |
| Reset-regression randomized items | 240,000 |
| Defined functional coverage | 100% |
| Combined SVA activation | 34/34 |
| CDC procedural check types | 16/16 |
| Qualified regression UVM errors/fatals | 0 |
| Physical FPGA read/write operations | 44 million |

### Verification resources

- [UVM source code](uvm/)
- [Verification architecture](docs/UVM_VERIFICATION.md)
- [Detailed verification results](docs/UVM_RESULTS.md)
- [Qualification evidence](evidence/uvm/)
- [Regression runner](scripts/uvm/run_uvm_regression.ps1)

Simulation check executions and physical FPGA operations
are separate metrics.

Formal verification is deferred. Existing SDF timing
simulation limitations remain documented. The project
is not represented as commercially production-certified IP.

## UVM Visual Verification Evidence

The UVM 1.2 verification environment is supported by
selected simulation waveforms and original XSim
waveform databases.

### Synchronous FIFO

![Synchronous FIFO functional overview](evidence/uvm_visual/waveforms/01_U06_Sync_FIFO_Functional_Overview.png)

### Asynchronous FIFO

![Asynchronous FIFO dual-clock operation](evidence/uvm_visual/waveforms/04_U07_Async_FIFO_Dual_Clock_Operation.png)

### Gray-Code CDC Synchronization

![Two-stage CDC synchronization](evidence/uvm_visual/waveforms/08_U07_Two_Stage_CDC_Synchronization.png)

### Reset-Stress Verification

![Asynchronous FIFO reset synchronization](evidence/uvm_visual/waveforms/10_U09_Async_FIFO_Reset_Synchronization.png)

[View the complete UVM visual evidence gallery](evidence/uvm_visual/README.md)

The gallery includes 11 selected screenshots, four
original WDB files, technical captions and a SHA-256
integrity manifest.

These representative captures supplement the
qualification reports published in release v1.2.0.

## Offline UVM Waveform Database Qualification

All four archived XSim waveform databases were manually reopened and inspected using AMD Vivado 2025.1.

| Waveform database | Offline reopening |
|---|---|
| U06 Synchronous FIFO Functional | PASS |
| U07 Asynchronous FIFO Functional | PASS |
| U09 Synchronous FIFO Reset Stress | PASS |
| U09 Asynchronous FIFO Reset Recovery | PASS |

- [Waveform gallery](evidence/uvm_visual/README.md)
- [Offline reopening guide](evidence/uvm_visual/offline_qualification/README.md)
- [Offline qualification report](evidence/uvm_visual/offline_qualification/U12_OFFLINE_WDB_QUALIFICATION.md)
- [Verification records](evidence/uvm_visual/offline_qualification/U12_offline_wdb_verification.csv)

Offline waveform inspection is separate from regression execution.
No production RTL, UVM source or FPGA bitstream was modified.
Formal verification remains deferred and SDF timing simulation remains incomplete.
