"""Add TargetPlatform.windowsPhone next to the android case of each switch that
`flutter analyze` reports as non-exhaustive.

usage: fix_switches.py <package root> <analyze output file>

Each analyze line must name windowsPhone and end with
"- <path>:<line>:<col> - non_exhaustive_switch_statement" (or _expression).
Paths are relative to <package root> unless absolute. Run `dart format` after.
"""
import re
import sys
from collections import defaultdict

root = sys.argv[1].rstrip('/\\')
lines = open(sys.argv[2], encoding='utf-8', errors='replace').read().splitlines()

loc_re = re.compile(r" - ([^ ]+\.dart):(\d+):(\d+) - non_exhaustive_switch_(statement|expression)")
sites = defaultdict(list)
for l in lines:
    if 'windowsPhone' not in l:
        continue
    m = loc_re.search(l)
    if m:
        path = m.group(1).replace('\\', '/')
        if not re.match(r'^[A-Za-z]:/', path):
            path = root + '/' + path
        sites[path].append((int(m.group(2)), int(m.group(3)), m.group(4)))

# A case pattern naming android: `TargetPlatform.android` or the dot shorthand `.android`.
android_re = re.compile(r"(?<![\w.])((?:TargetPlatform)?\.android)(?!\w)")

failed = []
changed = 0
for path, locs in sites.items():
    raw = open(path, 'rb').read()
    crlf = b'\r\n' in raw
    text = raw.decode('utf-8').replace('\r\n', '\n')
    line_starts = [0]
    for i, ch in enumerate(text):
        if ch == '\n':
            line_starts.append(i + 1)
    edits = []  # (offset, old, new)
    for line, col, kind in locs:
        start = line_starts[line - 1] + col - 1
        # the switch keyword is at start; find its body
        brace = text.index('{', start)
        depth = 0
        i = brace
        while True:
            c = text[i]
            if c == '{':
                depth += 1
            elif c == '}':
                depth -= 1
                if depth == 0:
                    break
            i += 1
        body_start, body_end = brace, i
        body = text[body_start:body_end]
        found = None
        for m in android_re.finditer(body):
            # only accept a match at the outer level of this switch
            prefix = body[:m.start()]
            if prefix.count('{') - prefix.count('}') != 1:
                continue
            # a case pattern is followed by `:`, `=>`, `||` or a guard
            after = body[m.end():].lstrip()
            if not (after.startswith(':') or after.startswith('=>') or after.startswith('||') or after.startswith('when')):
                continue
            found = m
            break
        if not found:
            failed.append((path, line, col))
            continue
        tok = found.group(1)
        new_tok = tok.replace('android', 'windowsPhone')
        off = body_start + found.start()
        line_start = text.rfind('\n', 0, off) + 1
        line_prefix = text[line_start:off]
        if kind == 'statement' and line_prefix.strip() == 'case' and body[found.end():].lstrip().startswith(':'):
            # `case TargetPlatform.android:` -> add a separate label above it
            indent = line_prefix[: len(line_prefix) - len(line_prefix.lstrip())]
            edits.append((line_start, '', f'{indent}case {new_tok}:\n'))
        else:
            edits.append((off + len(tok), '', f' || {new_tok}'))
    for off, old, new in sorted(edits, reverse=True):
        text = text[:off] + new + text[off:]
        changed += 1
    if crlf:
        text = text.replace('\n', '\r\n')
    open(path, 'wb').write(text.encode('utf-8'))

print(f'edited {changed} switches in {len(sites)} files')
for f in failed:
    print('NOT FIXED', *f)
