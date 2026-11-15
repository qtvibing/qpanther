import json
import math
import sys
from collections import Counter
from ref import FALLEN_MAX_K, FEAT, PINE_MAX_K

level = sys.argv[1] if len(sys.argv) > 1 else 'tight'
min_bits = float(sys.argv[2]) if len(sys.argv) > 2 else 48
MAXOFF = 170
KIND = {'pine': 0, 'spruce': 1}

fits = json.load(open('treefit.json'))
trees = [r['fits'][level]['shapes'] for r in fits]
weight = [round(16 * max(0.0, r['fits'][level]['bits'] - math.log2(MAXOFF))) for r in fits]
remain = [sum(weight[i:]) for i in range(len(weight))]

per_chunk = Counter(c for shapes in trees for c in {(x >> 4, z >> 4) for x, z, _, _ in shapes})
scan = per_chunk.most_common(1)[0][0]
lut = [0] * 8
for shapes in trees:
    for x, z, _, _ in shapes:
        if (x >> 4, z >> 4) == scan:
            k = ((x & 15) << 4) | (z & 15)
            lut[k >> 5] |= 1 << (k & 31)

lines = [
    f'pub const FEAT: i64 = {FEAT};',
    f'pub const MAXOFF: u32 = {MAXOFF};',
    f'pub const PINE_MAX_K: u32 = {PINE_MAX_K};',
    f'pub const FALLEN_MAX_K: u32 = {FALLEN_MAX_K};',
    f'pub const SCAN_BX: i64 = {scan[0] * 16};',
    f'pub const SCAN_BZ: i64 = {scan[1] * 16};',
    f'pub const MIN_SCORE: u32 = {round(16 * min_bits)};',
    f'pub const WEIGHT = [_]u32{{ {", ".join(map(str, weight))} }};',
    f'pub const REMAIN = [_]u32{{ {", ".join(map(str, remain))} }};',
    f'pub const LUT = [8]u32{{ {", ".join(map(str, lut))} }};',
    'pub const Shape = struct { x: i32, z: i32, kind: u8, p: [5]u32 };',
    'pub const Tree = struct { shapes: []const Shape };',
    'pub const TREES = [_]Tree{',
]
for shapes in trees:
    rows = []
    for x, z, typ, prm in shapes:
        p = list(prm) + [0] * (5 - len(prm))
        rows.append(f'.{{ .x = {x}, .z = {z}, .kind = {KIND[typ]}, .p = .{{ {", ".join(map(str, p))} }} }}')
    lines.append(f'    .{{ .shapes = &[_]Shape{{ {", ".join(rows)} }} }},')
lines.append('};')
open('tables.zig', 'w').write('\n'.join(lines) + '\n')
print(f'{len(trees)} trees, scan chunk {scan}, {sum(bin(v).count("1") for v in lut)} keys', file=sys.stderr)
