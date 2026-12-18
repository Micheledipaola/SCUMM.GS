#!/usr/bin/env python3
"""nes_music.py - the Maniac Mansion NES scores, played into IIGS events.

The NES release keeps its music as small scores (one blob per sound, the
same sound numbers as the PC game: 58 the title tune, 50, 55 and 70 the
others). This tool reads those blobs from a NES ROM (any language: the
music is the same, found by its shape and length) and runs them through a
model of the NES sound driver - its instrument command chains, volume
ramps, pulse duty, sweeps, length counters, triangle linear counter and
noise - at 60 Hz, frame by frame. What the four APU channels would do in
each frame is turned into DOC oscillators (the engine's "extra voices"):
band-limited pulses of 12.5/25/50 % duty, the 32-step triangle, noise.
The result is a ZMUS file (see zak_music.py) the engine plays.

    python3 tools/nes_music.py ROM.nes OUT_ZMUS [DATA_DIR]

DATA_DIR (the game's LFL folder) only supplies each sound's priority.
The NES score format and its pitch table are ScummVM's (extract_mm_nes /
the MM NES player, GPL-2.0-or-later).
"""
#
# Copyright (C) 2026 Michele Di Paola
# This program is free software under the GNU General Public License,
# version 2 or later. It comes with ABSOLUTELY NO WARRANTY.

import os
import math
import re
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import zak_music as Z


OUT_HZ = 60
ZMBUF_MAX = 52000                        # the engine's sound buffer
NES_CLOCK = 1789772.727
# the pitch table of the NES sound engine: index -> APU timer value
FREQ_TABLE = [
    0x07F0, 0x077E, 0x0712, 0x06AE, 0x064E, 0x05F3, 0x059E, 0x054D,
    0x0501, 0x04B9, 0x0475, 0x0435, 0x03F8, 0x03BF, 0x0389, 0x0357,
    0x0327, 0x02F9, 0x02CF, 0x02A6, 0x0280, 0x025C, 0x023A, 0x021A,
    0x01FC, 0x01DF, 0x01C4, 0x01AB, 0x0193, 0x017C, 0x0167, 0x0152,
    0x013F, 0x012D, 0x011C, 0x010C, 0x00FD, 0x00EE, 0x00E1, 0x00D4,
    0x00C8, 0x00BD, 0x00B2, 0x00A8, 0x009F, 0x0096, 0x008D, 0x0085,
    0x007E, 0x0076, 0x0070, 0x0069, 0x0063, 0x005E, 0x0058, 0x0053,
    0x004F, 0x004A, 0x0046, 0x0042, 0x003E, 0x003A, 0x0037, 0x0034,
]
# the instruments: which APU channel, the command that starts a note and
# the one that releases it (0 pulse A, 1 pulse B, 2 triangle, 3 noise)
INST_CH = [0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 2, 2, 1, 3, 3, 3]
START_CMD = [0x05, 0x03, 0x06, 0x08, 0x0B, 0x01, 0x01, 0x1A,
             0x16, 0x06, 0x04, 0x17, 0x02, 0x10, 0x0E, 0x0D]
RELEASE_CMD = [0x0F, 0x00, 0x00, 0x09, 0x00, 0x14, 0x15, 0x00,
               0x00, 0x00, 0x1B, 0x1B, 0x0F, 0x0F, 0x0F, 0x0F]
# a command is followed by another one after some frames (0xFF: none)
NEXT_CMD = [0xFF, 0xFF, 0xFF, 0xFF, 0x17, 0xFF, 0x07, 0xFF,
            0xFF, 0x0A, 0x09, 0x0C, 0x00, 0x00, 0x00, 0x00,
            0x11, 0x12, 0x11, 0x03, 0xFF, 0xFF, 0x18, 0x00,
            0x19, 0x00, 0x00, 0x00]
NEXT_DELAY = [0x00, 0x00, 0x00, 0x00, 0x03, 0x00, 0x03, 0x00,
              0x00, 0x05, 0x08, 0x03, 0x00, 0x00, 0x00, 0x00,
              0x02, 0x02, 0x02, 0x00, 0x00, 0x00, 0x03, 0x00,
              0x03, 0x00, 0x00, 0x00]
LENGTH_COUNTS = [0x0A, 0xFE, 0x14, 0x02, 0x28, 0x04, 0x50, 0x06,
                 0xA0, 0x08, 0x3C, 0x0A, 0x0E, 0x0C, 0x1A, 0x0E,
                 0x0C, 0x10, 0x18, 0x12, 0x30, 0x14, 0x60, 0x16,
                 0xC0, 0x18, 0x48, 0x1A, 0x10, 0x1C, 0x20, 0x1E]
NOISE_PERIOD = [0x004, 0x008, 0x010, 0x020, 0x040, 0x060, 0x080, 0x0A0,
                0x0CA, 0x0FE, 0x17C, 0x1FC, 0x2FA, 0x3F8, 0x7F2, 0xFE4]
MAXVOLUME = 0x7F
# blob length -> the sound number it has in the game (USA table)
LENGTHS = {0x832: 58, 0x5D1: 50, 0x98E: 55, 0x49E: 70}


# ---------------------------------------------------------------------------
# The NES sound chip, as much of it as the music needs (the model of
# ScummVM's APUe: envelopes, length counters, sweeps, the linear counter).
# ---------------------------------------------------------------------------
class Pulse:
    def __init__(s):
        s.timer = s.freq = s.wavehold = 0
        s.volume = s.envelope = s.duty = 0
        s.swpspeed = s.swpdir = s.swpstep = s.swpenab = 0
        s.vol = 0
        s.envctr, s.env, s.bendctr = 1, 0, 1
        s.enabled = s.valid = s.active = False
        s.envclk = s.swpclk = False
        s.trig = False

    def check(s):
        s.valid = s.freq >= 8 and (bool(s.swpdir) or
                                   not ((s.freq + (s.freq >> s.swpstep)) & 0x800))
        s.active = bool(s.timer) and s.valid

    def write(s, reg, v):
        if reg == 0:
            s.volume, s.envelope = v & 15, v & 0x10
            s.wavehold, s.duty = v & 0x20, (v >> 6) & 3
            s.vol = s.volume if s.envelope else s.env
        elif reg == 1:
            s.swpstep, s.swpdir = v & 7, v & 8
            s.swpspeed, s.swpenab = (v >> 4) & 7, v & 0x80
            s.swpclk = True
        elif reg == 2:
            s.freq = (s.freq & 0x700) | v
        elif reg == 3:
            s.freq = (s.freq & 0xFF) | ((v & 7) << 8)
            if s.enabled:
                s.timer = LENGTH_COUNTS[(v >> 3) & 31]
            s.envclk = True
            s.trig = True
        elif reg == 4:
            s.enabled = v != 0
            if not s.enabled:
                s.timer = 0
        s.check()

    def quarter(s):
        if s.envclk:
            s.envclk = False
            s.env = 15
            s.envctr = s.volume + 1
        else:
            s.envctr = (s.envctr - 1) & 0xFF
            if not s.envctr:
                s.envctr = s.volume + 1
                if s.env:
                    s.env -= 1
                else:
                    s.env = 15 if s.wavehold else 0
        s.vol = s.volume if s.envelope else s.env
        s.check()

    def half(s):
        s.bendctr = (s.bendctr - 1) & 0xFF
        if not s.bendctr:
            s.bendctr = s.swpspeed + 1
            if s.swpenab and s.swpstep and s.valid:
                sweep = s.freq >> s.swpstep
                s.freq += -sweep if s.swpdir else sweep
        if s.swpclk:
            s.swpclk = False
            s.bendctr = s.swpspeed + 1
        if s.timer and not s.wavehold:
            s.timer -= 1
        s.check()

    def level(s):
        return s.vol if s.active else 0


class Triangle:
    def __init__(s):
        s.timer = s.freq = s.wavehold = 0
        s.linear = s.linctr = 0
        s.enabled = s.active = s.linclk = False

    def check(s):
        s.active = bool(s.timer) and bool(s.linctr)

    def write(s, reg, v):
        if reg == 0:
            s.linear, s.wavehold = v & 0x7F, (v >> 7) & 1
        elif reg == 2:
            s.freq = (s.freq & 0x700) | v
        elif reg == 3:
            s.freq = (s.freq & 0xFF) | ((v & 7) << 8)
            if s.enabled:
                s.timer = LENGTH_COUNTS[(v >> 3) & 31]
            s.linclk = True
        elif reg == 4:
            s.enabled = v != 0
            if not s.enabled:
                s.timer = 0
        s.check()

    def quarter(s):
        if s.linclk:
            s.linctr = s.linear
        elif s.linctr:
            s.linctr -= 1
        if not s.wavehold:
            s.linclk = False
        s.check()

    def half(s):
        if s.timer and not s.wavehold:
            s.timer -= 1
        s.check()

    def level(s):
        return 15 if (s.active and s.freq >= 4) else 0


class Noise:
    def __init__(s):
        s.trig = False
        s.timer = s.freq = s.wavehold = 0
        s.volume = s.envelope = s.vol = 0
        s.envctr, s.env = 1, 0
        s.enabled = s.envclk = False

    def write(s, reg, v):
        if reg == 0:
            s.volume, s.envelope, s.wavehold = v & 15, v & 0x10, v & 0x20
            s.vol = s.volume if s.envelope else s.env
        elif reg == 2:
            s.freq = v & 15
        elif reg == 3:
            if s.enabled:
                s.timer = LENGTH_COUNTS[(v >> 3) & 31]
            s.envclk = True
            s.trig = True                 # a new hit: the envelope starts over
        elif reg == 4:
            s.enabled = v != 0
            if not s.enabled:
                s.timer = 0

    def quarter(s):
        if s.envclk:
            s.envclk = False
            s.env = 15
            s.envctr = s.volume + 1
        else:
            s.envctr = (s.envctr - 1) & 0xFF
            if not s.envctr:
                s.envctr = s.volume + 1
                if s.env:
                    s.env -= 1
                else:
                    s.env = 15 if s.wavehold else 0
        s.vol = s.volume if s.envelope else s.env

    def half(s):
        if s.timer and not s.wavehold:
            s.timer -= 1

    def level(s):
        return s.vol if s.timer else 0


class APU:
    def __init__(s):
        s.ch = [Pulse(), Pulse(), Triangle(), Noise()]

    def status(s):
        return sum(1 << i for i, c in enumerate(s.ch) if c.timer)

    def control(s, v):
        for i, c in enumerate(s.ch):
            c.write(4, v & (1 << i))

    def write(s, chan, reg, v):
        s.ch[chan].write(reg, v & 255)


# ---------------------------------------------------------------------------
# The sound driver of the game: score events start and release instruments,
# each one a chain of commands run at 60 Hz.
# ---------------------------------------------------------------------------
def score_stream(blob):
    n = blob[2]
    return n, blob[3:3 + n], blob[3 + n:3 + 2 * n], blob[3 + 2 * n:]


def blob_length(b):
    n = b[2]
    i = 3 + 2 * n
    while i < len(b) and b[i] not in (0xFE, 0xFF):
        i += 1
    return i + 1


def find_scores(prg):
    out = {}
    for m in re.finditer(b'\x02\x64', prg):
        h = m.start()
        b = prg[h:h + 0x3000]
        if len(b) < 8 or b[2] == 0:
            continue
        ln = blob_length(b)
        if ln in LENGTHS and LENGTHS[ln] not in out:
            out[LENGTHS[ln]] = b[:ln]
    return out


class Driver:
    def __init__(s):
        s.apu = APU()
        s.m = [dict(pitch=0, lock=0, cmd=0, delay=0, vol=0, dvol=0, env=0)
               for _ in range(4)]

    def ft(s, p):
        return FREQ_TABLE[max(0, min(63, p))]

    def timer(s, x, pitch):
        t = s.ft(pitch)
        s.apu.write(x, 2, t & 255)
        s.apu.write(x, 3, t >> 8)

    def enable(s, x):
        s.apu.control(s.apu.status() | (1 << x))

    def chain(s, x):
        m = s.m[x]
        i = m['cmd']
        m['cmd'] = NEXT_CMD[i]
        m['delay'] = NEXT_DELAY[i]

    def run_cmd(s, x):
        m = s.m[x]
        c = m['cmd']
        w = s.apu.write

        def note(env, dvol, w1=0x7F, w0=True, vol=0x6F):
            m['env'], m['vol'], m['dvol'] = env, vol, dvol
            if w0:
                w(x, 0, 0)
            w(x, 1, w1)
            s.enable(x)
            s.timer(x, m['pitch'])
            s.chain(x)

        if c in (0x00, 0x13):
            m['dvol'] = -10
        elif c in (0x01, 0x03, 0x08, 0x16):
            note(0x30, 0)
        elif c == 0x02:
            note(0xB0, 0, w1=0x84)
        elif c == 0x04:
            note(0x80, 0)
        elif c == 0x05:
            note(0xF0, -15, w0=False)
        elif c == 0x06:
            m['pitch'] += 0x18
            note(0x80, 0)
        elif c == 0x07:
            s.timer(x, m['pitch'] - 0x0C)
            s.chain(x)
        elif c == 0x09:
            m['dvol'] = -2
            w(x, 1, 0x7F)
            s.timer(x, m['pitch'])
            s.chain(x)
        elif c == 0x0A:
            w(x, 1, 0x86)
            s.timer(x, m['pitch'])
            s.chain(x)
        elif c in (0x0B, 0x1A):
            note(0x70, 0)
        elif c == 0x0C:
            m['env'] = 0xB0
            s.chain(x)
        elif c in (0x0D, 0x0E, 0x10):
            m['env'], m['vol'] = 0x30, 0x5F
            m['dvol'] = -22 if c == 0x0D else -6
            w(x, 0, 0)
            s.enable(x)
            w(x, 2, m['pitch'] & 15)
            w(x, 3, 0xFF)
            s.chain(x)
        elif c == 0x0F:
            s.chain(x)
        elif c == 0x11:
            w(x, 2, m['pitch'] & 15)
            w(x, 3, 0xFF)
            s.chain(x)
        elif c == 0x12:
            w(x, 2, (m['pitch'] + 3) & 15)
            w(x, 3, 0xFF)
            s.chain(x)
        elif c in (0x14, 0x15):
            m['dvol'] = -12
            w(x, 1, 0x8C if c == 0x14 else 0x84)
            s.chain(x)
        elif c == 0x17:
            m['pitch'] += 0x0C
            note(0x80, 0)
        elif c == 0x18:
            m['env'] = 0x70
            s.chain(x)
        elif c == 0x19:
            m['env'] = 0xB0
            s.chain(x)
        elif c == 0x1B:
            m['env'], m['dvol'] = 0, -10

    def channels(s):
        for x in range(3, -1, -1):
            m = s.m[x]
            if m['delay']:
                m['delay'] -= 1
                if not m['delay']:
                    s.run_cmd(x)
            m['vol'] = max(0, min(MAXVOLUME, m['vol'] + m['dvol']))
            s.apu.write(x, 0, (m['vol'] >> 3) | m['env'])

    def apu_frame(s):
        """One 60 Hz frame: four quarter-frames, a half-frame after every
        second. Returns what each channel did: (level, timer, duty, retrig)."""
        lv = [[], [], [], []]
        fr = [[], [], [], []]
        for k in range(4):
            for c in s.apu.ch:
                c.quarter()
            if k & 1:
                for c in s.apu.ch:
                    c.half()
            for i, c in enumerate(s.apu.ch):
                lv[i].append(c.level())
                fr[i].append(c.freq)
        s.quarters = [[(lv[i][k], fr[i][k], getattr(s.apu.ch[i], 'duty', 0))
                       for i in range(4)] for k in range(4)]
        out = []
        for i, c in enumerate(s.apu.ch):
            lvl = sum(lv[i]) / 4.0
            on = [f for f, l in zip(fr[i], lv[i]) if l] or fr[i]
            out.append(dict(level=lvl, freq=sum(on) / len(on),
                            duty=getattr(c, 'duty', 0),
                            trig=getattr(c, 'trig', False)))
            if hasattr(c, 'trig'):
                c.trig = False
        return out


def simulate(blob, tail=45, cap=60 * 120):
    """The score through the driver: a list of frames, each the four
    channels' state, and the frame the score itself ended on."""
    n, aux1, aux2, stream = score_stream(blob)
    d = Driver()
    frames = []
    off, left = 0, 1
    ended = None
    quiet = 0
    while len(frames) < cap:
        if left:
            left -= 1
            if not left:
                while True:
                    b = stream[off]
                    off += 1
                    if b == 0xFF:
                        ended = len(frames)
                        left = 0
                        break
                    if b == 0xFE:
                        off = 0
                        continue
                    if b < n:
                        inst = aux1[b]
                        x = INST_CH[inst & 15]
                        d.m[x].update(pitch=aux2[b], lock=START_CMD[inst & 15],
                                      cmd=START_CMD[inst & 15], delay=1)
                        continue
                    b -= n
                    if b < 16:
                        x = INST_CH[b]
                        d.m[x].update(lock=0, cmd=RELEASE_CMD[b], delay=1)
                        continue
                    left = b - 16
                    break
        d.channels()
        st = d.apu_frame()
        for i in range(4):
            st[i]['q'] = [d.quarters[k][i] for k in range(4)]
        frames.append(st)
        if ended is not None:
            # the score is over: let the tails ring out, then stop
            if all(c['level'] == 0 for c in st):
                quiet += 1
            else:
                quiet = 0
            if quiet >= 2 or len(frames) - ended > tail:
                break
    return frames, ended


# ---------------------------------------------------------------------------
# The DOC side
# ---------------------------------------------------------------------------
UPLOAD_PAGE = 0xCA                       # pulses and triangle at DOC $CA00-$D..; the noise table lands on $E000 (8-page aligned)
KLIST = [1, 2, 3, 5, 8, 13, 24]          # harmonics, fewer for higher notes
ALIAS_HZ = 6000.0                        # harmonics above this would alias
GAIN = 0.55                              # all NES channels, against the DOC
CH_GAIN = [1.0, 1.0, 2.52, 0.55]         # pulse, pulse, triangle, noise: the mixer's weights (triangle up after listening, then 2 dB more)
VOLTAB = [150, 122, 100, 82, 67, 55, 45, 37, 30, 25, 20, 16, 13, 11, 8]
TRI_DUTY = [-8, -7, -6, -5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5, 6, 7,
            7, 6, 5, 4, 3, 2, 1, 0, -1, -2, -3, -4, -5, -6, -7, -8]
DUTIES = [0.125, 0.25, 0.5]


def pulse_page(duty, k):
    vals = []
    for i in range(256):
        x = i / 256.0
        v = 0.0
        for h in range(1, k + 1):
            v += (2.0 / (math.pi * h)) * math.sin(math.pi * h * duty) \
                * math.cos(2 * math.pi * h * (x - duty / 2))
        vals.append(v)
    pk = max(abs(x) for x in vals)
    sc = min(1.0, 0.93 / pk) if pk else 1.0
    return bytes(max(1, min(255, int(round(128 + 128 * v * sc)))) for v in vals)


def tri_page():
    """A smooth triangle (the chip's 32 steps are finer than the DOC's
    stepping through the page can show)."""
    out = bytearray()
    for i in range(256):
        # a quarter of a cycle in, so the page starts at the middle going
        # up: a note starts its oscillator at sample 0, and a triangle that
        # began at its bottom clicked on every note of the bass line
        x = (i / 256.0 + 0.25) % 1.0
        v = 4 * x - 1 if x < 0.5 else 3 - 4 * x
        out.append(128 + int(round(64 * v)))
    return bytes(out)


NOISE_SAMPLES = 4096                     # one sample per LFSR clock
NOISE_CODE = 4                           # 256 << 4


def noise_pages():
    """The long-mode noise of the chip (15 bits, taps 0 and 1) as it comes
    out: two levels, nothing softened."""
    lfsr = 0x4080
    out = bytearray()
    for _ in range(NOISE_SAMPLES):
        out.append(128 + (72 if not (lfsr & 1) else -72))
        fb = (lfsr ^ (lfsr >> 1)) & 1
        lfsr = (lfsr >> 1) | (fb << 14)
    return bytes(out)


def sound_pages():
    pages = b''.join(pulse_page(d, k) for d in DUTIES for k in KLIST)
    return pages + tri_page() + noise_pages()


TRI_INDEX = len(DUTIES) * len(KLIST)
NOISE_INDEX = TRI_INDEX + 1


def wave_of(duty, hz):
    """Page (offset from $8000) of the pulse that suits this duty and pitch."""
    d = {0: 0, 1: 1, 2: 2, 3: 1}[duty]       # 75 % sounds as 25 % does
    allowed = max(1, int(ALIAS_HZ / max(hz, 1.0)))
    c = max(i for i, k in enumerate(KLIST) if k <= allowed)
    return UPLOAD_PAGE - 0x80 + d * len(KLIST) + c


def step_of(level, gain=GAIN):
    """Volume step for a NES level 1..15: the DOC table is 2 dB steps."""
    want = 150.0 * gain * level / 15.0
    best = min(range(len(VOLTAB)), key=lambda i: abs(VOLTAB[i] - want))
    return best


def doc_fo(hz):
    return Z.doc_fo(hz)


def ev(osc, sub, step, extra=b''):
    return struct.pack('<BBH', 0, 7 | 0x80 | (step << 3), osc | (sub << 8)) + extra


def note_bytes(page, code, fo):
    return struct.pack("<BBH", page, (code << 3) | code, fo)   # size code in bits 3-5, resolution 0: one table sample = fo/512


def vol_bytes(osc, v):
    """Event 4: the DOC volume to the byte, split over the control byte
    (high nibble) and the oscillator word (low nibble)."""
    return struct.pack('<BBH', 0, 7 | 0x80 | ((v >> 4) << 3),
                       osc | ((v & 15) << 4) | (4 << 8))


# The drums. The chip's noise is two levels clocked at up to 447 kHz: the
# DOC can only skip through a table that fast, and the aliasing made the
# drums harsh. A short hit (the drum kit: period 2 the hat, 12 the snare,
# 15 the kick) plays instead one of the sampled drums already in DOC RAM
# (zak_music.wave_block: pages 24, 32, 40 from $8000, 2048 bytes each,
# ending on a 0 that halts the oscillator). A noise that rings longer than
# DRUM_MAX_FRAMES (a sound effect in score 70) stays the chip's noise.
DRUM_PAGE = {1: 24, 2: 32, 3: 40}         # hat, snare, kick
DRUM_CODE = 3                             # 256 << 3 = 2048
DRUM_MAX_FRAMES = 40
DRUM_GAIN = 1.83                          # up after listening (2 dB more on 18 Dec): the samples decay on their own


def drum_of_period(p):
    if p <= 2:
        return 1
    if p >= 14:
        return 3
    return 2


def drum_hits(frames):
    """Frame -> drum kind, for the noise hits short enough to be drums."""
    hits = {}
    for t, fr in enumerate(frames):
        c = fr[3]
        if not c.get('trig'):
            continue
        k = t
        while k < len(frames) and frames[k][3]['level'] > 0:
            k += 1
        if k - t <= DRUM_MAX_FRAMES:
            hits[t] = drum_of_period(int(c['freq']))
    return hits


def channel_events(frames):
    """Frame by frame, what each DOC oscillator is told: (tick, bytes)."""
    out = []
    st = [None] * 4                       # per channel: [wave, fo, volume] while playing
    hits = drum_hits(frames)
    drum = False                          # the noise oscillator is playing a drum sample
    for t, fr in enumerate(frames):
        if t in hits:
            # a drum hit: the sample starts over and rings out by itself
            kind = hits[t]
            lvl = max(f[3]['level'] for f in frames[t:t + 3])
            vol = min(255, int(round(150.0 * GAIN * DRUM_GAIN * lvl / 15.0)))
            if vol > 0:
                fo = max(1, min(65535, doc_fo(Z.DRUM_HZ[kind])))
                out.append((t, ev(3, 1, 14, note_bytes(DRUM_PAGE[kind], DRUM_CODE, fo))))
                out.append((t, vol_bytes(3, vol)))
                st[3] = None
                drum = True
        elif drum and fr[3].get('trig'):
            drum = False                  # a long noise takes the oscillator back
        for x in range(4):
            if x == 3 and drum:
                continue
            c = fr[x]
            lvl = c['level']
            if x == 2:
                lvl = 15.0 if lvl >= 7.5 else 0.0
            vol = int(round(150.0 * GAIN * CH_GAIN[x] * lvl / 15.0))
            if vol <= 0:
                if st[x] is not None:
                    # no cut in mid-cycle: the volume drops to a quarter for
                    # one tick and the oscillator halts on the next (a click
                    # less where the wave is far from its middle)
                    if st[x][2] > 12:
                        out.append((t, vol_bytes(x, st[x][2] // 4)))
                        out.append((t + 1, ev(x, 0, 15)))
                    else:
                        out.append((t, ev(x, 0, 15)))
                    st[x] = None
                continue
            vol = min(255, vol)
            if x < 2:
                hz = NES_CLOCK / (16.0 * (c['freq'] + 1))
                page, code = wave_of(c['duty'], hz), 0
                fo = doc_fo(256 * hz)
            elif x == 2:
                hz = NES_CLOCK / (32.0 * (c['freq'] + 1))
                page, code = UPLOAD_PAGE - 0x80 + TRI_INDEX, 0
                fo = doc_fo(256 * hz)
            else:
                rate = NES_CLOCK / NOISE_PERIOD[int(c['freq']) & 15]
                page, code = UPLOAD_PAGE - 0x80 + NOISE_INDEX, NOISE_CODE
                fo = doc_fo(rate)
            fo = max(1, min(65535, fo))
            cur = st[x]
            if cur is None or (x < 2 and c['trig']):
                out.append((t, ev(x, 1, 14, note_bytes(page, code, fo))))
                out.append((t, vol_bytes(x, vol)))
                st[x] = [page, fo, vol]
                continue
            if page != cur[0] or abs(fo - cur[1]) > max(1, cur[1] // 300):
                out.append((t, ev(x, 3, 14, note_bytes(page, code, fo))))
                cur[0], cur[1] = page, fo
            if abs(vol - cur[2]) >= 2 or (vol != cur[2] and vol < 8):
                out.append((t, vol_bytes(x, vol)))
                cur[2] = vol
    for x in range(4):
        if st[x] is not None:
            out.append((len(frames), ev(x, 0, 15)))
    out.sort(key=lambda e: e[0])          # stable: the late halts fall into place
    return out


def upload_bytes(pages):
    return (struct.pack('<BBH', 0, 7 | 0x80 | (15 << 3), 2 << 8)
            + struct.pack('<BB', UPLOAD_PAGE, len(pages) // 256) + pages)


def pack_score(blob):
    frames, ended = simulate(blob)
    evs = channel_events(frames)
    body = bytearray(upload_bytes(sound_pages()))
    prev = 0
    for tick, b in evs:
        dt = tick - prev
        prev = tick
        while dt > 255:
            body += struct.pack('<BBH', 255, 7, 0)
            dt -= 255
        body += bytes([dt]) + b[1:]
    body += struct.pack('<BBH', 1, 5, 0)
    return bytes(body), len(frames), len(evs)


def main():
    rom, out = sys.argv[1], sys.argv[2]
    data = sys.argv[3] if len(sys.argv) > 3 else None
    raw = open(rom, 'rb').read()
    prg = raw[16:16 + 262144] if raw[:4] == b'NES\x1a' else raw[:262144]
    scores = find_scores(prg)
    prio = {}
    if data:
        from lfl import Index
        ix = Index(data)
        for n in scores:
            b = Z.sound_blob(ix, n, {})
            if b:
                prio[n] = (b[4], b[5])
    nsnd = 71
    table = [(0, 0, 0, 0, 0xFFFF, 0)] * Z.NSLOTS
    table = list(table)
    body = bytearray()
    hdr = 6 + 16 * Z.NSLOTS + len(Z.wave_block())
    for n in sorted(scores):
        pk, nfr, nev = pack_score(scores[n])
        pr, rs = prio.get(n, (10, 0))
        table[n] = (hdr + len(body), len(pk), pr, rs, 0xFFFF, 0)
        body += pk
        print(f'  sound {n}: {nev} events, {len(pk)} bytes, {nfr / OUT_HZ:.1f} s')
        if len(pk) > ZMBUF_MAX:
            print('  *** too long for the engine buffer')
    with open(out, 'wb') as f:
        f.write(b'ZMUS' + struct.pack('<H', nsnd))
        for off, ln, pr, rs, lt, lo in table:
            f.write(struct.pack('<IIBBHI', off, ln, pr, rs, lt, lo))
        f.write(Z.wave_block())
        f.write(body)
    print(f'{len(scores)} scores, {len(body)} bytes of events -> {out}')


if __name__ == '__main__':
    main()
