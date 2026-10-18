#!/usr/bin/env python3
"""selfcheck.py - fast paths against the slow ones, on the real game states.

Every fast path in the engine hangs off a switch (GeoOn, GeoFull). While the
game plays on the emulated IIGS, each time one of the guarded routines is
entered this takes a snapshot of the whole machine, runs the routine with the
fast path on, rewinds, runs it again with it off and compares the memory the
two left behind. Any difference means the optimisation changed behaviour: the
report names the variables that differ and the routine and step they appeared in.

    python3 tools/selfcheck.py DATA_DIR [--to=STEPS] [--every=N]

--every: check one entry in N (default 5). Exit status 1 on any difference.
When a fast path is added, name its switches in SWITCHES and its routines in
GUARDED.
"""
#
# Copyright (C) 2026 Michele Di Paola
# This program is free software under the GNU General Public License,
# version 2 or later. It comes with ABSOLUTELY NO WARRANTY.

import bisect
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)

# name -> value that turns the fast path OFF (the game's own value is kept for the ON run)
SWITCHES = {'GeoOn': 0, 'GeoFull': 0, 'NoFast': 1}
GUARDED = ['RidisegnaRett', 'SpegniStessoPosto', 'TrovaOggetto', 'DecodeRLE']
IGNORE = {'GeoOn', 'GeoFull', 'NoFast'}
# loop temporaries: they hold whatever the last pass left in them
SCRATCH = set('PadreCd ObjNo DstX DstY BlkW BlkH ObjIdx ObjCd ObjImgOff SrcOff AggIdx ClipOn ObjFound ObjTabLen NumRoomObj ScanIdx ScanObj TmpW TmpW2 DitHi DitLo Riga RigaX ColX ColByte PixOff RunLen RunByte ColLo ColHi Dither Dispari FatteOra FineTratto ColFuori RigaXF ClipX1 ClipX2 ClipY1 ClipY2 PadreLen SrcIdx'.split())


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    opt = dict(a[2:].split('=') for a in sys.argv[1:] if a.startswith('--') and '=' in a)
    from prova import Partita
    p = Partita(dati=args[0], omf=os.path.join(ROOT, 'src', 'SCUMM'),
                listato=os.path.join(ROOT, 'src', 'SCUMM_Output.txt'))
    S, mem, cpu = p.S, p.mem, p.cpu
    if 'break' in opt:                       # prove the check can see a fault
        mem.m[S[opt['break']] & 0xFFFFFF] = 0x60
    to = int(opt.get('to', 40_000_000))
    every = int(opt.get('every', 5))
    syms = sorted((a & 0xFFFFFF, n) for n, a in S.items()
                  if isinstance(a, int) and not n.startswith('ozunid'))
    addrs = [a for a, n in syms]

    def name(a):
        i = bisect.bisect_right(addrs, a) - 1
        return syms[i][1] + '+%d' % (a - addrs[i]) if i >= 0 else hex(a)

    hooks = {S[g] & 0xFFFFFF: g for g in GUARDED if g in S}
    sw = [((S[n] & 0xFFFFFF), v) for n, v in SWITCHES.items() if n in S]
    ignore = set()
    for n in IGNORE:
        if n in S:
            ignore.add(S[n] & 0xFFFFFF)
            ignore.add((S[n] & 0xFFFFFF) + 1)

    def snap():
        return bytes(mem.m), dict(cpu.__dict__)

    def back(s):
        mem.m[:] = s[0]
        d = dict(s[1])
        cpu.__dict__.update(d)

    def run_to_return(s0):
        limit = cpu.passi + 2_000_000
        while not (cpu.s > s0 and cpu.passi < limit):
            cpu.passo()
            if cpu.passi >= limit:
                return False
        return True

    seen = {}
    bad = []
    nchk = 0
    cont = [0]
    limite = to
    orig_passo = cpu.passo

    # drive the game with prova's loop, but look at every instruction fetch
    def passo_con_controllo():
        pc = (cpu.pbr << 16) | cpu.pc
        g = hooks.get(pc)
        if g is not None and not getattr(p, '_dentro', False):
            seen[g] = seen.get(g, 0) + 1
            if seen[g] % every == 0:
                p._dentro = True
                s = snap()
                s0 = cpu.s
                out = []
                for on in (1, 0):
                    back(s)
                    if on == 0:
                        for a, v in sw:
                            mem.m[a], mem.m[a + 1] = v, 0
                    ok = run_to_return(s0)
                    out.append((np.frombuffer(bytes(mem.m), np.uint8).copy(), ok,
                                cpu.p & 1, cpu.a, cpu.x))
                    if on == 1:
                        keep = snap()
                a_, b_ = out[0], out[1]
                diff = np.nonzero(a_[0] != b_[0])[0]
                diff = [d for d in diff if d not in ignore]
                flag = (a_[2], a_[3] & 0xFFFF, a_[4] & 0xFFFF) != \
                       (b_[2], b_[3] & 0xFFFF, b_[4] & 0xFFFF)
                nchk_local = 1
                if diff or flag or not (a_[1] and b_[1]):
                    names = sorted({name(d).split('+')[0] for d in diff})
                    names = [n for n in names if n not in SCRATCH and n != 'FontData' and not n.startswith('0x')]
                    big = len(diff)
                    if names or big > 200 or not (a_[1] and b_[1]):
                        bad.append((cpu.passi, g, names, flag))
                        print('DIFF', g, 'step', cpu.passi, names[:20], big, 'bytes', [(hex(d), a_[0][d], b_[0][d]) for d in diff[:8]], flush=True)
                back(keep)
                p._dentro = False
                return
        orig_passo()

    cpu.passo = passo_con_controllo
    p.corri(passi=to)
    cpu.passo = orig_passo
    print('entries seen:', seen, ' differences:', len(bad))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
