# UVM Verification Results - v1.2.0

## Main regression results

| Stage | Runs | Scoreboard checks |
|---|---:|---:|
| U04 Monitor/scoreboard integration | 1 | 196,414 |
| U05 Environment integration | 1 | 158,371 |
| U06 Synchronous regression | 5 | 3,037,949 |
| U07 Asynchronous regression | 9 | 4,672,031 |
| U09 Synchronous reset stress | 3 | 1,940,584 |
| U09 Asynchronous reset stress | 9 | 5,113,810 |
| Total | 28 | 15,119,159 |

The main U06, U07 and U09 regression matrix passed
26 out of 26 runs.

All listed scoreboard check counts are cumulative check
executions, not unique test cases.

U08 repeated regression seeds are excluded from this
aggregate to avoid counting those repeated runs again.

## Reset qualification

| Metric | Result |
|---|---:|
| Synchronous reset injections | 492 |
| Asynchronous reset injections | 1,476 |
| Total reset injections | 1,968 |
| Randomized reset-regression items | 240,000 |
| Dedicated recovery tests | 780 |
| Reset occupancy levels | 17/17 |
| Reset scoreboard checks | 7,054,394 |
| Scoreboard mismatches | 0 |
| UVM errors | 0 |
| UVM fatals | 0 |

## Reset data accounting

Synchronous FIFO:

28,684 accepted writes =
26,398 accepted reads + 2,286 discarded words.

Asynchronous FIFO:

68,186 accepted writes =
57,539 accepted reads + 10,647 discarded words.

Combined:

96,870 accepted writes =
83,937 accepted reads + 12,933 discarded words.

Final reference queue occupancy: zero.

## Functional coverage and assertions

- Defined synchronous functional coverage: 100%.
- Defined asynchronous write/read coverage: 100%.
- Combined SVA activation: 34/34.
- Assertion failures: zero.
- CDC procedural check types: 16/16.
- U08 CDC check executions: 503,289.
- U08 CDC errors: zero.

These results do not imply exhaustive state-space
coverage or formal verification.

## Existing physical FPGA validation

- 44 million accepted FIFO read/write operations.
- 11/11 qualified hardware runs.
- Qualified BIST timing closure: PASS.
- Production RTL and bitstreams unchanged.

Hardware operations are reported independently of
simulation scoreboard check executions.

## Evidence

See evidence/uvm for qualification summaries, regression
CSV files, source hashes and supporting simulation logs.

Historical recovery and diagnostic logs may include
earlier unsuccessful attempts. The qualified summaries
and main regression audit identify the accepted results.
