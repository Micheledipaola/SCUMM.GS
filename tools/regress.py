#!/usr/bin/env python3
"""regress.py - does a change to the engine still draw what it drew?

Optimisations must not change a single pixel. This runs the same story twice
on the emulated IIGS: once with the fast paths switched off (the REFERENCE:
GeoFill is turned into a bare RTS, so every object is looked up the slow way)
and once as built. Every few million steps both take a screenshot, and any
difference is reported with the step it appeared at.

    python3 tools/regress.py DATA_DIR [--to=PASSES] [--every=PASSES] [--keep=DIR] [--nofast]

--to and --every count passes of the main loop (defaults 3000 and 100): game
time and the heartbeat follow them, so the two runs see the same frames.
--nofast also sets NoFast=1 in the reference (cel cache, zpObj, the skipped
compose of other rooms' objects, DecodeRLE's clipped columns).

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


def worker(dati, modo, to, every, outdir, nofast=False):
    sys.path.insert(0, HERE)
    from prova import Partita
    p = Partita(dati=dati, omf=os.path.join(ROOT, 'src', 'SCUMM'),
                listato=os.path.join(ROOT, 'src', 'SCUMM_Output.txt'))
    if modo == 'ref':
        for nome in REF_PATCHES:
            if nome in p.S:
                p.mem.m[p.S[nome]] = 0x60
        # SlamGen starts "lda SlamOn / beq": as "stz SlamOn / rts" the
        # reference copies the window with MVN, the build through the stack.
        if 'SlamGen' in p.S:
            p.mem.m[p.S['SlamGen']] = 0x9C
            p.mem.m[p.S['SlamGen'] + 3] = 0x60
        if nofast and 'NoFast' in p.S:
            p.mem.setw(p.S['NoFast'], 1)
    # Game time follows the main loop, not the instructions: GetTick says
    # one tick per pass and the heartbeat (the music) beats once a pass. A
    # fast path that only changes what a pass costs then leaves both runs
    # walking through the same frames in the same order, where counting
    # instructions put the slower reference behind in every animation.
    ML = p.S['MainLoop']
    n = [0]
    otool = p.mondo.tool

    def tool(k):
        if k == 0x2503:                             # GetTick
            p.mondo.metti32(n[0])
            return
        otool(k)
    p.mondo.tool = tool

    def tr(c):
        if ((c.pbr << 16) | c.pc) != ML or getattr(p.mondo, 'in_hb', False):
            return
        n[0] += 1
        if getattr(p.mondo, 'hb', None):
            p.batte()
        p.mondo.hb_next = 1 << 62                   # no beat from the cycles
        if n[0] % every == 0:
            p.png(os.path.join(outdir, '%s_%09d.png' % (modo, n[0])))
    p.cpu.tracciamento = tr
    p.mondo.hb_next = 1 << 62
    p.corri(fino=lambda p: n[0] >= to, passi=10 ** 12, ogni=1000)
    print('done', modo, n[0], 'passes', flush=True)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    opt = dict(a[2:].split('=') for a in sys.argv[1:] if a.startswith('--') and '=' in a)
    if args and args[0] == '--worker':
        return
    dati = args[0]
    to = int(opt.get('to', 3000))                 # main-loop passes
    every = int(opt.get('every', 100))
    outdir = opt.get('keep') or tempfile.mkdtemp(prefix='regress_')
    os.makedirs(outdir, exist_ok=True)
    if 'worker' in opt:
        return worker(dati, opt['worker'], to, every, outdir, '--nofast' in sys.argv)
    procs = [subprocess.Popen([sys.executable, __file__, dati, '--worker=' + m,
                               '--to=%d' % to, '--every=%d' % every,
                               '--keep=' + outdir] + (['--nofast'] if '--nofast' in sys.argv else []))
             for m in ('ref', 'cur')]
    for q in procs:
        q.wait()
    bad = []
    for n in range(every, to + 1, every):
        a = os.path.join(outdir, 'ref_%09d.png' % n)
        b = os.path.join(outdir, 'cur_%09d.png' % n)
        if not (os.path.exists(a) and os.path.exists(b)):
            bad.append(n)                           # a run that stopped is a failure
            continue
        if hashlib.md5(open(a, 'rb').read()).digest() != hashlib.md5(open(b, 'rb').read()).digest():
            bad.append(n)
    print('frames compared:', to // every, ' different:', bad[:20])
    print('images in', outdir)
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
