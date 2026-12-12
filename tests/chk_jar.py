import json, sys
sys.path.insert(0, 'tools')
from consts import LCG_M, M48
from ref import Xoro, decode, decoration_seed, feature_stream, signed64, world_seed

v = json.load(open('tests/data/jar_vectors.json'))
bx, bz = v['rng_chunk']
for r in v['rng']:
    w = world_seed((int(r['s0'], 0) * LCG_M + 0xB) & M48)
    s = feature_stream(w, bx, bz, feat=7 + 10000 * 9)
    got = (signed64(w), signed64(decoration_seed(w, bx, bz)), s.next_int(10), [s.next_int(16) for _ in range(8)])
    print(got == (r['world'], r['decoration'], r['count10'], r['xs16']), r['s0'])
for t in v['tree']:
    x, z, typ = t['line'].split()[:3]
    r = Xoro(int(t['feature_seed'], 0))
    print((r.next() >> 60, r.next() >> 60) == (int(x), int(z)) and decode(r)[0] == typ, typ)
