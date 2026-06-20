# project_files/

This directory holds the **generated Vivado project** and is intentionally empty
in version control.

Everything Vivado produces here — `hash8.xpr`, `hash8.runs/`, `hash8.cache/`,
`hash8.sim/`, checkpoints and the bitstream — is reproducible from the sources
in `rtl/`, `constraints/`, `sim/` and `scripts/`. Committing it would add
hundreds of megabytes of churn and, worse, would let a stale incremental
checkpoint mask a source change.

Rebuild it from scratch with:

```bash
vivado -mode batch -source scripts/create_project.tcl
```

The script passes `-force` to `create_project`, so re-running it always starts
from a clean state.

After a successful build the bitstream is at:

```
project_files/hash8.runs/impl_1/hash8_board_top.bit
```
