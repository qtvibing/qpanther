import json
import math
from pathlib import Path

TREES = Path(__file__).resolve().parents[1] / 'data' / 'trees.json'


def fitted_trees(level):
    d = json.loads(TREES.read_text())
    return [(tuple(r['tree']), r['fits'][level]['shapes']) for r in d], [r['fits'][level]['bits'] for r in d]


def weights(bits, maxoff):
    return [max(0.0, b - math.log2(maxoff)) for b in bits]
