#!/usr/bin/env bash
mkdir -p build/real
python3 tools/gen_tables.py --out build/real/tables.zig || exit 1
zig build-exe -O ReleaseFast -mcpu=native -femit-bin=build/real/qpanther --dep tables -Mroot=src/main.zig -Mtables=build/real/tables.zig
echo build/real/qpanther
