import random, subprocess, sys
sys.path.insert(0, 'tools')
from ref import feature_stream, placement_at

B = subprocess.run(['./build.sh'], capture_output=True, text=True).stdout.split()[-1]
n = int(sys.argv[1]) if len(sys.argv) > 1 else 40
r = random.Random(1)
d = 0
for i in range(n):
    w = r.randrange(-2 ** 63, 2 ** 63)
    bx, bz = r.randrange(-200, 200) * 16, r.randrange(-200, 200) * 16
    out = subprocess.run([B, 'stream', str(w), str(bx), str(bz), '60'], capture_output=True, text=True).stderr.splitlines()
    s = feature_stream(w & (2 ** 64 - 1), bx, bz)
    s.next()
    for o in range(1, 61):
        x, z, t, p = placement_at(s, o - 1)
        want = f'{o} {x} {z} {t} ' + ' '.join(map(str, list(p) + [0] * (5 - len(p))))
        if out[o - 1] != want:
            d += 1
            print(w, bx, bz, o, out[o - 1], '|', want)
print(d, 'diffs')
