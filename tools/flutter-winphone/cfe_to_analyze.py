"""Turn frontend-server errors about TargetPlatform.windowsPhone into the analyze
lines fix_switches.py reads, for packages that cannot be analyzed in place.

usage: cfe_to_analyze.py <dir the build ran in> <build log>... > sites.txt
"""
import os
import re
import sys

base = sys.argv[1]
lines = []
for f in sys.argv[2:]:
    lines += open(f, encoding='utf-8', errors='replace').read().splitlines()
out = set()
for i, l in enumerate(lines):
    m = re.match(r"^(\S+\.dart):(\d+):(\d+): Error: The type 'TargetPlatform\??' is not exhaustively matched.*windowsPhone", l)
    if not m:
        continue
    kind = 'expression' if 'wildcard' in ' '.join(lines[i:i + 4]) else 'statement'
    p = os.path.normpath(os.path.join(base, m.group(1))).replace('\\', '/')
    out.add(f"  error - windowsPhone - {p}:{m.group(2)}:{m.group(3)} - non_exhaustive_switch_{kind}")
print('\n'.join(sorted(out)))
