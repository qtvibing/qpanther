#!/usr/bin/env bash
cd "$(dirname "$0")/.."
s1=${1:-1}
bin=$(./build.sh plant:$s1:1 | tail -1)
w=$(python3 -c "
import sys; sys.path.insert(0, 'tools')
from ref import world_seed, signed64
print(signed64(world_seed($s1)) & 0xFFFFFFFF)")
$bin sweep --threads 2 --start $((w - 70000)) --end $((w + 70000)) 2>&1 | grep -E '^(HIT|done)'
