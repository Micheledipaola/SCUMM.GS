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
SCRATCH = set('PadreNo PadreCd ObjNo DstX DstY BlkW BlkH ObjIdx ObjCd ObjImgOff SrcOff AggIdx ClipOn ObjFound ObjTabLen NumRoomObj ScanIdx ScanObj TmpW TmpW2 Riga RigaX ColX ColByte PixOff RunLen RunByte ColLo ColHi Dither Dispari FatteOra FineTratto ColFuori RigaXF ClipX1 ClipX2 ClipY1 ClipY2 PadreLen SrcIdx'.split())


def visita(p, S, mem, cpu, rooms, loops):
    """Scenario: start from the saved game, then go into each room and let the
    player character walk about, with every guarded routine being checked."""
    RIT = 0xFFF0
    def step():
        pc = (cpu.pbr << 16) | cpu.pc
        if pc == 0xE10000:
            k = cpu.x; r = cpu.pop16(); bk = cpu.pop8(); p.mondo.tool(k)
            cpu.pbr, cpu.pc = bk, (r + 1) & 0xFFFF; return
        if pc == 0xE100A8:
            r = cpu.pop16(); bk = cpu.pop8(); i = (bk << 16) | ((r + 1) & 0xFFFF)
            p.mondo.gsos_call(mem.w(i), mem.l(i + 2)); cpu.pbr, cpu.pc = bk, (r + 7) & 0xFFFF; return
        cpu.passo()
    def chiama(nome, a=None):
        ad = S[nome]; cpu.pbr, cpu.pc = ad >> 16, ad & 0xFFFF; cpu.e = False; cpu.p &= ~0x30
        if a is not None: cpu.a = a
        cpu.push16((RIT - 1) & 0xFFFF)
        while cpu.pc != RIT: step()
    ML = S['MainLoop']
    p.corri(passi=12_000_000)
    while ((cpu.pbr << 16) | cpu.pc) != ML: step()
    sS, sD, sB = cpu.s, cpu.d, cpu.dbr
    def torna():
        cpu.pbr, cpu.pc = ML >> 16, ML & 0xFFFF; cpu.s, cpu.d, cpu.dbr = sS, sD, sB
        cpu.e = False; cpu.p &= ~0x30
    def giri(k):
        n = 0
        while n < k:
            if ((cpu.pbr << 16) | cpu.pc) == ML: n += 1
            step()
    cpu.a = 108; chiama('StartScript'); torna(); giri(40)
    mem.setw(S['PosI'], 0); mem.setw(S['CurSlot'], 0); mem.setw(S['SlotNum'], 7)
    mem.setw(S['SlotStat'], 1); mem.setw(S['SlotWhere'], 0)
    chiama('CaricaPos'); torna(); mem.setw(S['SlotStat'], 0); giri(30)
    ego = mem.w(S['Vars'] + 2 * 1) if False else p.var('Vars', 0)
    for r in rooms:
        cpu.a = r; chiama('ChangeRoom'); torna(); giri(30)
        x = p.var('ActX', ego)
        for dx in (60, -50, 80):
            mem.setw(S['ActDstX'] + 2 * ego, max(10, x + dx))
            mem.setw(S['ActDstY'] + 2 * ego, p.var('ActY', ego))
            mem.setw(S['ActMoving'] + 2 * ego, 1)
            giri(loops)
        print('room', r, 'visited', flush=True)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    opt = dict(a[2:].split('=') for a in sys.argv[1:] if a.startswith('--') and '=' in a)
    if 'save' in opt:                        # a folder holding SAVE0, the game to start from
        os.environ['SCUMM_SALVA'] = opt['save']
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

    # The object picture cache (ObjDecode) fills only with the fast path on:
    # its block and bookkeeping, and the direct-page pointers its copy uses
    # (zpSrcR, zpDstR) and DecodeRLE's own (zpPix2), may differ.
    oc = [(S[n] & 0xFFFFFF, sz) for n, sz in (('OcTab', 24 * 16), ('OcEnd', 2), ('OcUsed', 2),
          ('OcSize', 2), ('OcRow', 2), ('OcRighe', 2), ('OcDir', 2), ('OcPari', 2),
          ('OcRoom', 2), ('OcOk', 2), ('OcBase', 4)) if n in S]

    def cache(d):
        for a, sz in oc:
            if a <= d < a + sz:
                return True
        if 'OcBase' in S and mem.w(S['OcBase'] + 2) | mem.w(S['OcBase']):
            b = mem.l(S['OcBase']) & 0xFFFFFF
            if b <= d < b + 8192:
                return True
        dp = mem.w(S['GameDP']) if 'GameDP' in S else 0
        return dp + 0x38 <= d < dp + 0x3C or dp + 0xAA <= d < dp + 0xB2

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
                diff = [d for d in diff if d not in ignore and not cache(d)]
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
    if 'rooms' in opt:
        visita(p, S, mem, cpu, [int(x) for x in opt['rooms'].split(',')],
               int(opt.get('loops', 60)))
    else:
        p.corri(passi=to)
    cpu.passo = orig_passo
    print('entries seen:', seen, ' differences:', len(bad))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
