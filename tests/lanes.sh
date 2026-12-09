#!/usr/bin/env bash
cd "$(dirname "$0")/.."
omax=${1:-1}
threads=${2:-2}
bin=$(./build.sh real 2>/dev/null | tail -1)
out=$(mktemp -d)
for l in 2 4 8 16 32 64; do
  printf 'lanes %-3s ' "$l"
  "$bin" run --omax "$omax" --threads "$threads" --out "$out/l$l.txt" --lanes "$l" \
    --start 0x400000000000 --end 0x400008000000 2>&1 | grep -o 'stage A+B only.*'
done
rm -rf "$out"
