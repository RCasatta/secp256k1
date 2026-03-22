#!/usr/bin/env bash
# Analyze autoresearch results

set -e

RESULTS_FILE="results.tsv"

if [ ! -f "$RESULTS_FILE" ]; then
    echo "No results file found. Run the agent loop first."
    exit 1
fi

echo "=========================================="
echo "Autoresearch Results Analysis"
echo "=========================================="
echo ""

# Count total iterations
TOTAL=$(tail -n +2 "$RESULTS_FILE" | wc -l)
echo "Total iterations: $TOTAL"

# Count improvements
IMPROVED=$(grep -c "improved" "$RESULTS_FILE" || true)
echo "Successful improvements: $IMPROVED"

# Count failures
FAILED_TESTS=$(grep -c "failed_tests" "$RESULTS_FILE" || true)
FAILED_BUILD=$(grep -c "failed_build" "$RESULTS_FILE" || true)
REVERTED=$(grep -c "reverted" "$RESULTS_FILE" || true)

echo "Failed tests: $FAILED_TESTS"
echo "Failed builds: $FAILED_BUILD"
echo "Reverted (no improvement): $REVERTED"

echo ""

# Get baseline and best
if [ -f ".best_time" ]; then
    BEST=$(cat .best_time)
    FIRST=$(tail -n +2 "$RESULTS_FILE" | head -1 | cut -f2)

    if [ "$FIRST" != "N/A" ] && [ -n "$FIRST" ]; then
        IMPROVEMENT=$(echo "scale=2; (($FIRST - $BEST) / $FIRST) * 100" | bc)
        echo "Baseline time: ${FIRST} μs"
        echo "Best time: ${BEST} μs"
        echo "Total improvement: ${IMPROVEMENT}%"
        echo ""
    fi
fi

# Show successful improvements
echo "=========================================="
echo "Successful Optimizations:"
echo "=========================================="
grep "improved" "$RESULTS_FILE" | while IFS=$'\t' read commit time sig status improve desc iter; do
    echo "[$iter] $commit: $desc"
    echo "       Time: ${time} μs (${improve}% improvement)"
    echo ""
done

# Show most recent attempts
echo "=========================================="
echo "Last 5 Attempts:"
echo "=========================================="
tail -5 "$RESULTS_FILE" | column -t -s $'\t'
