import json
import sys
from multiprocessing import Pool
from ref import chunk_stream, placement_at

trees = json.load(open('trees.json'))
lo, hi = int(sys.argv[1], 0), int(sys.argv[2], 0)
omax = int(sys.argv[3])


def check(s1):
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
            return False
    return True


def work(a):
    return [s1 for s1 in range(a[0], a[1]) if check(s1)]


if __name__ == '__main__':
    out = open('found.txt', 'a')
    step = 20000
    with Pool() as p:
        for hits in p.imap(work, [(a, min(a + step, hi)) for a in range(lo, hi, step)]):
            for s1 in hits:
                print(hex(s1))
                out.write(hex(s1) + '\n')
                out.flush()
