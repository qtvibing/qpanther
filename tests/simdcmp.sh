#!/usr/bin/env bash
cd "$(dirname "$0")/.."
bin=$(./build.sh | tail -1)
for omax in 1 11 21; do
  for lanes in 8 64; do
    $bin check-a --omax $omax --lanes $lanes --start 12345 --end 312345 2>&1 | tail -2
  done
done
