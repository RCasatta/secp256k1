# Autonomous Optimization Loop for libsecp256k1

This directory contains an autonomous optimization system inspired by autoresearch frameworks. The system continuously experiments with code optimizations to improve Schnorr signature verification performance.

## Overview

The autoresearch loop:
1. Uses an AI agent to propose code optimizations
2. Automatically tests each change
3. Benchmarks the performance
4. Keeps improvements, reverts regressions
5. Logs all results for analysis

**Fitness Metric:** Schnorr signature verification time (microseconds)

**Baseline:** ~34 μs per signature (~29,000 signatures/sec)

## Quick Start

```bash
# 1. Create a branch for experiments
git checkout -b autoresearch

# 2. Establish baseline
python3 run_bench.py > baseline.json
jq . baseline.json

# 3. Start the autonomous loop
./agent_loop.sh

# Or limit to N iterations
MAX_ITERATIONS=100 ./agent_loop.sh

# Or use a different AI command
AI_COMMAND="opencode --model llama.cpp/default-model" ./agent_loop.sh
```

## Files

- **`agent_loop.sh`** - Main automation loop
- **`run_bench.py`** - Benchmark runner that extracts performance metrics
- **`program.md`** - Instructions and constraints for the AI agent
- **`results.tsv`** - Log of all optimization attempts (created automatically)
- **`.best_time`** - Current best benchmark time in microseconds
- **`.iteration_count`** - Current iteration number

## How It Works

### Loop Flow

```
┌─────────────────────────────────────────┐
│ 1. AI proposes optimization             │
│    (reads program.md for instructions)  │
└────────────┬────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────┐
│ 2. Run full test suite                  │
│    (207 tests must pass)                │
└────────────┬────────────────────────────┘
             │
         Pass│    Fail
             ▼       │
┌─────────────────────────┐               │
│ 3. Benchmark            │               │
│    schnorrsig_verify    │               │
└────────┬────────────────┘               │
         │                                 │
         ▼                                 ▼
┌──────────────────┐            ┌──────────────────┐
│ 4a. Improvement? │            │ 4b. Revert       │
│   YES: Keep      │            │     commit       │
│   NO:  Revert    │            │                  │
└──────────────────┘            └──────────────────┘
         │                                 │
         └─────────────┬───────────────────┘
                       │
                       ▼
             ┌──────────────────┐
             │ 5. Log result    │
             │    to results.tsv│
             └─────────┬────────┘
                       │
                       ▼
                 (loop continues)
```

### Safety Mechanisms

1. **Test Gate**: All 207 tests must pass before benchmarking
2. **Automatic Revert**: Any regression reverts the commit immediately
3. **Iteration Limit**: Default 1000 iterations (configurable)
4. **Constraint Enforcement**: `program.md` specifies hard constraints

### Constraints

The AI must respect these constraints (enforced by testing):
- ✅ Maintain constant-time properties (no timing side-channels)
- ✅ Preserve correctness (all tests pass)
- ✅ C89 compatible (plus uint64_t)
- ✅ Zero dependencies
- ✅ No API changes
- ✅ No floating point
- ✅ Portable code

## Manual Benchmark

To run the benchmark manually:

```bash
# Run once
python3 run_bench.py

# Pretty print results
python3 run_bench.py | jq .

# Extract just the time
python3 run_bench.py | jq -r '.time_us'

# Run the benchmark directly
cmake -B build -DSECP256K1_BUILD_BENCHMARK=ON
cmake --build build
./build/bin/bench schnorrsig_verify

# Custom iteration count
SECP256K1_BENCH_ITERS=50000 ./build/bin/bench schnorrsig_verify
```

## Results Analysis

View the optimization history:

```bash
# View all results
column -t results.tsv

# Count improvements
grep "improved" results.tsv | wc -l

# Show successful optimizations only
grep "improved" results.tsv

# Plot improvement over time (requires gnuplot)
awk -F'\t' 'NR>1 && $4=="improved" {print $7, $2}' results.tsv | gnuplot -p -e "plot '-' with linespoints"

# Calculate total improvement
BASELINE=$(head -2 results.tsv | tail -1 | cut -f2)
BEST=$(cat .best_time)
echo "scale=2; (($BASELINE - $BEST) / $BASELINE) * 100" | bc
```

## Optimization Ideas

The system explores optimizations like:

**Quick Wins:**
- Inline hints (`SECP256K1_INLINE`)
- Eliminating redundant computations
- Better instruction scheduling

**Medium Complexity:**
- Algorithm improvements (window sizes, precomputation)
- Cache-friendly data layouts
- Reduced branching in hot paths

**Advanced:**
- Specialized code paths
- Better exploitation of instruction-level parallelism
- Mathematical optimizations in field/scalar arithmetic

## Example Session

```bash
$ git checkout -b autoresearch
Switched to a new branch 'autoresearch'

$ python3 run_bench.py > baseline.json
Building: cmake -B build -DSECP256K1_ENABLE_MODULE_SCHNORRSIG=ON...
Running: ./build/bin/bench schnorrsig_verify

$ jq . baseline.json
{
  "time_us": 34.2,
  "time_ns": 34200.0,
  "signatures_per_sec": 29239.766081871345,
  "status": "success",
  "commit": "a1b2c3d",
  "changed_files": [],
  "returncode": 0
}

$ MAX_ITERATIONS=10 ./agent_loop.sh
=========================================
secp256k1 Autonomous Optimization Loop
=========================================
Optimizing: Schnorr signature verification
Current best time: 34.2 μs
Starting at iteration: 0
Max iterations: 10

==========================================
Iteration 1
==========================================
Calling claude to make optimization...
[AI analyzes code and makes a change]

Running tests...
Tests passed!

Running benchmark...

Results:
  Previous best: 34.2 μs
  New time:      34.0 μs
  Change:        0.5848%
  Throughput:    29411.76 sig/sec

🎉 IMPROVEMENT! Keeping commit.

[... continues for 10 iterations ...]

Optimization loop completed!
Final best time: 33.7 μs
Total iterations: 10
Results saved to results.tsv
```

## Configuration

Environment variables:

- **`MAX_ITERATIONS`** - Maximum iterations (0 = unlimited, default: 1000)
- **`AI_COMMAND`** - AI command to use (default: "claude")
- **`SECP256K1_BENCH_ITERS`** - Benchmark iterations (default: 20000)

## Troubleshooting

**Benchmark fails to parse:**
```bash
# Check the raw output
cat run.log

# Run benchmark directly
./build/bin/bench schnorrsig_verify
```

**Tests fail:**
```bash
# Run tests with verbose output
ctest --test-dir build --output-on-failure --verbose

# Run specific test
./build/tests
```

**AI makes no changes:**
- The AI might not find optimization opportunities
- Try providing more context in program.md
- Manually seed an optimization idea

**Build fails:**
```bash
# Clean build
rm -rf build
cmake -B build
cmake --build build
```

## Safety Notes

This is experimental code optimization. The system:
- ✅ Always runs full test suite before accepting changes
- ✅ Automatically reverts failing changes
- ✅ Maintains constant-time guarantees through testing
- ⚠️  Should be reviewed before merging to production
- ⚠️  May introduce subtle bugs not caught by tests

**Recommendation:** Review all successful optimizations manually before using in production.

## Integration with Development

```bash
# Review improvements on branch
git log --oneline

# Cherry-pick specific optimizations
git checkout master
git cherry-pick <commit-hash>

# Create PR with improvements
gh pr create --title "Performance improvements from autoresearch"

# Compare with baseline
git diff autoresearch master -- src/
```

## References

- Original autoresearch framework: https://github.com/karpathy/autoresearch
- Similar implementation: `/home/casatta/git/bitcoin_slices/agent_loop.sh`
- libsecp256k1 docs: https://github.com/bitcoin-core/secp256k1

## Future Improvements

- [ ] Add profiling integration (perf, flamegraph)
- [ ] Multi-metric optimization (verify + sign)
- [ ] Pareto frontier tracking (speed vs code size)
- [ ] Automatic documentation of successful optimizations
- [ ] A/B testing across different CPUs
- [ ] Integration with CI/CD for regression testing
