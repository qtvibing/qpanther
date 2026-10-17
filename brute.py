import json
import sys
from ref import chunk_stream, placement_at

trees = json.load(open('trees.json'))
lo, hi = int(sys.argv[1], 0), int(sys.argv[2], 0)
omax = int(sys.argv[3])
out = open('found.txt', 'a')

for s1 in range(lo, hi):
    ok = True
    for x, z, typ, prm in trees:
        bx, bz = (x >> 4) * 16, (z >> 4) * 16
        r = chunk_stream(s1, bx, bz)
        r.next()
        hit = False
        for o in range(omax):
            px, pz, ptyp, pprm = placement_at(r, o)
            if (bx + px, bz + pz, ptyp, list(pprm)) == (x, z, typ, prm):
                hit = True
                break
        if not hit:
            ok = False
            break
    if ok:
        print(hex(s1))
        out.write(hex(s1) + '\n')
        out.flush()
