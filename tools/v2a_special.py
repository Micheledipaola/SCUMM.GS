#!/usr/bin/env python3
"""v2a_special.py - the Amiga V2 sounds that are a little program, as ZMUS events.

ScummVM's player_v2a.cpp (GPL-2.0-or-later) plays most Amiga sounds of Zak
and Maniac as a sample started once; the "special" ones change volume or
pitch every frame, restart, or run several channels. Each class below is
that class, ported: start() and update() call the same four Paula
operations - start a channel, set its frequency, set its volume, stop it -
and update() runs at 60 Hz, as there (the Amiga music timer over four).

compile() runs one of them frame by frame and turns the operations into
the extra-voice events of ZMUS (zak_music.py): the samples are loaded into
DOC RAM when the sound starts, a channel is an oscillator (or two, left
and right, for a channel in the middle), its frequency moves with event 3
(the phase is kept), its volume with event 4 (the byte).
"""
#
# Copyright (C) 2026 Michele Di Paola
# This program is free software under the GNU General Public License,
# version 2 or later. It comes with ABSOLUTELY NO WARRANTY.

import struct

import numpy as np
from scipy import signal

import sample_zmus as S

BASE = 3579545
VOL_FULL = 122          # DOC volume byte for Amiga volume 63: step 1 (ZmVolTab), as the simple sounds
TMAX = 60 * 120         # two minutes: a sound still going then is a loop


class Mod:
    """The four Paula operations, written down frame by frame."""

    def __init__(self):
        self.t = 0
        self.ops = []

    def start(self, ch, off, size, rate, vol, loop_end, pan=0):
        self.ops.append((self.t, 'start', ch, off, size, rate, vol, loop_end, pan))

    def freq(self, ch, rate):
        self.ops.append((self.t, 'freq', ch, rate))

    def vol(self, ch, vol):
        self.ops.append((self.t, 'vol', ch, vol))

    def stop(self, ch):
        self.ops.append((self.t, 'stop', ch))


# --- the classes, as player_v2a.cpp has them -------------------------------

class SingleLoopedPitchbend:
    def __init__(s, off, size, f1, f2, vol, step):
        s.off, s.size, s.f1, s.f2, s.v, s.step = off, size, f1, f2, vol, step
        s.nch = 1

    def start(s, m):
        s.cur = s.f1
        m.start(0, s.off, s.size, BASE / s.cur, (s.v << 2) | (s.v >> 4), s.size)

    def update(s, m):
        if s.f1 < s.f2:
            s.cur += s.step
            if s.cur > s.f2:
                s.cur = s.f2
            else:
                m.freq(0, BASE / s.cur)
        else:
            s.cur -= s.step
            if s.cur < s.f2:
                s.cur = s.f2
            else:
                m.freq(0, BASE / s.cur)
        return True


class Special_ManiacDing:
    def __init__(s, off, size, freq, f_in, f_out):
        s.off, s.size, s.f, s.fi, s.fo = off, size, freq, f_in, f_out
        s.nch = 1

    def start(s, m):
        s.cur, s.dir = 1, 0
        m.start(0, s.off, s.size, BASE / s.f, s.cur, s.size)

    def update(s, m):
        if s.dir == 0:
            s.cur += s.fi
            if s.cur > 0x3F:
                s.cur, s.dir = 0x3F, 1
        else:
            s.cur -= s.fo
            if s.cur < 1:
                return False
        m.vol(0, (s.cur << 2) | (s.cur >> 4))
        return True


class Special_ZakStereoDing:
    def __init__(s, off, size, f1, f2, f_in, f_out):
        s.off, s.size, s.f1, s.f2, s.fi, s.fo = off, size, f1, f2, f_in, f_out
        s.nch = 2

    def start(s, m):
        s.cur, s.dir = 1, 0
        m.start(0, s.off, s.size, BASE / s.f1, 1, s.size, -127)
        m.start(1, s.off, s.size, BASE / s.f2, 1, s.size, 127)

    def update(s, m):
        if s.dir == 0:
            s.cur += s.fi
            if s.cur > 0x3F:
                s.cur, s.dir = 0x3F, 1
        else:
            s.cur -= s.fo
            if s.cur < 1:
                return False
        m.vol(0, (s.cur << 1) | (s.cur >> 5))
        m.vol(1, (s.cur << 1) | (s.cur >> 5))
        return True


class Special_ManiacTentacle:
    def __init__(s, off, size, f1, f2, step):
        s.off, s.size, s.f1, s.f2, s.step = off, size, f1, f2, step
        s.nch = 1

    def start(s, m):
        s.cur, s.v = s.f1, 0x3F
        m.start(0, s.off, s.size, BASE / s.cur, (s.v << 2) | (s.v >> 4), s.size)

    def update(s, m):
        if s.cur > s.f2:
            s.v = 0x3F + s.f2 - s.cur
        if s.v < 1:
            return False
        s.cur += s.step
        m.freq(0, BASE / s.cur)
        m.vol(0, (s.v << 2) | (s.v >> 4))
        return True


class Special_ManiacPhone:
    def __init__(s, off, size, f1, v1, f2, v2, frames, playw, loopw):
        s.off, s.size, s.f1, s.v1, s.f2, s.v2 = off, size, f1, v1, f2, v2
        s.dur, s.pw, s.lw = frames, playw, loopw
        s.nch = 2

    def on(s, m):
        m.start(0, s.off, s.size, BASE / s.f1, (s.v1 << 1) | (s.v1 >> 5), s.size, -127)
        m.start(1, s.off, s.size, BASE / s.f2, (s.v2 << 1) | (s.v2 >> 5), s.size, 127)

    def start(s, m):
        s.on(m)
        s.ticks = s.loop = 0

    def update(s, m):
        if s.loop == s.pw:
            m.stop(0)
            m.stop(1)
        if s.loop == s.lw:
            s.loop = 0
            s.on(m)
        s.loop += 1
        s.ticks += 1
        return s.ticks < s.dur


class Special_Maniac46:
    def __init__(s, off, size, freq, vol, loopw, nloops):
        s.off, s.size, s.f, s.v, s.lw, s.n = off, size, freq, vol, loopw, nloops
        s.nch = 1

    def on(s, m):
        m.start(0, s.off, s.size, BASE / s.f, (s.v << 2) | (s.v >> 4), 0)

    def start(s, m):
        s.on(m)
        s.loop = s.ctr = 0

    def update(s, m):
        s.loop += 1
        if s.loop == s.lw:
            s.loop = 0
            s.ctr += 1
            if s.ctr == s.n:
                return False
            m.stop(0)
            s.on(m)
        return True


class Special_ManiacTypewriter:
    def __init__(s, off, size, freq, vol, ndurs, durs, looped):
        s.off, s.size, s.f, s.v = off, size, freq, vol
        s.durs, s.looped = list(durs[:ndurs]), looped
        s.nch = 1

    def on(s, m):
        m.start(0, s.off, s.size, BASE / s.f, (s.v << 2) | (s.v >> 4), 0)

    def start(s, m):
        s.on(m)
        s.cd = 0
        s.ticks = s.durs[s.cd]
        s.cd += 1

    def update(s, m):
        s.ticks -= 1
        if not s.ticks:
            if s.cd == len(s.durs):
                if s.looped:
                    s.cd = 0
                else:
                    return False
            m.stop(0)
            s.on(m)
            s.ticks = s.durs[s.cd]
            s.cd += 1
        return True


class Special_Zak37:
    def __init__(s, off, size, freq, vol):
        s.off, s.size, s.f, s.v = off, size, freq, vol
        s.nch = 1

    def start(s, m):
        s.cur = s.v << 2
        m.start(0, s.off, s.size, BASE / s.f, s.cur, s.size)

    def update(s, m):
        s.cur -= 1
        if not s.cur:
            return False
        m.vol(0, s.cur)
        return True


class Special_ZakAirplane:
    def __init__(s, off, size, f1, f2):
        s.off, s.size, s.f1, s.f2 = off, size, f1, f2
        s.nch = 1

    def start(s, m):
        s.cur, s.v, s.ticks = s.f1, 0x3F, 0
        m.start(0, s.off, s.size, BASE / s.cur, (s.v << 2) | (s.v >> 4), s.size)

    def update(s, m):
        s.ticks += 1
        if s.ticks < 4:
            return True
        s.ticks = 0
        if s.cur == s.f2:
            s.v -= 1
            if s.v == 0:
                return False
            m.vol(0, (s.v << 2) | (s.v >> 4))
        else:
            s.cur += 1 if s.f1 < s.f2 else -1
            m.freq(0, BASE / s.cur)
        return True


class Special_Maniac69:
    def __init__(s, off, size, freq, vol):
        s.off, s.size, s.f, s.v = off, size, freq, vol
        s.nch = 1

    def start(s, m):
        s.cv = (s.v << 3) | (s.v >> 3)
        s.cf = s.f
        m.start(0, s.off, s.size, BASE / s.cf, s.cv >> 1, s.size)

    def update(s, m):
        s.cf += 2
        m.freq(0, BASE / s.cf)
        s.cv -= 1
        if s.cv == 0:
            return False
        m.vol(0, s.cv >> 1)
        return True


class Special_Maniac59:
    def __init__(s, off, size, f1, f2, step, vol):
        s.off, s.size, s.f1, s.f2, s.step, s.v = off, size, f1, f2, step, vol
        s.nch = 1

    def start(s, m):
        s.cf, s.dir = s.f1, 2
        m.start(0, s.off, s.size, BASE / s.cf, (s.v << 2) | (s.v >> 4), s.size)

    def update(s, m):
        if s.dir == 2:
            s.cf += s.step
            if s.cf > s.f2:
                s.cf, s.dir = s.f2, 1
            m.freq(0, BASE / s.cf)
        elif s.dir == 1:
            s.cf -= s.step
            if s.cf < s.f1:
                s.cf, s.dir = s.f1, 0
            m.freq(0, BASE / s.cf)
        return True


class Special_Maniac61:
    def __init__(s, off, size, f1, f2):
        s.off, s.size, s.f1, s.f2 = off, size, f1, f2
        s.nch = 1

    def start(s, m):
        s.cf, s.cv = s.f1, 0x3F
        m.start(0, s.off, s.size, BASE / s.cf, (s.cv << 2) | (s.cv >> 4), s.size)

    def update(s, m):
        s.cf += 1
        if not (s.cf & 3):
            s.cv -= 1
        if s.cf == s.f2 or s.cv == 0:
            return False
        m.freq(0, BASE / s.cf)
        m.vol(0, (s.cv << 2) | (s.cv >> 4))
        return True


class Special_Maniac44:
    STEPS = (0, 2, 2, 3, 4, 8, 15, 2)

    def __init__(s, o1, s1, o2, s2, f1, f2, vol):
        s.o1, s.s1, s.o2, s.s2, s.f1, s.f2, s.v = o1, s1, o2, s2, f1, f2, vol
        s.nch = 2

    def on(s, m, off, size):
        v = (s.v << 1) | (s.v >> 5)
        m.start(0, off, size, BASE / s.cf, v, size, -127)
        m.start(1, off, size, BASE / (s.cf + 3), v, size, 127)

    def start(s, m):
        s.loop, s.step, s.cf = 1, 2, s.f1
        s.on(m, s.o1, s.s1)

    def update(s, m):
        m.freq(0, BASE / s.cf)
        m.freq(1, BASE / (s.cf + 3))
        s.cf -= s.step
        if s.loop == 7:
            return s.cf > 0 and BASE // s.cf < 65536
        if s.cf >= s.f2:
            return True
        s.cf = s.f1
        s.loop += 1
        s.step = s.STEPS[s.loop]
        if s.loop == 7:
            m.stop(0)
            m.stop(1)
            s.on(m, s.o2, s.s2)
        return True


def _tri(f, st, lo, hi):
    f = (f + st) & 0xFFFF
    if f <= lo:
        f, st = lo, -st
    if f >= hi:
        f, st = hi, -st
    return f, st


class Special_Maniac32:
    # the four sweeps come round together only after 11232 frames: loop
    # after 864 (16, 32 and 108 fit, the fourth jumps a little) and move
    # the pitch every other frame, so the loop stays under 14 KB
    loop_at = (2, 866)

    def __init__(s, o1, s1, o2, s2, vol):
        s.o1, s.s1, s.o2, s.s2, s.v = o1, s1, o2, s2, vol
        s.nch = 4

    def start(s, m):
        s.f = [0x2D0, 0x122, 0x2BC, 0x10E]
        s.st = [-10, 10, -5, 7]
        m.start(0, s.o1, s.s1, BASE / s.f[0], s.v, s.s1, -127)
        m.start(1, s.o2, s.s2, BASE / s.f[1], s.v, s.s2, 127)
        m.start(2, s.o1, s.s1, BASE / s.f[2], s.v, s.s1, 127)
        m.start(3, s.o2, s.s2, BASE / s.f[3], s.v, s.s2, -127)

    def update(s, m):
        lim = [(0xAA, 0xFA), (0x19A, 0x3B6)] * 2
        for i in range(4):
            s.f[i], s.st[i] = _tri(s.f[i], s.st[i], *lim[i])
        if not m.t & 1:
            for i in range(4):
                m.freq(i, BASE / s.f[i])
        return True


class Special_Zak70:
    def __init__(s, off, size, f1, f2, f3, f4, vol):
        s.off, s.size, s.fs, s.v = off, size, (f1, f2, f3, f4), vol
        s.nch = 4

    def start(s, m):
        for i, pan in enumerate((-127, 127, 127, -127)):
            m.start(i, s.off, s.size, BASE / s.fs[i], s.v, s.size, pan)

    def update(s, m):
        return True


class Special_Zak101(Special_Zak70):
    def __init__(s, off, size, f1, f2, f3, f4, vol, dur):
        Special_Zak70.__init__(s, off, size, f1, f2, f3, f4, vol)
        s.dur = dur

    def start(s, m):
        Special_Zak70.start(s, m)
        s.ticks = s.dur

    def update(s, m):
        s.ticks -= 1
        if not s.ticks:
            return False
        if s.ticks < s.v:
            for i in range(4):
                m.vol(i, s.ticks)
        return True


class Special_Zak71:
    def __init__(s, off, size):
        s.off, s.size = off, size
        s.nch = 4

    def start(s, m):
        s.f = [0xC8, 0x190, 0x320, 0x640]
        s.v = 0x78
        for i, pan in enumerate((-127, 127, 127, -127)):
            m.start(i, s.off, s.size, BASE / s.f[i], min((s.v >> 1) + 3, 0x32), s.size, pan)

    def update(s, m):
        for i, d in enumerate((0x14, 0x1E, 0x32, 0x50)):
            s.f[i] = (s.f[i] + d) & 0xFFFF
            m.freq(i, BASE / s.f[i])
        s.v -= 1
        if s.v == 0:
            return False
        for i in range(4):
            m.vol(i, min((s.v >> 1) + 3, 0x32))
        return True


class Special_Zak99:
    def __init__(s, off, size, f1, f2, vol):
        s.off, s.size, s.f1, s.f2, s.v = off, size, f1, f2, vol
        s.nch = 1

    def start(s, m):
        s.cf = s.f1
        m.start(0, s.off, s.size, BASE / s.cf, (s.v << 2) | (s.v >> 4), s.size)
        s.rate, s.ctr, s.hold = 8, 100, 30

    def update(s, m):
        if s.cf >= s.f2:
            m.freq(0, BASE / s.cf)
            s.cf -= s.rate
            s.ctr = (s.ctr - 1) & 0xFFFF
            if s.ctr:
                return True
            s.rate = max(2, s.rate - 1)
        else:
            s.hold -= 1
            if not s.hold:
                return False
        return True


class Special_Zak54:
    def __init__(s, o1, s1, o2, s2, freq):
        s.o1, s.s1, s.o2, s.s2, s.f = o1, s1, o2, s2, freq
        s.nch = 1

    def start(s, m):
        s.v = 0xFC
        m.start(0, s.o1, s.s1, BASE / s.f, s.v, 0)
        s.loop = s.s1 * s.f * 60 // BASE

    def update(s, m):
        if not s.loop:
            s.v -= 1
            if not s.v:
                return False
            m.vol(0, s.v)
        else:
            s.loop -= 1
            if not s.loop:
                m.stop(0)
                m.start(0, s.o2, s.s2, BASE / s.f, s.v, s.s2)
        return True


class Special_Zak110:
    def __init__(s, o1, s1, o2, s2, f1, f2):
        s.o1, s.s1, s.o2, s.s2, s.f1, s.f2 = o1, s1, o2, s2, f1, f2
        s.nch = 2

    def start(s, m):
        s.loop, s.v, s.beep = 0, 0x1500, 0

    def state(s):
        return (s.loop, s.v, s.beep & 7)

    def update(s, m):
        v = ((s.v >> 7) & 0x7E) | ((s.v >> 15) & 1)
        s.beep += 1
        for ch, mask, off, size, f, pan in ((0, 3, s.o1, s.s1, s.f1, -127),
                                            (1, 7, s.o2, s.s2, s.f2, 127)):
            k = s.beep & mask
            if k == 0:
                m.stop(ch)
            elif k == 1:
                m.start(ch, off, size, BASE / f, v, size, pan)
            else:
                m.vol(ch, v)
        if s.loop == 0:
            s.v += 0x80
            if s.v == 0x4000:
                s.v, s.loop = 0x3F00, 1
        elif s.loop == 1:
            s.v -= 0x20
            if s.v == 0x2000:
                s.loop = 2
        return True


class Special_Zak32:
    def __init__(s, o1, o2, s1, s2):
        s.o1, s.o2, s.s1, s.s2 = o1, o2, s1, s2
        s.nch = 2

    def start(s, m):
        s.loop, s.fm, s.f = 1, -4, 0xC8
        m.start(0, s.o1, s.s1, BASE / s.f, 0x7F, s.s1, -127)
        m.start(1, s.o1, s.s1, BASE / (s.f + 3), 0x7F, s.s1, 127)

    def update(s, m):
        if s.loop < 7:
            m.freq(0, BASE / s.f)
            m.freq(1, BASE / (s.f + 3))
            s.f += s.fm
            if s.f <= 0x80:
                s.fm = -s.fm
            elif s.f >= 0xC8:
                s.fm = -s.fm
                s.loop += 1
                if s.loop == 7:
                    s.f, s.fm = 0xC8, 2
            return True
        if s.loop == 7:
            m.stop(0)
            m.stop(1)
            m.start(0, s.o2, s.s2, BASE / s.f, 0x7F, s.s2, -127)
            m.start(1, s.o2, s.s2, BASE / (s.f + 3), 0x7F, s.s2, 127)
            s.loop += 1
        else:
            m.freq(0, BASE / s.f)
            m.freq(1, BASE / (s.f + 3))
        s.f -= s.fm
        return s.f > 0


class Special_Zak52:
    def __init__(s, off, size):
        s.off, s.size = off, size
        s.nch = 1

    def start(s, m):
        s.cf = 0x312
        m.start(0, s.off, s.size, BASE / s.cf, 0xFF, s.size, -127)

    def update(s, m):
        v = min(0x3F, (s.cf - 0xC8) >> 3)
        v = (v << 2) | (v >> 4)
        m.freq(0, BASE / s.cf)
        m.vol(0, v)
        s.cf -= 1
        return s.cf >= 0x107


class Special_Zak61:
    """Zak62 too: `up` sweeps the other way."""
    up = False

    def __init__(s, off, size):
        s.off, s.size = off, size
        s.nch = 2

    def start(s, m):
        s.loop = 1
        s.cf = 0x80 if s.up else 0x1F4
        m.start(0, s.off, s.size, BASE / s.cf, 0x7F, s.size, -127)
        m.start(1, s.off, s.size, BASE / s.cf, 0, s.size, 127)

    def update(s, m):
        f = (s.loop << 4) + s.cf
        v = min(0x3F, (0x200 - f) if s.up else (f - 0x76))
        v = (v << 1) | (v >> 5)
        if s.loop in (0, 1):
            m.freq(s.loop, BASE / f)
            m.vol(s.loop, v)
        s.loop = (s.loop + 1) & 3
        if not s.loop:
            if s.up:
                s.cf += 4
                if s.cf >= 0x1F4:
                    return False
            else:
                s.cf -= 4
                if s.cf <= 0x80:
                    return False
        return True


class Special_Zak62(Special_Zak61):
    up = True


class Special_Zak82:
    def __init__(s, off, size):
        s.off, s.size = off, size
        s.nch = 4

    def start(s, m):
        s.loop, s.play = 0, 240
        s.w = [76, 10000, 10000, 10000]
        m.start(0, s.off, 2000, BASE / 0x479, 0xFF, 2000)

    def update(s, m):
        w = s.w
        w[0] -= 1
        if not w[0]:
            w[0] = 10000
            m.stop(0)
        else:
            w[1] -= 1
            if not w[1]:
                w[1] = 10000
                m.stop(0)
            else:
                w[2] -= 1
                if not w[2]:
                    w[2] = 10000
                    m.stop(2)
                else:
                    w[3] -= 1
                    if not w[3]:
                        w[3] = 10000
                        m.stop(1)
                        m.stop(3)
        s.play -= 1
        if s.play:
            return True
        s.loop += 1
        if s.loop == 1:
            m.start(0, s.off + 0x7D0, 6300, BASE / 0x479, 0x7F, 6300, -127)
            w[1], s.play = 241, 10
        elif s.loop == 2:
            m.start(2, s.off + 0x206C, 6292, BASE / 0x384, 0x7F, 6292, 127)
            w[2], s.play = 189, 20
        elif s.loop == 3:
            m.start(1, s.off + 0x7D0, 6300, BASE / 0x1E0, 0x7F, 6300, 127)
            m.start(3, s.off + 0x7D0, 6300, BASE / 0x1E0, 0x7F, 6300, -127)
            w[3], s.play = 101, 120
        else:
            return False
        return True


class Special_Zak86:
    def __init__(s, off, size):
        s.off, s.size = off, size
        s.nch = 1

    def ding(s, m):
        m.start(0, s.off + 0x2B8E, 32, BASE / 0x96, 0, 32)
        s.mode, s.v, s.vm = 0, 0, 16

    def start(s, m):
        s.ding(m)

    def update(s, m):
        if s.mode == 0:
            m.vol(0, (s.v << 2) | (s.v >> 4))
            if s.v + s.vm > 0:
                s.v += s.vm
                if s.v > 0x3F:
                    s.v, s.vm = 0x3F, -4
                return True
            m.stop(0)
            s.mode = 1
            m.start(0, s.off, 0x2B8E, BASE / 0x152, 0x3F, 0)
            s.vm = 100
        else:
            s.vm -= 1
            if not s.vm:
                s.ding(m)
        return True


class Special_Zak98:
    def __init__(s, off, size):
        s.off, s.size = off, size
        s.nch = 4

    def start(s, m):
        s.f = [0x1E0, 0x3E8, 0x200, 0x408]
        s.v = [0x3F] * 4
        s.fm, s.vm = 4, [-2, -1]
        for i, pan in enumerate((-127, 127, 127, -127)):
            m.start(i, s.off, s.size, BASE / s.f[i], s.v[i], s.size, pan)

    def update(s, m):
        if not m.t & 1:                         # every other frame: half the events
            for i in range(4):
                m.freq(i, BASE / s.f[i])
                m.vol(i, s.v[i])
        for i, mn in enumerate((0x2E, 0x32)):
            s.v[i] += s.vm[i]
            if s.v[i] > 0x3F:
                s.v[i], s.vm[i] = 0x3F, -s.vm[i]
            elif s.v[i] < mn:
                s.v[i], s.vm[i] = mn, -s.vm[i]
            s.v[i + 2] = s.v[i]
        s.f[0] += s.fm
        if s.f[0] > 0x2BC:
            s.f[0], s.fm = 0x2BC, -s.fm
        elif s.f[0] < 0x1E0:
            s.f[0], s.fm = 0x1E0, -s.fm
        s.f[2] = s.f[0] + 0x20
        return True


CLASSES = {
    'SingleLoopedPitchbend': SingleLoopedPitchbend,
    'Special_ManiacDing': Special_ManiacDing,
    'Special_ZakStereoDing': Special_ZakStereoDing,
    'Special_ManiacTentacle': Special_ManiacTentacle,
    'Special_ManiacPhone': Special_ManiacPhone,
    'Special_Maniac46': Special_Maniac46,
    'Special_ManiacTypewriter': Special_ManiacTypewriter,
    'Special_Zak37': Special_Zak37,
    'Special_ZakAirplane': Special_ZakAirplane,
    'Special_Maniac69': Special_Maniac69,
    'Special_Maniac59': Special_Maniac59,
    'Special_Maniac61': Special_Maniac61,
    'Special_Maniac44': Special_Maniac44,
    'Special_Maniac32': Special_Maniac32,
    'Special_Zak70': Special_Zak70,
    'Special_Zak101': Special_Zak101,
    'Special_Zak71': Special_Zak71,
    'Special_Zak99': Special_Zak99,
    'Special_Zak54': Special_Zak54,
    'Special_Zak110': Special_Zak110,
    'Special_Zak32': Special_Zak32,
    'Special_Zak52': Special_Zak52,
    'Special_Zak61': Special_Zak61,
    'Special_Zak62': Special_Zak62,
    'Special_Zak82': Special_Zak82,
    'Special_Zak86': Special_Zak86,
    'Special_Zak98': Special_Zak98,
}


def run(cls, args):
    """Frame by frame: (ops, end tick, loop or None, channels). A sound that
    never ends comes back to a state it was in: loop = (a, t), the frames
    a+1..t played again and again."""
    snd = CLASSES[cls](*args)
    m = Mod()
    snd.start(m)

    def state():
        if hasattr(snd, 'state'):
            return snd.state()
        return repr(sorted(vars(snd).items()))
    seen = {state(): 0}
    for t in range(1, TMAX):
        m.t = t
        if not snd.update(m):
            for ch in range(snd.nch):
                m.stop(ch)
            return m.ops, t, None, snd.nch
        if getattr(snd, 'loop_at', (0, 0))[1] == t:
            return m.ops, t, snd.loop_at, snd.nch
        k = state()
        if k in seen:
            return m.ops, t, (seen[k], t), snd.nch
        seen[k] = t
    raise ValueError('%s: no end and no loop in %d frames' % (cls, TMAX))


# --- into ZMUS ---------------------------------------------------------------

def _table(blob, off, size, looped, most):
    smp = np.frombuffer(bytes(blob[off:off + size]), np.int8).astype(np.float64)
    t = 256
    while t < min(size, most):
        t *= 2
    if looped or size > t:
        smp = signal.resample(smp, t)
        scale, n = t / size, t
    else:
        scale, n = 1.0, size
    pcm = np.full(t, 128.0)
    pcm[:n] = np.clip(np.round(smp), -127, 127) + 128
    code = {256: 0, 512: 1, 1024: 2, 2048: 3, 4096: 4, 8192: 5}[t]
    return bytes(np.clip(pcm, 1, 255).astype(np.uint8)), code, scale


def _vol_byte(vol, stereo):
    """A Paula volume as the DOC byte: (v<<2) for a channel in the middle,
    (v<<1) for one on a side, 63 being VOL_FULL either way."""
    v63 = vol / (2.0 if stereo else 4.0)
    return max(0, min(255, int(round(VOL_FULL * v63 / 63.0))))


PLACES = ((0xE0, 8192), (0xD0, 4096))


def _oscs(ch, pan):
    """A channel in the middle is two oscillators, one on each side."""
    if pan < 0:
        return [2 * ch]
    if pan > 0:
        return [2 * ch + 1]
    return [2 * ch, 2 * ch + 1]


def _fo(hz):
    return min(0xFFFF, S.doc_fo(hz))


def _once(op):
    """Frames a sample that is not looped plays for."""
    return max(1, int(np.ceil(60.0 * op[4] / op[5])))


def compile(blob, cls, args, cut=None):
    """(ZMUS event bytes, loop offset or None) for a special V2A sound.
    `cut`: a sound that would go on for ever stops after that many ticks
    (its PCjr version ends by itself and the scripts never stop it)."""
    ops, end, loop, nch = run(cls, args)
    if loop and cut:
        ops = [op for op in ops if op[0] < cut]
        for ch in range(nch):
            ops.append((cut, 'stop', ch))
        end, loop = cut, None
    body = loop[0] if loop else None            # frames after this one are the loop

    evs = []                                    # (tick, bytes with a delta byte in front)
    where = {}                                  # region -> (page, code, scale)
    held = {}                                   # page -> region
    state = {}                                  # ch -> [oscs, region, stereo, end of a one-shot or None, stopped]
    last = {}                                   # osc -> (kind, value): what it was told last

    def busy(page, t):
        for st in state.values():
            if where.get(st[1], (None,))[0] == page and not st[4] \
                    and (st[3] is None or st[3] > t):
                return True
        return False

    pinned = set()                              # the samples of a loop never leave

    def place(region, t):
        if region in where:
            return
        size = region[1]
        free = [(pg, most) for pg, most in PLACES
                if not busy(pg, t) and held.get(pg) not in pinned]
        if not free:
            raise ValueError('%s: no room for a sample at frame %d' % (cls, t))
        fits = [pm for pm in free if pm[1] >= size]
        pg, most = min(fits, key=lambda pm: pm[1]) if fits else max(free, key=lambda pm: pm[1])
        if body is not None and t > body:
            raise ValueError('%s: a sample loaded inside the loop' % cls)
        old = held.get(pg)
        if old is not None:
            del where[old]
        pcm, code, scale = _table(blob, region[0], size, region[2], most)
        where[region] = (pg, code, scale)
        held[pg] = region
        evs.append((t, S.upload_event(pg, pcm)))

    def say(t, osc, kind, value, b):
        if last.get(osc) == (kind, value):
            return
        last[osc] = (kind, value)
        evs.append((t, b))

    if body is not None:
        # a loop must find its samples in place each time round: load them all first
        regions = []
        for op in ops:
            if op[1] == 'start' and (op[3], op[4], op[7] != 0) not in regions:
                regions.append((op[3], op[4], op[7] != 0))
        if len(regions) > len(PLACES):
            raise ValueError('%s: %d samples in a loop' % (cls, len(regions)))
        for region in sorted(regions, key=lambda r: -r[1]):
            place(region, 0)
            pinned.add(region)
    reset = body is None
    for op in ops:
        t, kind, ch = op[0], op[1], op[2]
        if not reset and t > body:
            last.clear()                        # the loop comes round to here: say it all again
            reset = True
        if kind == 'start':
            _, _, _, off, size, rate, vol, loop_end, pan = op
            region = (off, size, loop_end != 0)
            place(region, t)
            page, code, scale = where[region]
            os_ = _oscs(ch, pan)
            if ch in state:
                for o in state[ch][0]:
                    if o not in os_:
                        evs.append((t, S.halt_event(o)))
                        last.pop(o, None)
            fo = _fo(rate * scale)
            state[ch] = [os_, region, pan != 0, None if loop_end else t + _once(op), False]
            for o in os_:
                evs.append((t, S.note_event(o, (page - 0x80) & 0xFF, code, fo, step=14)))
                last[o] = ('fo', fo)
                b = _vol_byte(vol, pan != 0)
                last.pop(o + 100, None)
                say(t, o + 100, 'vol', b, _vol(o, b))
        elif kind == 'freq' and ch in state and not state[ch][4]:
            os_, region = state[ch][:2]
            page, code, scale = where[region]
            fo = _fo(op[3] * scale)
            for o in os_:
                say(t, o, 'fo', fo,
                    struct.pack('<BBH', 0, 7 | 0x80 | (14 << 3), o | (3 << 8))
                    + struct.pack('<BBH', (page - 0x80) & 0xFF, (code << 3) | code, fo))
        elif kind == 'vol' and ch in state and not state[ch][4]:
            b = _vol_byte(op[3], state[ch][2])
            for o in state[ch][0]:
                say(t, o + 100, 'vol', b, _vol(o, b))
        elif kind == 'stop' and ch in state and not state[ch][4]:
            for o in state[ch][0]:
                evs.append((t, S.halt_event(o)))
                last.pop(o, None)
                last.pop(o + 100, None)
            state[ch][4] = True
    # a sample that is not looped ends on its own: halt the oscillator then,
    # unless the channel was started again or stopped before
    marks = sorted((op[0], op[2]) for op in ops if op[1] in ('start', 'stop'))
    for k, op in enumerate(ops):
        if op[1] == 'start' and op[7] == 0:
            t0, ch = op[0], op[2]
            t1 = t0 + _once(op)
            nxt = [t for t, c in marks if c == ch and t > t0]
            if (not nxt or nxt[0] > t1) and (loop is None or t1 <= loop[1]) \
                    and (body is None or (t0 > body) == (t1 > body)):
                for o in _oscs(ch, op[8]):
                    evs.append((t1, S.halt_event(o)))
    evs.sort(key=lambda e: e[0])                # stable: the order within a frame stays

    out = bytearray()
    now = 0

    def put(t, b):
        nonlocal now
        d = t - now
        while d > 255:
            out.extend(struct.pack('<BBH', 255, 7, 0))
            d -= 255
        out.extend(bytes([d]) + b[1:])
        now = t
    lo = None
    for t, b in evs:
        if body is not None and lo is None and t > body:
            put(body, struct.pack('<BBH', 0, 7, 0))
            lo = len(out)
            out.extend(struct.pack('<BBH', 0, 7, 0))
        put(t, b)
    if body is not None:
        if lo is None:
            put(body, struct.pack('<BBH', 0, 7, 0))
            lo = len(out)
            out.extend(struct.pack('<BBH', 0, 7, 0))
        d = loop[1] - now
        if lo == len(out) - 4:                  # nothing changes in the loop: just wait in it
            d = 255
        while d > 255:
            out.extend(struct.pack('<BBH', 255, 7, 0))
            d -= 255
        out.extend(struct.pack('<BBH', d, 5, 0))
        return bytes(out), lo
    d = max(0, end - now)
    while d > 255:
        out.extend(struct.pack('<BBH', 255, 7, 0))
        d -= 255
    out.extend(struct.pack('<BBH', d, 7, 0))
    out.extend(struct.pack('<BBH', 2, 5, 0))
    return bytes(out), None


def _vol(osc, v):
    return struct.pack('<BBH', 0, 7 | 0x80 | ((v >> 4) << 3),
                       osc | ((v & 15) << 4) | (4 << 8))
