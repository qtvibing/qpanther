#!/usr/bin/env python3
import re
import sys

text = sys.stdin.read()
m = re.search(r'per thread ([\d.]+) Mseeds/s', text)
if not m:
    sys.exit('no per thread line')
per_thread = float(m.group(1))
threads = int(sys.argv[1]) if len(sys.argv) > 1 else 1
secs = 2 ** 48 / (per_thread * 1e6 * threads)
print(f'{per_thread:.0f} M/s/thread x {threads}: {secs / 3600:.1f} h for 2^48')
