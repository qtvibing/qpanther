#!/usr/bin/env bash
cd "$(dirname "$0")/.."
threads=${1:-2}
bin=$(./build.sh | tail -1)
out=$(mktemp -d)
for cfg in "1 0x10000000" "11 0x4000000" "21 0x2000000"; do
  set -- $cfg
  $bin run --omax $1 --threads $threads --out $out/b$1.txt --start 0x400000000000 --end $((0x400000000000 + $2)) 2>&1 | grep -E 'total|survivors'
done
printf 'sweep: '
$bin sweep --threads $threads --end 0x4000000 --min-bits 32 2>&1 | tail -1
