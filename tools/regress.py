#!/usr/bin/env python3
"""regress.py - does a change to the engine still draw what it drew?

Optimisations must not change a single pixel. This runs the same story twice
on the emulated IIGS: once with the fast paths switched off (the REFERENCE:
GeoFill is turned into a bare RTS, so every object is looked up the slow way)
and once as built. Every few million steps both take a screenshot, and any
difference is reported with the step it appeared at.

    python3 tools/regress.py DATA_DIR [--to=STEPS] [--every=STEPS] [--keep=DIR]

Exit status 1 when a frame differs. Run it before every delivery that touches
drawing, scripts, objects or actors. When a new fast path is added, make its
switch-off patch part of REF_PATCHES below.
"""
#
# Copyright (C) 2026 Michele Di Paola
# This program is free software under the GNU General Public License,
# version 2 or later. It comes with ABSOLUTELY NO WARRANTY.

import hashlib
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
REF_PATCHES = ['GeoFill']          # symbols whose first byte becomes RTS ($60)


def worker(dati, modo, to, every, outdir):
    sys.path.insert(0, HERE)
    from prova import Partita
    p = Partita(dati=dati, omf=os.path.join(ROOT, 'src', 'SCUMM'),
                listato=os.path.join(ROOT, 'src', 'SCUMM_Output.txt'))
    if modo == 'ref':
        for nome in REF_PATCHES:
            if nome in p.S:
                p.mem.m[p.S[nome]] = 0x60
    n = 0
    while n < to:
        p.corri(passi=every)
        n += every
        p.png(os.path.join(outdir, '%s_%09d.png' % (modo, n)))
    print('done', modo, flush=True)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    opt = dict(a[2:].split('=') for a in sys.argv[1:] if a.startswith('--') and '=' in a)
    if args and args[0] == '--worker':
        return
    dati = args[0]
    to = int(opt.get('to', 60_000_000))
    every = int(opt.get('every', 1_000_000))
    outdir = opt.get('keep') or tempfile.mkdtemp(prefix='regress_')
    os.makedirs(outdir, exist_ok=True)
    if 'worker' in opt:
        return worker(dati, opt['worker'], to, every, outdir)
    procs = [subprocess.Popen([sys.executable, __file__, dati, '--worker=' + m,
                               '--to=%d' % to, '--every=%d' % every,
                               '--keep=' + outdir]) for m in ('ref', 'cur')]
    for q in procs:
        q.wait()
    bad = []
    for n in range(every, to + 1, every):
        a = os.path.join(outdir, 'ref_%09d.png' % n)
        b = os.path.join(outdir, 'cur_%09d.png' % n)
        if not (os.path.exists(a) and os.path.exists(b)):
            continue
        if hashlib.md5(open(a, 'rb').read()).digest() != hashlib.md5(open(b, 'rb').read()).digest():
            bad.append(n)
    print('frames compared:', to // every, ' different:', bad[:20])
    print('images in', outdir)
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
