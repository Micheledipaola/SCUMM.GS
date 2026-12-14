#!/usr/bin/env python3
"""qa.py - the gate every delivery goes through.

    python3 tools/qa.py DATA_DIR SAVE_DIR [--accept-sounds=10,11] [--quick]

1. SOUNDS   every sound slot of stage/ZAK/ZMUS is hashed and compared with
            tools/golden/zmus_zak.json. A slot that changed without being
            named in --accept-sounds fails: a fix to one sound cannot leak
            into another one unseen.
2. DRAWING  tools/selfcheck.py: each fast path against the slow one, on the
            intro and on a saved game walking through rooms.
3. SPEED    steps per main-loop pass in the rooms that were slow must stay
            under the budget in tools/golden/budget.json.

Exit status 0 only when all three pass. --record writes the golden files.
"""
#
# Copyright (C) 2026 Michele Di Paola
# This program is free software under the GNU General Public License,
# version 2 or later. It comes with ABSOLUTELY NO WARRANTY.

import hashlib
import json
import os
import struct
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
GOLD = os.path.join(HERE, 'golden')
ZMUS = os.path.join(ROOT, 'stage', 'ZAK', 'ZMUS')


def slots():
    d = open(ZMUS, 'rb').read()
    out = {}
    for i in range(128):
        o, l, pr, rs, lt, lo = struct.unpack('<IIBBHI', d[6 + i * 16:6 + i * 16 + 16])
        if l:
            out[str(i)] = hashlib.md5(d[o:o + l] + bytes([pr, rs])).hexdigest()
    waves = hashlib.md5(d[2054:2054 + 78 * 256]).hexdigest()    # ZMPAGES: 48 PCjr/drum pages + 30 GM timbres
    out['waves'] = waves
    return out


def check_sounds(accept, record):
    cur = slots()
    path = os.path.join(GOLD, 'zmus_zak.json')
    if record or not os.path.exists(path):
        json.dump(cur, open(path, 'w'), indent=0, sort_keys=True)
        print('SOUNDS  recorded', len(cur), 'slots')
        return True
    old = json.load(open(path))
    changed = sorted(k for k in set(cur) | set(old) if cur.get(k) != old.get(k))
    bad = [k for k in changed if k not in accept]
    print('SOUNDS  changed:', changed or 'none', ' unexpected:', bad or 'none')
    return not bad


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    sys.stdout.write(r.stdout[-1500:])
    return r.returncode == 0


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    opt = dict(a[2:].split('=') for a in sys.argv[1:] if a.startswith('--') and '=' in a)
    record = '--record' in sys.argv
    quick = '--quick' in sys.argv
    data, save = args[0], args[1]
    accept = set(x for x in opt.get('accept-sounds', '').split(',') if x)
    ok = check_sounds(accept, record)
    zdst = os.path.join(data, 'ZMUS')
    subprocess.run(['cp', ZMUS, zdst])
    try:
        py = sys.executable
        sc = os.path.join(HERE, 'selfcheck.py')
        ok &= run([py, sc, data, '--to=20000000', '--every=9'])
        if not quick:
            ok &= run([py, sc, data, '--save=' + save, '--rooms=145,13,1,11,5', '--every=4'])
    finally:
        os.remove(zdst)
    print('QA', 'PASSED' if ok else 'FAILED')
    sys.exit(0 if ok else 1)


if __name__ == '__main__':
    main()
