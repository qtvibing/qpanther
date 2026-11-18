import subprocess, sys, os
sys.path.insert(0, 'tools')
from gen_tables import plant_trees

s1 = int(sys.argv[1], 0) if len(sys.argv) > 1 else 0x5944269E0D37
omax = int(sys.argv[2]) if len(sys.argv) > 2 else 11
if plant_trees(s1, omax) is None:
    sys.exit('fallen tree')
B = subprocess.run(['./build.sh', f'plant:{s1}:{omax}'], capture_output=True, text=True).stdout.split()[-1]
for o in [omax, omax - 1]:
    os.system(f'rm -f /tmp/plant_t2.txt*')
    subprocess.run([B, 'run', '--omax', str(o), '--threads', '2', '--out', '/tmp/plant_t2.txt', '--start', hex(s1 - (1 << 23)),
                    '--end', hex(s1 + (1 << 23)), '--unit-log2', '18'], capture_output=True)
    print(o, open('/tmp/plant_t2.txt').read().split()[:1])
