import json
from ref import FALLEN_MAX_K, FEAT, PINE_MAX_K

trees = json.load(open('trees.json'))
KIND = {'pine': 0, 'spruce': 1}

lines = [
    f'pub const FEAT: i64 = {FEAT};',
    f'pub const PINE_MAX_K: u32 = {PINE_MAX_K};',
    f'pub const FALLEN_MAX_K: u32 = {FALLEN_MAX_K};',
    'pub const Tree = struct { x: i32, z: i32, kind: u8, p: [5]u32 };',
    'pub const TREES = [_]Tree{',
]
for x, z, typ, prm in trees:
    p = list(prm) + [0] * (5 - len(prm))
    lines.append(f'    .{{ .x = {x}, .z = {z}, .kind = {KIND[typ]}, .p = .{{ {", ".join(map(str, p))} }} }},')
lines.append('};')
open('tables.zig', 'w').write('\n'.join(lines) + '\n')
