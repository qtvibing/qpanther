#!/usr/bin/env python3
import argparse
import sys
from pathlib import Path

from consts import FALLEN_MAX_K, FEAT, PINE_MAX_K, SCAN_CHUNK
from fits import fitted_trees, weights
from ref import chunk_stream, placement_at
from tables import Tables

PLANT_CHUNKS = [SCAN_CHUNK, (17, -92), (16, -91), (15, -92)]


def plant_trees(s1, scan_offset):
    trees = []
    for i, (cx, cz) in enumerate(PLANT_CHUNKS):
        r = chunk_stream(s1, cx * 16, cz * 16)
        r.next()
        x, z, typ, prm = placement_at(r, (scan_offset if i == 0 else 1) - 1)
        if typ == 'fallen':
            return None
        trees.append(((cx * 16 + x, cz * 16 + z), [[cx * 16 + x, cz * 16 + z, typ, list(prm)]]))
    return trees


def render(t, ident, maxoff, min_score):
    def w(v):
        return ', '.join(str(int(x)) for x in v)

    lines = [
        f'pub const ID = "{ident}";',
        f'pub const FEAT: i64 = {FEAT};',
        f'pub const MAXOFF: u32 = {maxoff};',
        f'pub const PINE_MAX_K: u32 = {PINE_MAX_K};',
        f'pub const FALLEN_MAX_K: u32 = {FALLEN_MAX_K};',
        f'pub const SCAN_BX: i64 = {SCAN_CHUNK[0] * 16};',
        f'pub const SCAN_BZ: i64 = {SCAN_CHUNK[1] * 16};',
        f'pub const MIN_SCORE: u32 = {min_score};',
        f'pub const WEIGHT = [_]u32{{ {w(t.weight)} }};',
        'pub const TREE_XZ = [_][2]i32{ ' + ', '.join(f'.{{ {x}, {z} }}' for (x, z), _ in t.trees) + ' };',
        f'pub const LUT_A = [8]u32{{ {w(t.lut_a)} }};',
        f'pub const SLOT_AB = [256]u16{{ {w(t.slot_ab)} }};',
        f'pub const CLS_AB = [256]u8{{ {w(t.cls_ab)} }};',
        'pub const SHAPES_AB = [_][6]u32{ ' + ', '.join('.{ ' + w(row) + ' }' for row in t.shapes_ab) + ' };',
        'pub const Ent = struct { tree: u32, bits: [6]u32 };',
        'pub const Chunk = struct { bx: i64, bz: i64, later: u32, later_mask: u32, '
        'key_off: [256]u16, key_len: [256]u8, ents: []const Ent };',
        'pub const CHUNKS = [_]Chunk{',
    ]
    for i, (cx, cz) in enumerate(t.chunks):
        ents = ', '.join(f'.{{ .tree = {r[0]}, .bits = .{{ {w(r[1])} }} }}' for r in t.ents[i])
        lines += [
            f'    .{{ .bx = {cx * 16}, .bz = {cz * 16}, .later = {t.later[i]}, .later_mask = {t.later_mask[i]},',
            f'      .key_off = .{{ {w(t.key_off[i])} }},',
            f'      .key_len = .{{ {w(t.key_len[i])} }},',
            f'      .ents = &[_]Ent{{ {ents} }} }},',
        ]
    lines.append('};')
    return '\n'.join(lines) + '\n'


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', required=True)
    ap.add_argument('--level-ab', default='mid')
    ap.add_argument('--level-c', default='mid')
    ap.add_argument('--maxoff', type=int, default=170)
    ap.add_argument('--min-bits', type=float, default=48.0)
    ap.add_argument('--plant', type=lambda s: int(s, 0))
    ap.add_argument('--plant-offset', type=int, default=1)
    a = ap.parse_args()
    if a.plant is None:
        ab, _ = fitted_trees(a.level_ab)
        c, bits = fitted_trees(a.level_c)
        t = Tables(ab, c, weights(bits, a.maxoff))
        ident, min_bits = f'ab={a.level_ab} c={a.level_c} maxoff={a.maxoff} min_bits={a.min_bits:g}', a.min_bits
    else:
        c = plant_trees(a.plant, a.plant_offset)
        if c is None:
            sys.exit('fallen tree in the plant')
        t = Tables(c, c, [1.0] * len(c))
        ident, min_bits = f'planted s1={a.plant:#x} offset={a.plant_offset}', float(len(c))
    out = Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(render(t, ident, a.maxoff, round(16 * min_bits)))
    keys = sum(bin(v).count('1') for v in t.lut_a)
    print(f'{out}: {len(t.trees)} trees, {len(t.chunks)} c chunks, {keys} a keys', file=sys.stderr)


if __name__ == '__main__':
    main()
