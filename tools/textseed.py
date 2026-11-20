#!/usr/bin/env python3
import re
import sys


def java_hash(s):
    units = s.encode('utf-16-le')
    h = 0
    for lo, hi in zip(units[::2], units[1::2]):
        h = (31 * h + (hi << 8 | lo)) & 0xFFFFFFFF
    return h - (1 << 32) if h >> 31 else h


def parse_seed(s):
    s = s.strip()
    if not s:
        return None
    if re.fullmatch(r'[+-]?[0-9]+', s) and -(1 << 63) <= int(s) < 1 << 63:
        return int(s)
    return java_hash(s)


if __name__ == '__main__':
    for text in sys.argv[1:]:
        seed = parse_seed(text)
        if seed is None:
            print(f'{text!r}\t(random)')
            continue
        u32 = hex(seed & 0xFFFFFFFF) if -(1 << 31) <= seed < 1 << 31 else '-'
        print(f'{text!r}\t{seed}\t{u32}')
