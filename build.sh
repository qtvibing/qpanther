#!/usr/bin/env bash
python3 gen.py && zig build-exe -O ReleaseFast -mcpu=native -femit-bin=cr main.zig
