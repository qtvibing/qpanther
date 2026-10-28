import json
import sys
from ref import chunk_stream, placement_at

s1 = int(sys.argv[1], 0)
off = int(sys.argv[2])
chunks = [(-7, 31), (-6, 31), (-7, 32), (-8, 31)]
out = []
for i, (cx, cz) in enumerate(chunks):
    r = chunk_stream(s1, cx * 16, cz * 16)
    r.next()
    x, z, typ, prm = placement_at(r, off if i == 0 else 0)
    if typ == 'fallen':
        sys.exit('fallen')
    out.append([cx * 16 + x, cz * 16 + z, typ, list(prm)])
json.dump(out, open('trees.json', 'w'))
