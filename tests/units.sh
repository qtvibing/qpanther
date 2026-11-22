#!/usr/bin/env bash
cd "$(dirname "$0")/.."
omax=${1:-1}
threads=${2:-2}
bin=$(./build.sh real 2>/dev/null | tail -1)
out=$(mktemp -d)
for u in 14 16 18 20 22 24; do
  printf 'unit 2^%-3s ' "$u"
  "$bin" run --omax "$omax" --threads "$threads" --out "$out/u$u.txt" --unit-log2 "$u" \
    --start 0x400000000000 --end 0x400008000000 2>&1 | grep -o 'total [0-9.]* Mseeds/s'
done
rm -rf "$out"
