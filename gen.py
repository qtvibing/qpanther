import json
from collections import Counter
from ref import FALLEN_MAX_K, FEAT, PINE_MAX_K

trees = json.load(open('trees.json'))
KIND = {'pine': 0, 'spruce': 1}

scan = Counter((x >> 4, z >> 4) for x, z, _, _ in trees).most_common(1)[0][0]
lut = [0] * 8
for x, z, _, _ in trees:
    if (x >> 4, z >> 4) == scan:
        k = ((x & 15) << 4) | (z & 15)
        lut[k >> 5] |= 1 << (k & 31)

lines = [
    f'pub const FEAT: i64 = {FEAT};',
    f'pub const PINE_MAX_K: u32 = {PINE_MAX_K};',
    f'pub const FALLEN_MAX_K: u32 = {FALLEN_MAX_K};',
    f'pub const SCAN_BX: i64 = {scan[0] * 16};',
    f'pub const SCAN_BZ: i64 = {scan[1] * 16};',
    f'pub const LUT = [8]u32{{ {", ".join(map(str, lut))} }};',
    'pub const Tree = struct { x: i32, z: i32, kind: u8, p: [5]u32 };',
    'pub const TREES = [_]Tree{',
]
for x, z, typ, prm in trees:
    p = list(prm) + [0] * (5 - len(prm))
    lines.append(f'    .{{ .x = {x}, .z = {z}, .kind = {KIND[typ]}, .p = .{{ {", ".join(map(str, p))} }} }},')
lines.append('};')
open('tables.zig', 'w').write('\n'.join(lines) + '\n')
