#!/usr/bin/env bash
python3 tools/gen_tables.py mid && zig build-exe -O ReleaseFast -mcpu=native -femit-bin=cr main.zig
