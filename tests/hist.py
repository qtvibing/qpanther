#!/usr/bin/env python3
import re
import sys
from collections import Counter

c = Counter()
for line in sys.stdin:
    m = re.search(r'evidence=([\d.]+)bits', line)
    if m:
        c[int(float(m.group(1)) // 2) * 2] += 1
for lo in sorted(c):
    print(f'{lo:3d}-{lo + 2:<3d} {c[lo]:7d} {"#" * min(60, c[lo])}')
