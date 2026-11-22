#!/usr/bin/env bash
cd "$(dirname "$0")/.."
bin=$(./build.sh | tail -1)
out=$(mktemp -d)/r.txt
s1=$((0x83BDBC8E86CE))
flags="--omax 1 --threads 2 --out $out --unit-log2 12 --start $((s1 - 65536))"
$bin run $flags --end $((s1 + 1000)) 2>&1 | tail -1
$bin run $flags --end $((s1 + 65536)) 2>&1 | tail -1
cat "$out"
$bin run --omax 11 --threads 1 --out "$out" --start $((s1 - 65536)) --end $((s1 + 65536)) 2>&1 | head -2
