from consts import SCAN_CHUNK


def shape_bits(typ, prm):
    if typ == 'pine':
        h, fh, r = prm
        return 0, ((h - 6) * 2 + (fh - 3)) * 8 + (r - 1)
    h, fhd, r, off, s = prm
    return 1, ((((h - 5) * 2 + (fhd - 1)) * 2 + (r - 2)) * 3 + off) * 2 + s


class Tables:
    def __init__(self, trees_ab, trees_c, weights):
        assert len(trees_c) <= 32
        self.trees = trees_c
        self.weight = [round(16 * max(0.0, w)) for w in weights] + [0] * (32 - len(weights))

        # do greedy, chunk with the most weight not yet covered goes first to avoid wasting time on bad seeds
        by_chunk = {}
        for t, (_, shapes) in enumerate(trees_c):
            if self.weight[t] > 0:
                for c in {(x >> 4, z >> 4) for x, z, *_ in shapes}:
                    by_chunk.setdefault(c, set()).add(t)
        order, covered = [], set()
        while by_chunk:
            best = max(by_chunk, key=lambda c: (sum(self.weight[t] for t in by_chunk[c] - covered), len(by_chunk[c])))
            order.append(best)
            covered |= by_chunk.pop(best)
        self.nchunks_c = len(order)

        self.chunks = order
        for c in [SCAN_CHUNK] + [(x >> 4, z >> 4) for _, shapes in trees_ab for x, z, *_ in shapes]:
            if c not in self.chunks:
                self.chunks.append(c)
        self.scan = self.chunks.index(SCAN_CHUNK)
        self.cxz = [(cx * 16, cz * 16) for cx, cz in self.chunks]

        self.ent_b = self._entries(trees_ab, skip_dead=False)
        self.ent_c = self._entries(trees_c, skip_dead=True)
        self.ent_range = []
        for c in range(self.nchunks_c):
            rows = [i for i, r in enumerate(self.ent_c) if r[0] == c]
            self.ent_range.append((rows[0], rows[-1] + 1) if rows else (0, 0))

        self.lut_a = [0] * 8
        for r in self.ent_b:
            if r[0] == self.scan:
                self.lut_a[r[1] >> 5] |= 1 << (r[1] & 31)

        self.key_off = [[0] * 256 for _ in range(max(self.nchunks_c, 1))]
        self.key_len = [[0] * 256 for _ in range(max(self.nchunks_c, 1))]
        for c, (e0, e1) in enumerate(self.ent_range):
            for i, row in enumerate(self.ent_c[e0:e1]):
                k = row[1]
                if self.key_len[c][k] == 0:
                    self.key_off[c][k] = i
                self.key_len[c][k] += 1

        self.slot_ab = [0xFFFF] * 256
        self.shapes_ab = []
        merged = {}
        for r in self.ent_b:
            if r[0] == self.scan:
                m = merged.setdefault(r[1], [0] * 6)
                m[:] = [a | b for a, b in zip(m, r[3:9])]
        for k, m in sorted(merged.items()):
            self.slot_ab[k] = len(self.shapes_ab)
            self.shapes_ab.append(m)
        if not self.shapes_ab:
            self.shapes_ab = [[0] * 6]

        later = [{r[2] for r in self.ent_c if r[0] > c} for c in range(self.nchunks_c)]
        self.later = [sum(self.weight[t] for t in s) for s in later]
        self.later_mask = [sum(1 << t for t in s) for s in later]

    def _entries(self, trees, skip_dead):
        ents = {}
        for t, (_, shapes) in enumerate(trees):
            if skip_dead and self.weight[t] == 0:
                continue
            for x, z, typ, prm in shapes:
                e = ents.setdefault((self.chunks.index((x >> 4, z >> 4)), ((x & 15) << 4) | (z & 15), t), [0] * 6)
                which, idx = shape_bits(typ, prm)
                e[3 * which + idx // 32] |= 1 << (idx % 32)
        return [(c, k, t, *bits) for (c, k, t), bits in sorted(ents.items())]
