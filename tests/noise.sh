#!/usr/bin/env bash
cd "$(dirname "$0")/.."
bits=${1:-32}
slice=${2:-28}
threads=${3:-2}
bin=$(./build.sh real 2>/dev/null | tail -1)
"$bin" sweep --threads "$threads" --start 0 --end $((1 << slice)) --min-bits "$bits" 2>&1 | python3 tests/hist.py
