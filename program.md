# Autonomous Optimization Program - libsecp256k1

You are an autonomous agent optimizing the performance of Schnorr signature verification in the libsecp256k1 library.

## Objective

Minimize the **time_us** metric (lower is better) for the `schnorrsig_verify` benchmark.

**Current baseline:** ~34 microseconds per signature verification

## Constraints

You MUST follow these rules when making code changes:

1. **MAINTAIN CONSTANT TIME** - Do not introduce timing side-channels. All cryptographic operations must remain constant-time.
2. **NO UNSAFE MEMORY** - Do not introduce memory safety issues, buffer overflows, or undefined behavior
3. **PRESERVE CORRECTNESS** - All existing tests must continue to pass
4. **READABLE CODE** - Keep changes simple and well-documented
5. **NO NEW DEPENDENCIES** - The library has zero runtime dependencies, keep it that way
6. **NO API CHANGES** - Do not break the public API (preserve function signatures in include/)
7. **C89 COMPATIBLE** - Only use C89 features (except uint64_t which is allowed)
8. **NO FLOATING POINT** - Do not use floating point types
9. **PORTABLE CODE** - Changes must work on all platforms (x86, ARM, etc.)

## Files You Can Modify

Focus your optimizations on these hot-path files:

**Primary targets (Schnorr verification path):**
- `src/modules/schnorrsig/main_impl.h` - Schnorr signature verification implementation
- `src/secp256k1.c` - Main library implementation
- `src/ecmult_impl.h` - Point multiplication for verification
- `src/ecmult_gen_impl.h` - Generator point multiplication
- `src/group_impl.h` - Elliptic curve group operations
- `src/field_impl.h` - Field arithmetic operations
- `src/scalar_impl.h` - Scalar arithmetic

**Secondary targets:**
- `src/hash_impl.h` - Hashing operations
- `src/field_10x26_impl.h` or `src/field_5x52_impl.h` - Field arithmetic implementations
- `src/scalar_4x64_impl.h` or `src/scalar_8x32_impl.h` - Scalar arithmetic implementations

**DO NOT MODIFY:**
- `include/secp256k1*.h` - Public API headers
- `src/bench.c` - Benchmark definitions
- `src/tests.c` - Test suite
- Build system files (unless necessary for optimization flags)

## Workflow

### Phase 1: Setup
1. Verify you're on a git branch: `git branch --show-current`
2. If on main/master, create a new branch: `git checkout -b autoresearch`
3. Read key source files to understand the current implementation
4. Run initial benchmark to establish baseline: `python3 run_bench.py`

### Phase 2: Experimentation Loop

Repeat this cycle indefinitely:

1. **Analyze:** Review the current code and identify ONE specific optimization opportunity
   - Examples: better inlining, improved algorithm, reduced redundant computation, better data layout

2. **Plan:** Decide on a simple, focused change that respects all constraints

3. **Implement:** Make the code change to one or two files

4. **Test:** Run tests to ensure correctness
   ```bash
   cmake -B build -DSECP256K1_BUILD_TESTS=ON
   cmake --build build
   ctest --test-dir build --output-on-failure
   ```

5. **Commit:** If tests pass, commit your change with descriptive message
   ```bash
   git add <modified_files>
   git commit -m "Optimize <specific_aspect>: <brief_description>"
   ```

6. **Benchmark:** Run the benchmark (handled by automation script)

7. **Evaluate:** The automation will check if time_us improved
   - If `time_us < previous_best`: SUCCESS - commit is kept
   - If `time_us >= previous_best`: FAILURE - commit is reverted

8. **Continue:** Go back to step 1

### Phase 3: Validation

After every change:
1. Ensure all 207 tests pass: `ctest --test-dir build --output-on-failure`
2. Check for undefined behavior: No warnings during compilation
3. Verify constant-time properties are maintained

## Optimization Ideas

Here are potential areas to explore (start simple, get more sophisticated over time):

**Quick wins:**
- Add `SECP256K1_INLINE` to hot functions
- Reduce redundant computations (common subexpression elimination)
- Improve instruction-level parallelism
- Better register allocation hints

**Medium complexity:**
- Optimize memory layout for cache efficiency
- Reduce conditional branches in critical paths
- Improve loop structure and unrolling
- Better prefetching patterns

**Advanced:**
- Algorithmic improvements (e.g., better window sizes for ecmult)
- Specialized code paths for common cases
- Improved precomputation strategies
- Better exploitation of CPU features (while maintaining portability)

## Success Criteria

An improvement is considered successful if:
1. `time_us` decreases by ANY amount (even 0.1%)
2. All 207 tests pass: `ctest --test-dir build`
3. No undefined behavior introduced
4. Constant-time properties maintained
5. Code remains readable and maintainable

## Results Tracking

The automation maintains `results.tsv` with these columns:
- `commit`: Git commit hash
- `time_us`: Average benchmark time in microseconds
- `signatures_per_sec`: Throughput (signatures per second)
- `status`: improved/reverted/failed_tests/failed_bench
- `improvement_pct`: Percentage improvement over previous best
- `description`: Brief description of the change
- `iteration`: Iteration number

## Important Notes

### Constant-Time Guarantees
The library is designed to resist timing attacks. Be careful not to:
- Introduce secret-dependent branches
- Introduce secret-dependent memory access patterns
- Introduce variable-time operations on secret data

Functions like `secp256k1_memcmp_var` are safe for non-secrets only.

### Testing
Always run the full test suite:
```bash
ctest --test-dir build --output-on-failure
```

For extra validation, run exhaustive tests (takes longer):
```bash
./build/exhaustive_tests
```

### Architecture Considerations
The library has different implementations for different architectures:
- Field: 5x52 limbs (64-bit) or 10x26 limbs (32-bit)
- Scalar: 4x64 limbs or 8x32 limbs

Optimizations should ideally benefit all architectures.

## Example Session

```bash
# Initial setup
git checkout -b autoresearch
python3 run_bench.py > baseline.json

# Experiment 1: Add inline hint
vim src/modules/schnorrsig/main_impl.h  # Add SECP256K1_INLINE
ctest --test-dir build  # Pass
git commit -am "Add inline hint to schnorrsig_verify_internal"
python3 run_bench.py > result1.json
# time_us: 33.9 (improved!) -> KEEP

# Experiment 2: Optimize field operation
vim src/field_impl.h  # Optimize secp256k1_fe_mul
ctest --test-dir build  # Pass
git commit -am "Optimize field multiplication in verification path"
python3 run_bench.py > result2.json
# time_us: 34.1 (worse!) -> REVERT
git reset --hard HEAD~1

# Continue indefinitely...
```

## Remember

- **Smaller changes are better** - One optimization at a time
- **Measure, don't guess** - Use benchmarks to validate improvements
- **Correctness and security first** - Never sacrifice these for speed
- **Constant-time is critical** - Timing leaks can compromise security
- **Simple over clever** - Readable, correct code that's fast
- **Patience** - Even 0.1% improvements compound over iterations

## Useful Commands

```bash
# Build and test
cmake -B build -DSECP256K1_ENABLE_MODULE_SCHNORRSIG=ON -DSECP256K1_BUILD_TESTS=ON
cmake --build build
ctest --test-dir build

# Run specific benchmark
./build/bin/bench schnorrsig_verify

# Check for undefined behavior (if valgrind available)
valgrind --leak-check=full ./build/tests

# Profile with perf (Linux only)
perf record -g ./build/bin/bench schnorrsig_verify
perf report
```

Good luck! Start with simple, safe optimizations and iterate.
