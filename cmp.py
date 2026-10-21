import subprocess
import sys

lo, hi, omax = sys.argv[1:4]
a = subprocess.run(['python3', 'brute.py', lo, hi, omax], capture_output=True, text=True).stdout.split()
b = subprocess.run(['./cr', lo, hi, omax, '4'], capture_output=True, text=True).stderr.split()
print(a, b, [int(x, 16) for x in a] == [int(x, 16) for x in b])
