from consts import SCAN_CHUNK


def shape_bits(typ, prm):
    if typ == 'pine':
        h, fh, r = prm
        return 0, ((h - 6) * 2 + (fh - 3)) * 8 + (r - 1)
    h, fhd, r, off, s = prm
    return 1, ((((h - 5) * 2 + (fhd - 1)) * 2 + (r - 2)) * 3 + off) * 2 + s


class Tables:
    def __init__(self, trees_ab, trees_c, weights):
        self.trees = trees_c
        self.weight = [round(16 * max(0.0, w)) for w in weights]

        by_chunk = {}
        for t, (_, shapes) in enumerate(trees_c):
            if self.weight[t] > 0:
                for c in {(x >> 4, z >> 4) for x, z, *_ in shapes}:
                    by_chunk.setdefault(c, set()).add(t)
        in_chunk = {c: set(v) for c, v in by_chunk.items()}
        # greedy, chunk with the most weight not covered yet goes first
        self.chunks, covered = [], set()
        while by_chunk:
            best = max(by_chunk, key=lambda c: (sum(self.weight[t] for t in by_chunk[c] - covered), len(by_chunk[c])))
            self.chunks.append(best)
            covered |= by_chunk.pop(best)
        later = [{t for c in self.chunks[i + 1:] for t in in_chunk[c]} for i in range(len(self.chunks))]
        self.later = [sum(self.weight[t] for t in s) for s in later]
        self.later_mask = [sum(1 << t for t in s) for s in later]

        merged = {}
        for _, shapes in trees_ab:
            for x, z, typ, prm in shapes:
                if (x >> 4, z >> 4) == SCAN_CHUNK:
                    m = merged.setdefault(((x & 15) << 4) | (z & 15), [0] * 6)
                    which, idx = shape_bits(typ, prm)
                    m[3 * which + idx // 32] |= 1 << (idx % 32)
        self.lut_a = [0] * 8
        self.slot_ab = [0xFFFF] * 256
        self.shapes_ab = []
        self.cls_ab = [0] * 256
        for k, m in sorted(merged.items()):
            self.cls_ab[k] = int(any(m[0:3])) | int(any(m[3:6])) << 1
            self.lut_a[k >> 5] |= 1 << (k & 31)
            self.slot_ab[k] = len(self.shapes_ab)
            self.shapes_ab.append(m)
        if not self.shapes_ab:
            self.shapes_ab = [[0] * 6]

        ents = {c: {} for c in self.chunks}
        for t, (_, shapes) in enumerate(trees_c):
            if self.weight[t] == 0:
                continue
            for x, z, typ, prm in shapes:
                k = ((x & 15) << 4) | (z & 15)
                e = ents[(x >> 4, z >> 4)].setdefault(k, {}).setdefault(t, [0] * 6)
                which, idx = shape_bits(typ, prm)
                e[3 * which + idx // 32] |= 1 << (idx % 32)
        self.key_off, self.key_len, self.ents = [], [], []
        for c in self.chunks:
            off, ln, rows = [0] * 256, [0] * 256, []
            for k in sorted(ents[c]):
                off[k] = len(rows)
                rows += [(t, bits) for t, bits in sorted(ents[c][k].items())]
                ln[k] = len(rows) - off[k]
            self.key_off.append(off)
            self.key_len.append(ln)
            self.ents.append(rows)
