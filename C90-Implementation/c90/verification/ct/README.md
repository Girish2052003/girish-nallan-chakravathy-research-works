# Dynamic checks with marked private inputs

The drivers run C90 programs under Valgrind Memcheck. They exercise single executions with the supplied public fixtures. The [core driver](trace.c) uses the small test field. The [checked-interface driver](full.c) also supports each production-size profile.

Run from this directory with GCC, development headers for Valgrind 3.24.0, a supported Linux loader and its matching debug symbols.

```sh
sh run.sh
sh full.sh 0
sh full.sh 128
sh full.sh 192
sh full.sh 256
```

Run `sh replay.sh memcheck` from the package root to repeat all four checked exchanges with output comparisons. The last three runs can take hours. The checked driver first confirms that it is actually running under Valgrind. It marks each copied provider output undefined, then makes the Boolean success result and the returned public key or ciphertext defined at the call boundary. In particular it does not mark the secret key public between generation and use. It marks the active secret key bytes undefined again before decapsulation. The subsequent result check makes the key bytes defined before comparing them to the published values. A completed run checks both callback counts, the public key, the secret key, the full ciphertext and both parties’ shared keys.

A detected Memcheck error ends the checked driver with status 89. Undefined-value tracking can detect a conditional jump or memory access influenced by a marked byte on an exercised path. It may lose dependencies. No timing distribution is measured. The test does not certify constant time, cache behavior, speculative execution, operand-dependent latency or erasure of compiler-generated copies.

The recorded checked runs use `-O3` with the compiler and Valgrind versions printed in each log. Only the small case enables `CH_TEST_TINY`. These builds include test instrumentation and debug information. See the [object analysis](../trace/README.md) for conditional claims on different, pinned build artifacts. The scripts accept `CPPFLAGS`, `LDFLAGS` and `VGOPTION` so local Valgrind header, loader and debug-symbol paths can be specified.
