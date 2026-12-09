# Industrial FIFO IP

Reusable SystemVerilog FIFO modules.

## Modules

- sync_fifo
- async_fifo
- reset_synchronizer
- async_fifo_reset_safe

## Integration requirements

The synchronous FIFO supports parameterized data width
and depth, including non-power-of-two depths.

The asynchronous FIFO requires power-of-two depth
and coordinated reset of both clock domains.

The reset-safe wrapper provides local reset
synchronization and cross-domain readiness gating.

Target-specific CDC constraints must be applied
and reviewed during physical implementation.

## Validation status

The original Spartan-7 hardware build completed
44,000,000 accepted write/read operations with
zero reported hardware errors.

The ILA-enhanced candidate is excluded because
its hold timing did not close.

Formal verification and SDF startup closure
remain outstanding.

This is a release staging package.
Portable regression, Vivado IP packaging and
clean-build verification remain pending.
