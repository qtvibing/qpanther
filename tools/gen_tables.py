#!/usr/bin/env python3
import argparse
import sys
from pathlib import Path

from consts import FALLEN_MAX_K, FEAT, PINE_MAX_K, SCAN_CHUNK
from fits import fitted_trees, weights
from tables import Tables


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
        f'pub const LUT = [8]u32{{ {w(t.lut_a)} }};',
        'pub const Ent = struct { tree: u32, kind: u8, p: [5]u32 };',
        'pub const Chunk = struct { bx: i64, bz: i64, later: u32, later_mask: u32, '
        'key_off: [256]u16, key_len: [256]u8, ents: []const Ent };',
        'pub const CHUNKS = [_]Chunk{',
    ]
    for i, (cx, cz) in enumerate(t.chunks):
        ents = ', '.join(f'.{{ .tree = {r[0]}, .kind = {r[1]}, .p = .{{ {w(r[2])} }} }}' for r in t.ents[i])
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
    a = ap.parse_args()
    ab, _ = fitted_trees(a.level_ab)
    c, bits = fitted_trees(a.level_c)
    t = Tables(ab, c, weights(bits, a.maxoff))
    ident = f'ab={a.level_ab} c={a.level_c} maxoff={a.maxoff} min_bits={a.min_bits:g}'
    out = Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(render(t, ident, a.maxoff, round(16 * a.min_bits)))
    keys = sum(bin(v).count('1') for v in t.lut_a)
    print(f'{out}: {len(t.trees)} trees, {len(t.chunks)} c chunks, {keys} a keys', file=sys.stderr)


if __name__ == '__main__':
    main()
