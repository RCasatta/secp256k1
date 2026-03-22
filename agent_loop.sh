#!/usr/bin/env bash
# Autonomous optimization loop for libsecp256k1
# Optimizes Schnorr signature verification performance

set -e

# Configuration
RESULTS_FILE="results.tsv"
BEST_TIME_FILE=".best_time"
ITERATION_COUNT_FILE=".iteration_count"
MAX_ITERATIONS=${MAX_ITERATIONS:-1000}  # Safety limit, set to 0 for unlimited
AI_COMMAND=${AI_COMMAND:-"claude"}  # Can be changed to other AI commands

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Initialize results file if it doesn't exist
if [ ! -f "$RESULTS_FILE" ]; then
    echo -e "commit\ttime_us\tsignatures_per_sec\tstatus\timprovement_pct\tdescription\titeration" > "$RESULTS_FILE"
    echo "Created $RESULTS_FILE"
fi

# Get initial baseline if needed
if [ ! -f "$BEST_TIME_FILE" ]; then
    echo "Establishing baseline..."
    if ! python3 run_bench.py > baseline.json; then
        echo -e "${RED}Failed to establish baseline. Make sure the code compiles.${NC}"
        exit 1
    fi
    BASELINE_TIME=$(jq -r '.time_us' baseline.json)
    if [ "$BASELINE_TIME" = "null" ] || [ -z "$BASELINE_TIME" ]; then
        echo -e "${RED}Could not extract baseline time. Check baseline.json${NC}"
        exit 1
    fi
    echo "$BASELINE_TIME" > "$BEST_TIME_FILE"
    echo "Baseline: ${BASELINE_TIME} μs"
fi

# Initialize iteration counter
if [ ! -f "$ITERATION_COUNT_FILE" ]; then
    echo "0" > "$ITERATION_COUNT_FILE"
fi

BEST_TIME=$(cat "$BEST_TIME_FILE")
ITERATION=$(cat "$ITERATION_COUNT_FILE")

echo -e "${BLUE}=========================================${NC}"
echo -e "${BLUE}secp256k1 Autonomous Optimization Loop${NC}"
echo -e "${BLUE}=========================================${NC}"
echo "Optimizing: Schnorr signature verification"
echo "Current best time: ${BEST_TIME} μs"
echo "Starting at iteration: ${ITERATION}"
echo "Max iterations: ${MAX_ITERATIONS}"
echo "AI command: ${AI_COMMAND}"
echo ""

# Main loop
while true; do
    ITERATION=$((ITERATION + 1))
    echo "$ITERATION" > "$ITERATION_COUNT_FILE"

    # Check iteration limit
    if [ "$MAX_ITERATIONS" -gt 0 ] && [ "$ITERATION" -gt "$MAX_ITERATIONS" ]; then
        echo -e "${YELLOW}Reached maximum iterations ($MAX_ITERATIONS). Stopping.${NC}"
        break
    fi

    echo ""
    echo -e "${BLUE}=========================================="
    echo "Iteration $ITERATION"
    echo "==========================================${NC}"

    # Store current commit for potential revert
    PREV_COMMIT=$(git rev-parse HEAD)

    # Call AI to make an optimization
    echo "Calling $AI_COMMAND to make optimization..."

    PROMPT="You are in iteration $ITERATION of autonomous optimization.

Current best benchmark time: $BEST_TIME microseconds

Read the program.md file for complete instructions, then:
1. Analyze the current code and identify ONE optimization opportunity
2. Make a simple, focused change (respecting all constraints in program.md)
3. Run tests: nix develop -c bash -c 'cmake -B build && cmake --build build && ctest --test-dir build --output-on-failure'
4. If tests pass, commit your change with a descriptive message
5. DO NOT run the benchmark yourself - the automation script will handle it

CRITICAL: Maintain constant-time properties. Do not introduce timing side-channels.

Focus on one small, measurable improvement in the Schnorr verification path. Think step by step."

    # Execute AI command
    if [ "$AI_COMMAND" = "claude" ]; then
        claude "$PROMPT"
    else
        $AI_COMMAND "$PROMPT"
    fi

    AI_EXIT=$?

    # Check if AI made changes
    NEW_COMMIT=$(git rev-parse HEAD)

    if [ "$NEW_COMMIT" = "$PREV_COMMIT" ]; then
        echo -e "${YELLOW}No changes made by AI. Skipping benchmark.${NC}"
        continue
    fi

    if [ $AI_EXIT -ne 0 ]; then
        echo -e "${RED}AI command failed with exit code $AI_EXIT${NC}"
        echo "Reverting changes..."
        git reset --hard "$PREV_COMMIT"
        continue
    fi

    # Get commit info
    COMMIT_HASH=$(git rev-parse --short HEAD)
    COMMIT_MSG=$(git log -1 --pretty=format:'%s')

    echo ""
    echo -e "${BLUE}Running tests...${NC}"

    # Check if we should use nix develop
    if [ -f "flake.nix" ]; then
        NIX_PREFIX="nix develop -c"
    else
        NIX_PREFIX=""
    fi

    # Build and run tests
    if ! $NIX_PREFIX cmake -B build -DSECP256K1_ENABLE_MODULE_SCHNORRSIG=ON -DSECP256K1_BUILD_TESTS=ON >/dev/null 2>&1; then
        echo -e "${RED}CMake configuration failed! Reverting commit.${NC}"
        git reset --hard "$PREV_COMMIT"
        echo -e "${COMMIT_HASH}\tN/A\tN/A\tfailed_cmake\t0.0\t${COMMIT_MSG}\t${ITERATION}" >> "$RESULTS_FILE"
        continue
    fi

    if ! $NIX_PREFIX cmake --build build >/dev/null 2>&1; then
        echo -e "${RED}Build failed! Reverting commit.${NC}"
        git reset --hard "$PREV_COMMIT"
        echo -e "${COMMIT_HASH}\tN/A\tN/A\tfailed_build\t0.0\t${COMMIT_MSG}\t${ITERATION}" >> "$RESULTS_FILE"
        continue
    fi

    if ! $NIX_PREFIX ctest --test-dir build --output-on-failure -Q; then
        echo -e "${RED}Tests failed! Reverting commit.${NC}"
        git reset --hard "$PREV_COMMIT"
        echo -e "${COMMIT_HASH}\tN/A\tN/A\tfailed_tests\t0.0\t${COMMIT_MSG}\t${ITERATION}" >> "$RESULTS_FILE"
        continue
    fi

    echo -e "${GREEN}Tests passed!${NC}"
    echo ""

    # Run benchmark
    echo -e "${BLUE}Running benchmark...${NC}"
    if ! python3 run_bench.py > bench_result.json; then
        echo -e "${RED}Benchmark failed! Reverting commit.${NC}"
        git reset --hard "$PREV_COMMIT"
        echo -e "${COMMIT_HASH}\tN/A\tN/A\tfailed_bench\t0.0\t${COMMIT_MSG}\t${ITERATION}" >> "$RESULTS_FILE"
        continue
    fi

    # Extract metrics
    NEW_TIME=$(jq -r '.time_us' bench_result.json)
    SIG_PER_SEC=$(jq -r '.signatures_per_sec' bench_result.json)
    STATUS=$(jq -r '.status' bench_result.json)

    if [ "$NEW_TIME" = "null" ] || [ -z "$NEW_TIME" ]; then
        echo -e "${RED}Could not extract benchmark time! Reverting commit.${NC}"
        git reset --hard "$PREV_COMMIT"
        echo -e "${COMMIT_HASH}\tN/A\tN/A\tfailed_extract\t0.0\t${COMMIT_MSG}\t${ITERATION}" >> "$RESULTS_FILE"
        continue
    fi

    # Calculate improvement
    IMPROVEMENT=$(echo "scale=4; (($BEST_TIME - $NEW_TIME) / $BEST_TIME) * 100" | bc)

    echo ""
    echo -e "${BLUE}Results:${NC}"
    echo "  Previous best: ${BEST_TIME} μs"
    echo "  New time:      ${NEW_TIME} μs"
    echo "  Change:        ${IMPROVEMENT}%"
    echo "  Throughput:    ${SIG_PER_SEC} sig/sec"

    # Compare with best time (using bc for floating point comparison)
    if (( $(echo "$NEW_TIME < $BEST_TIME" | bc -l) )); then
        echo -e "${GREEN}🎉 IMPROVEMENT! Keeping commit.${NC}"
        echo "$NEW_TIME" > "$BEST_TIME_FILE"
        BEST_TIME=$NEW_TIME

        # Log success
        echo -e "${COMMIT_HASH}\t${NEW_TIME}\t${SIG_PER_SEC}\timproved\t${IMPROVEMENT}\t${COMMIT_MSG}\t${ITERATION}" >> "$RESULTS_FILE"
    else
        echo -e "${RED}No improvement. Reverting commit.${NC}"
        git reset --hard "$PREV_COMMIT"

        # Log regression
        echo -e "${COMMIT_HASH}\t${NEW_TIME}\t${SIG_PER_SEC}\treverted\t${IMPROVEMENT}\t${COMMIT_MSG}\t${ITERATION}" >> "$RESULTS_FILE"
    fi

    echo ""
    sleep 2  # Brief pause between iterations
done

echo ""
echo -e "${GREEN}Optimization loop completed!${NC}"
echo "Final best time: $(cat $BEST_TIME_FILE) μs"
echo "Total iterations: $(cat $ITERATION_COUNT_FILE)"
echo "Results saved to $RESULTS_FILE"
