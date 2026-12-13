# Consolidated Engineering Results

## Functional Verification

| Metric | Result |
|---|---:|
| Synchronous scoreboard checks | 100,536 |
| Asynchronous scoreboard checks | 123,039 |
| Combined scoreboard checks | 223,575 |
| Reported scoreboard errors | 0 |
| Synchronous assertions activated | 18/18 |
| Asynchronous assertions activated | 16/16 |
| Combined assertions activated | 34/34 |
| Reported assertion failures | 0 |
| Defined functional coverage | 100% |
| Random synchronous cycles | 20,000 |
| Random asynchronous write cycles | 20,000 |
| Random asynchronous read cycles | 20,000 |

## Actual FPGA Hardware Validation

| Metric | Result |
|---|---:|
| Accepted FIFO write/read operations | 44,000,000 |
| Successful hardware runs | 11/11 |
| Hardware reset regression | 10/10 |
| Asynchronous internal data comparisons | 11,000,000 |
| Host UART field checks | 209/209 |

## Physical Implementation

| Design | WNS | WHS |
|---|---:|---:|
| Original FPGA BIST | +2.193 ns | +0.050 ns |
| Manual diagnostic design | +3.824 ns | +0.097 ns |
| Experimental ILA design | +1.347 ns | -0.030 ns |

The experimental ILA design has an unresolved hold
timing violation and is not a qualified release build.

## Qualification Boundaries

- Functional coverage refers to defined coverage bins.
- Functional coverage is not equivalent to code coverage.
- Hardware operation counts include accepted writes and reads.
- Post-route functional simulation is distinct from SDF timing simulation.
- Historical reports may include unsuccessful investigations.
- Manual hardware photographs require separate evidence reconciliation.
- UVM and formal verification are not yet established.
- Independent-clock physical validation remains open.
- This is an engineering evidence update, not full production sign-off.
