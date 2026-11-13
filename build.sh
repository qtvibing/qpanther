#!/usr/bin/env bash
python3 gen.py mid && zig build-exe -O ReleaseFast -mcpu=native -femit-bin=cr main.zig
