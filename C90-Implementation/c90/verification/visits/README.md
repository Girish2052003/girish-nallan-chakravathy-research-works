# Availability witnesses for fixed known-answer tests

The three text records are outputs of instrumented deterministic KATs. They contain private test exponents. Never collect or publish this trace for real keys.

## Replay

1. Run `python3 -IBS replay.py` from this directory with a C90 compiler on PATH. Set `CC` to an alternative compiler executable if needed. A single profile can be selected with `python3 -IBS replay.py 128`. The script verifies the reviewed `action.c` hash, inserts temporary probes and assertions, compiles in a temporary directory, runs the standard KAT and compares each complete record byte-for-byte. The optional `--record` argument replaces the requested records after successful runs.
2. Run `./check.sh` after preparing the Lean and Mathlib environment under `assurance/formal`. `witness.py` reads the stored observations, checks their dimensions and emits 33 pairs of Lean theorems. The script checks this generated source with the Lean kernel. No trace-generation run is needed for this second step.

Each block contains the profile and starting exponents, the ordered availability bits in 56 rounds, then a batch count and final status. There are eleven action calls per profile. A bit is set when the kernel coordinates and candidate denominator pass the three nonzero tests. Instrumentation checks the actual slot choice against that bit and the residual exponent. Other assertions cover intermediate scalar multiplication returns, initial carrier tests and successful curve normalization on these inputs.

`Witness.lean` links the mask counts and exponent ranges to the signed accumulator model. `Reconstruct.lean` proves that the scheduled replay counts each admissible set bit and that an accepted record gives the requested accumulated group element for arbitrary starting elements and degree assignments. Each generated `*_pass` theorem checks the stored rows and each `*_replay` theorem applies the reconstruction proof, including the screen against visits outside the allowed prefixes.

These results depend on the trace capture and encoding matching the executions. They cover these fixed inputs. They give no failure probability bound or general completion theorem for the C action. Instrumented execution reveals test-dependent values and must stay outside the production path.
