import json
import math
import sys
from collections import Counter
from ref import FALLEN_MAX_K, FEAT, PINE_MAX_K

level = sys.argv[1] if len(sys.argv) > 1 else 'tight'
min_bits = float(sys.argv[2]) if len(sys.argv) > 2 else 48
MAXOFF = 170
KIND = {'pine': 0, 'spruce': 1}

fits = json.load(open('data/trees.json'))
trees = [r['fits'][level]['shapes'] for r in fits]
weight = [round(16 * max(0.0, r['fits'][level]['bits'] - math.log2(MAXOFF))) for r in fits]

per_chunk = Counter(c for shapes in trees for c in {(x >> 4, z >> 4) for x, z, _, _ in shapes})
scan = per_chunk.most_common(1)[0][0]
lut = [0] * 8
for shapes in trees:
    for x, z, _, _ in shapes:
        if (x >> 4, z >> 4) == scan:
            k = ((x & 15) << 4) | (z & 15)
            lut[k >> 5] |= 1 << (k & 31)

by_chunk = {}
for t, shapes in enumerate(trees):
    if weight[t] > 0:
        for c in {(x >> 4, z >> 4) for x, z, _, _ in shapes}:
            by_chunk.setdefault(c, set()).add(t)
chunk_trees = {c: set(v) for c, v in by_chunk.items()}
# chunk with the most weight not covered yet goes first
order, covered = [], set()
while by_chunk:
    best = max(by_chunk, key=lambda c: (sum(weight[t] for t in by_chunk[c] - covered), len(by_chunk[c])))
    order.append(best)
    covered |= by_chunk.pop(best)
later = [{t for c2 in order[i + 1:] for t in chunk_trees[c2]} for i in range(len(order))]
chunk_ents = {c: {} for c in order}
for t, shapes in enumerate(trees):
    if weight[t] == 0:
        continue
    for x, z, typ, prm in shapes:
        k = ((x & 15) << 4) | (z & 15)
        p = list(prm) + [0] * (5 - len(prm))
        chunk_ents[(x >> 4, z >> 4)].setdefault(k, set()).add((t, KIND[typ], tuple(p)))

lines = [
    f'pub const ID = "{level} maxoff={MAXOFF} min_bits={min_bits:g}";',
    f'pub const FEAT: i64 = {FEAT};',
    f'pub const MAXOFF: u32 = {MAXOFF};',
    f'pub const PINE_MAX_K: u32 = {PINE_MAX_K};',
    f'pub const FALLEN_MAX_K: u32 = {FALLEN_MAX_K};',
    f'pub const SCAN_BX: i64 = {scan[0] * 16};',
    f'pub const SCAN_BZ: i64 = {scan[1] * 16};',
    f'pub const MIN_SCORE: u32 = {round(16 * min_bits)};',
    f'pub const WEIGHT = [_]u32{{ {", ".join(map(str, weight))} }};',
    'pub const TREE_XZ = [_][2]i32{ ' + ', '.join(f'.{{ {r["tree"][0]}, {r["tree"][1]} }}' for r in fits) + ' };',
    f'pub const LUT = [8]u32{{ {", ".join(map(str, lut))} }};',
    'pub const Ent = struct { tree: u32, kind: u8, p: [5]u32 };',
    'pub const Chunk = struct { bx: i64, bz: i64, later: u32, later_mask: u32, key_off: [256]u16, key_len: [256]u8, ents: []const Ent };',
    'pub const CHUNKS = [_]Chunk{',
]
for i, c in enumerate(order):
    ents, off, ln = [], [0] * 256, [0] * 256
    for k in sorted(chunk_ents[c]):
        off[k] = len(ents)
        for t, kind, p in sorted(chunk_ents[c][k]):
            ents.append(f'.{{ .tree = {t}, .kind = {kind}, .p = .{{ {", ".join(map(str, p))} }} }}')
        ln[k] = len(ents) - off[k]
    lines += [
        f'    .{{ .bx = {c[0] * 16}, .bz = {c[1] * 16}, .later = {sum(weight[t] for t in later[i])}, .later_mask = {sum(1 << t for t in later[i])},',
        f'      .key_off = .{{ {", ".join(map(str, off))} }},',
        f'      .key_len = .{{ {", ".join(map(str, ln))} }},',
        f'      .ents = &[_]Ent{{ {", ".join(ents)} }} }},',
    ]
lines.append('};')
open(sys.argv[3], 'w').write('\n'.join(lines) + '\n')
print(f'{len(trees)} trees, {len(order)} chunks, scan chunk {scan}, {sum(bin(v).count("1") for v in lut)} keys', file=sys.stderr)
