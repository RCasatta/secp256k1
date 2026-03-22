#!/usr/bin/env python3
"""
Run the Schnorr signature verification benchmark and extract performance metrics.
"""

import subprocess
import json
import re
import sys
from pathlib import Path

# Configuration
BENCHMARK_TARGET = "schnorrsig_verify"
BENCHMARK_RUNS = 20000  # Default number of iterations

def run_benchmark():
    """Execute the bench binary and capture output."""

    # Wrap commands in nix develop if flake.nix exists
    use_nix = Path("flake.nix").exists()
    nix_prefix = ["nix", "develop", "-c"] if use_nix else []

    # Build the benchmark
    build_cmd = nix_prefix + [
        "cmake", "-B", "build",
        "-DSECP256K1_ENABLE_MODULE_SCHNORRSIG=ON",
        "-DSECP256K1_BUILD_BENCHMARK=ON"
    ]

    print(f"Building: {' '.join(build_cmd)}", file=sys.stderr)

    try:
        result = subprocess.run(
            build_cmd,
            capture_output=True,
            text=True,
            timeout=120
        )

        if result.returncode != 0:
            print(f"Build configuration failed: {result.stderr}", file=sys.stderr)
            return "BUILD_CONFIG_FAILED", -1

        # Compile
        compile_cmd = nix_prefix + ["cmake", "--build", "build", "--target", "bench"]
        result = subprocess.run(
            compile_cmd,
            capture_output=True,
            text=True,
            timeout=120
        )

        if result.returncode != 0:
            print(f"Build failed: {result.stderr}", file=sys.stderr)
            return "BUILD_FAILED", -1

        # Run benchmark (no nix prefix for executable)
        bench_cmd = ["./build/bin/bench", BENCHMARK_TARGET]

        # Set environment variable for iteration count
        env = {"SECP256K1_BENCH_ITERS": str(BENCHMARK_RUNS)}

        print(f"Running: {' '.join(bench_cmd)}", file=sys.stderr)

        result = subprocess.run(
            bench_cmd,
            capture_output=True,
            text=True,
            timeout=300,  # 5 minute timeout
            env={**subprocess.os.environ, **env}
        )

        return result.stdout + result.stderr, result.returncode

    except subprocess.TimeoutExpired:
        return "TIMEOUT", -1

def extract_metrics(output):
    """
    Extract benchmark metrics from bench output.

    Expected format:
    Benchmark                     ,    Min(us)    ,    Avg(us)    ,    Max(us)
    schnorrsig_verify             ,    33.8       ,    34.2       ,    34.5
    """
    metrics = {
        "time_us": None,
        "time_ns": None,
        "signatures_per_sec": None,
        "status": "success"
    }

    if "TIMEOUT" in output:
        metrics["status"] = "timeout"
        return metrics

    if "BUILD_CONFIG_FAILED" in output or "BUILD_FAILED" in output:
        metrics["status"] = "build_failed"
        return metrics

    if "error" in output.lower() or "failed" in output.lower():
        metrics["status"] = "failed"
        return metrics

    # Extract time from benchmark output
    # Format: schnorrsig_verify             ,    33.8       ,    34.2       ,    34.5
    pattern = r'schnorrsig_verify\s+,\s+[\d.]+\s+,\s+([\d.]+)\s+,'
    match = re.search(pattern, output)

    if match:
        time_us = float(match.group(1))
        metrics["time_us"] = time_us
        metrics["time_ns"] = time_us * 1000
        metrics["signatures_per_sec"] = 1_000_000 / time_us
    else:
        metrics["status"] = "parse_failed"

    return metrics

def get_git_commit():
    """Get current git commit hash."""
    result = subprocess.run(
        ["git", "rev-parse", "--short", "HEAD"],
        capture_output=True,
        text=True
    )
    return result.stdout.strip()

def get_changed_files():
    """Get list of files changed in the last commit."""
    result = subprocess.run(
        ["git", "diff", "--name-only", "HEAD~1", "HEAD"],
        capture_output=True,
        text=True
    )
    return result.stdout.strip().split('\n') if result.stdout else []

def main():
    """Run benchmark and output JSON results."""
    output, returncode = run_benchmark()
    metrics = extract_metrics(output)

    # Add metadata
    metrics["commit"] = get_git_commit()
    metrics["changed_files"] = get_changed_files()
    metrics["returncode"] = returncode

    # Print JSON for easy parsing
    print(json.dumps(metrics, indent=2))

    # Also save raw output for debugging
    Path("run.log").write_text(output)

    return 0 if metrics["status"] == "success" and metrics["time_us"] else 1

if __name__ == "__main__":
    sys.exit(main())
