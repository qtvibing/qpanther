#!/usr/bin/env bash
cd "$(dirname "$0")/.."
threads=${1:-4}
bin=$(./build.sh real 2>/dev/null | tail -1)
mkdir -p results
"$bin" sweep --threads "$threads" 2> results/ts.txt
tail -1 results/ts.txt
