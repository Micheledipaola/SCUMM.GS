#!/usr/bin/env python3
"""fire_sample.py - a recorded sound as a looping DOC sample (two tables).

The DOC plays a wave table of up to 32 KB on one oscillator, over and over.
A recording, cut down to 8 bits and a few kHz, becomes such a table. One
loop of a second or so would be heard going round, so there are two, of
different lengths and rates, one in each stereo channel: they only line up
again after a very long time.

    python3 tools/fire_sample.py INPUT.mp3 OUT.wav     (what the DOC will play)

Used by zak_music.py: the sound carries its pages and loads them into DOC RAM
when it starts ($D000-$FFFF), so two sounds can share the space.
"""
#
# Copyright (C) 2026 Michele Di Paola
# This program is free software under the GNU General Public License,
# version 2 or later. It comes with ABSOLUTELY NO WARRANTY.

import os
import struct
import subprocess
import sys
import wave

import numpy as np
from scipy import signal

DOC_DIV = 1645
# (table bytes, DOC size code, first page in the wave block, wanted rate Hz,
#  where in the recording, as a fraction)
TABLES = [(8192, 5, 96, 7000, 0.22),
          (4096, 4, 80, 6200, 0.61)]
BIG_STEP = 0                             # the fire when it has grown
STEP = 3                                 # volume step of both oscillators
SRC_HZ = 24000


def doc_fo(hz):
    return max(1, int(32 * hz / DOC_DIV + 0.5))


def load(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-ac', '1',
                          '-ar', str(SRC_HZ), '-f', 'f32le', '-'],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype='<f4').astype(np.float64)
    sos = signal.butter(2, 60, 'highpass', fs=SRC_HZ, output='sos')
    return signal.sosfilt(sos, x)


def calm_start(x, seconds, frac):
    """A start near `frac` of the recording where the level is ordinary:
    no log popping like a pistol shot, no lull."""
    n = int(seconds * SRC_HZ)
    hop = SRC_HZ // 4
    starts = list(range(0, len(x) - 2 * n, hop))
    rms = np.array([np.sqrt(np.mean(x[s:s + n] ** 2)) for s in starts])
    pk = np.array([np.max(np.abs(x[s:s + n])) for s in starts])
    ratio = pk / (rms + 1e-9)
    med = np.median(rms)
    ok = [i for i in range(len(starts))
          if 0.8 * med < rms[i] < 1.3 * med and ratio[i] < np.percentile(ratio, 60)]
    want = int(frac * len(starts))
    best = min(ok, key=lambda i: abs(i - want))
    return starts[best]


def table(x, size, hz_wanted, frac):
    fo = doc_fo(hz_wanted)
    hz = fo * DOC_DIV / 32.0              # the rate the DOC will really run it at
    xfade = size // 8
    seconds = (size + xfade) / hz
    s = calm_start(x, seconds, frac)
    seg = x[s:s + int(seconds * SRC_HZ) + 8]
    seg = signal.resample(seg, size + xfade)
    out = seg[:size].copy()
    w = np.linspace(0, 1, xfade)
    out[:xfade] = seg[:xfade] * np.sin(w * np.pi / 2) + seg[size:size + xfade] * np.cos(w * np.pi / 2)
    out -= out.mean()
    out /= np.percentile(np.abs(out), 99.5) + 1e-9
    out = np.clip(out, -1, 1) * 110
    rng = np.random.default_rng(1)
    out += rng.uniform(-0.5, 0.5, size) + rng.uniform(-0.5, 0.5, size)
    pcm = np.clip(np.round(out) + 128, 1, 255).astype(np.uint8)   # 0 would halt it
    return bytes(pcm), fo


def upload_event(first_page, pages_data):
    """The event that puts pages into DOC RAM, with the pages after it."""
    n = len(pages_data) // 256
    return (struct.pack('<BBH', 0, 7 | 0x80 | (15 << 3), 2 << 8)
            + struct.pack('<BB', first_page, n) + pages_data)


def note_event(osc, page, code, fo, step=STEP, delta=0):
    return (struct.pack('<BBH', delta, 7 | 0x80 | (step << 3), osc | 0x100)
            + struct.pack('<BBH', page, (code << 3) | code, fo))   # resolution = size code: 1:1 pitch


def halt_event(osc, delta=0):
    return struct.pack('<BBH', delta, 7 | 0x80 | (15 << 3), osc)


def fire(path):
    """A fire as events that loop for ever: (bytes, loop offset)."""
    x = load(path)
    pages = bytearray(0x3000)             # DOC RAM $D000-$FFFF
    notes = bytearray()
    for i, (size, code, page, hz, frac) in enumerate(TABLES):
        pcm, fo = table(x, size, hz, frac)
        pages[(page - 80) * 256:(page - 80) * 256 + size] = pcm
        notes += note_event(i, page, code, fo)
    ev = bytearray(upload_event(0xD0, bytes(pages))) + notes
    # the nest burns quietly; when the fire grows, six seconds later, it swells
    ev += struct.pack('<BBH', 255, 7, 0) + struct.pack('<BBH', 105, 7, 0)
    for osc in (0, 1):
        ev += struct.pack('<BBH', 0, 7 | 0x80 | (BIG_STEP << 3), osc)
    loop = len(ev)
    ev += struct.pack('<BBH', 255, 7, 0)                  # a pause, over and over
    ev += struct.pack('<BBH', 255, 5, 0)                  # (the end loops back to it)
    return bytes(ev), loop


def breath_cycle(x, size, fo):
    """One whole breath, cut in the silence between two breaths, as `size`
    samples: the loop point falls where nothing is heard, so there is
    nothing to cross-fade and nothing overlaps."""
    hz = fo * DOC_DIV / 32.0
    want = size / hz                              # seconds the table lasts
    hop = SRC_HZ // 20
    env = np.array([np.sqrt(np.mean(x[i:i + hop] ** 2))
                    for i in range(0, len(x) - hop, hop)])
    env /= env.max()
    quiet = env < 0.05
    mids = []
    i = 0
    while i < len(quiet):
        if quiet[i]:
            j = i
            while j < len(quiet) and quiet[j]:
                j += 1
            if j - i >= 8:                        # half a second of silence
                mids.append((i + j) / 2 * hop / SRC_HZ)
            i = j
        else:
            i += 1
    best = None
    for a in mids:
        for b in mids:
            if b > a and abs((b - a) - want) < 0.35 * want:
                d = abs((b - a) - want)
                if best is None or d < best[0]:
                    best = (d, a, b)
    d, a, b = best
    seg = x[int(a * SRC_HZ):int(b * SRC_HZ)]
    return signal.resample(seg, size)


def snore(path, ticks, step=8):
    ticks = min(ticks, 330)               # one breath and a bit: the title waited 12 s
    """A snore for `ticks` 1/60 s: one breath in a table, in both channels."""
    x = load(path)
    size, code, page = 8192, 5, 0xE0
    fo = 32
    cyc = breath_cycle(x, size, fo)
    cyc = cyc - cyc.mean()
    cyc /= np.percentile(np.abs(cyc), 99.7) + 1e-9
    out = np.clip(cyc, -1, 1) * 110
    rng = np.random.default_rng(1)
    out += rng.uniform(-0.5, 0.5, size) + rng.uniform(-0.5, 0.5, size)
    pcm = bytes(np.clip(np.round(out) + 128, 1, 255).astype(np.uint8))
    ev = bytearray(upload_event(page, pcm))
    wp = page - 0x80                      # the note's page is counted from $8000
    ev += note_event(0, wp, code, fo, step=step)
    ev += note_event(1, wp, code, fo, step=step)
    left = ticks
    while left > 255:
        ev += struct.pack('<BBH', 255, 7, 0)
        left -= 255
    ev += halt_event(0, left)
    ev += halt_event(1)
    ev += struct.pack('<BBH', 2, 5, 0)
    return bytes(ev), 0


def breaths(x):
    """The loud stretches of a snore recording, in seconds: in, out, in..."""
    hop = SRC_HZ // 50
    env = np.array([np.sqrt(np.mean(x[i:i + hop] ** 2))
                    for i in range(0, len(x) - hop, hop)])
    env /= env.max()
    loud = env > 0.06
    segs, i = [], 0
    while i < len(loud):
        if loud[i]:
            j = i
            while j < len(loud) and loud[j:j + 6].any():   # gaps under 0.1 s stay inside
                j += 1
            if j - i > 20:
                segs.append((i * hop / SRC_HZ, j * hop / SRC_HZ))
            i = j
        else:
            i += 1
    return segs


def pcjr_slots(ev):
    """Where the PCjr snore breathes in and out: (tick, ticks, 'in'/'out').
    Breathing in is the low rattle on the tone channel, out the high hiss."""
    slots, per, cur, t0 = [], None, None, 0
    last = ev[-1][0]
    ei = 0
    for t in range(last + 1):
        while ei < len(ev) and ev[ei][0] == t:
            _, ch, v = ev[ei]
            ei += 1
            if ch == 0 and isinstance(v, tuple):
                per = v[0]
        kind = None if per is None else ('in' if per > 300 else 'out')
        if kind != cur:
            if cur is not None:
                slots.append((t0, t - t0, cur))
            cur, t0 = kind, t
    slots.append((t0, last + 1 - t0, cur))
    return [s for s in slots if s[2] is not None]


def snore_breaths(path, ev, step=5):
    """The PCjr snore's breaths, each one replaced by one from the recording,
    starting where the PCjr one starts and never running past it. Every
    breath is loaded into the same 8 KB table when its turn comes (the
    sample space is $D000-$FFFF, and an 8 KB table sits at $E000 only)."""
    x = load(path)
    segs = breaths(x)
    ins, outs = segs[0::2], segs[1::2]
    gain = 110 / (np.percentile(np.abs(x), 99.9) + 1e-9)   # one gain: in stays louder than out
    size, code, page = 8192, 5, 0xE0
    wp = page - 0x80
    ev_out = bytearray()
    now = 0
    used = {'in': 0, 'out': 0}

    def wait(ticks):
        nonlocal ev_out
        while ticks > 255:
            ev_out += struct.pack('<BBH', 255, 7, 0)
            ticks -= 255
        return ticks

    for t, dur, kind in pcjr_slots(ev):
        pool = ins if kind == 'in' else outs
        a, b = pool[used[kind] % len(pool)]
        used[kind] += 1
        secs = min(b - a, dur / 60.0)
        fo = doc_fo(min(8000.0, size / (secs + 0.05)))
        hz = fo * DOC_DIV / 32.0
        seg = x[int(a * SRC_HZ):int((a + secs) * SRC_HZ)]
        n = int(len(seg) * hz / SRC_HZ)
        seg = signal.resample(seg, n)
        fade = min(n // 4, int(0.08 * hz))
        seg[-fade:] *= np.linspace(1, 0, fade)
        out = np.zeros(size)
        out[:n] = np.clip(seg * gain, -127, 127)
        rng = np.random.default_rng(len(ev_out))
        out[:n] += rng.uniform(-0.5, 0.5, n) + rng.uniform(-0.5, 0.5, n)
        pcm = bytes(np.clip(np.round(out) + 128, 1, 255).astype(np.uint8))
        d = wait(t - now)
        ev_out += struct.pack('<BBH', d, 7, 0) if d else b''
        ev_out += upload_event(page, pcm)
        ev_out += note_event(0, wp, code, fo, step=step)
        ev_out += note_event(1, wp, code, fo, step=step)
        play = min(dur, int(n / hz * 60) + 1)
        d = wait(play)
        ev_out += halt_event(0, d) + halt_event(1)
        now = t + play
    ev_out += struct.pack('<BBH', 2, 5, 0)
    return bytes(ev_out), 0


AMIGA_CLOCK = 3579545
# One-shots go to $D000 (up to 4 KB), loops to $E000 (up to 8 KB): a door
# slamming does not overwrite the fire that is burning.
AMIGA_ONCE = (0xD0, 4096)
AMIGA_LOOP = (0xE0, 8192)


# The Amiga effects near the top of the DOC's scale: on a real IIgs (one
# oscillator is a thirty-fourth of the output) the old 183 was faint, though
# not in the emulators. Past the step table, so they go as a volume byte.
AMIGA_FULL = int(round(122 * 10 ** (3.5 / 20)))


def amiga_byte(vol):
    """An Amiga volume (0..63) as the DOC volume byte."""
    return max(0, min(255, int(round(AMIGA_FULL * max(0, min(63, vol)) / 63.0))))


def vol_event(osc, v, delta=0):
    """Extra voice `osc` gets DOC volume byte `v` (mode 4)."""
    return struct.pack('<BBH', delta, 7 | 0x80 | ((v >> 4) << 3),
                       osc | ((v & 15) << 4) | (4 << 8))


def amiga_step(vol, full):
    """An Amiga volume (0..63) as a DOC volume step: 63 is step 1 (it was 3,
    two steps up after listening), and every step down is about 1.7 dB, as
    VOLTAB goes."""
    vol = max(1, min(63, vol))
    return max(0, min(14, 1 + int(round(20 * np.log10(63.0 / vol) / 1.7))))


def amiga_table(blob, cls, args, most):
    """The sample of one of ScummVM's simple V2A sounds as a DOC table of at
    most `most` bytes, and how to play it."""
    off, size = args[0], args[1]
    smp = np.frombuffer(bytes(blob[off:off + size]), np.int8).astype(np.float64)
    loop = cls in ('SingleLooped', 'MultiLooped')
    if cls in ('Single', 'SingleLooped'):
        chans = [(args[2], args[3])]
        if cls == 'SingleLooped' and len(args) >= 6:          # a loop inside the sample
            smp = smp[args[4]:args[4] + args[5]]
    else:
        chans = [(args[2], args[3]), (args[4], args[5])]
    dur = args[6] if cls == 'MultiLoopedDuration' else None
    n = len(smp)
    t = 256
    while t < min(n, most):
        t *= 2
    if loop or dur or n > t:            # a loop must fill its table exactly
        scale = t / n
        smp = signal.resample(smp, t)
        n = t
    else:
        scale = 1.0
    code = {256: 0, 512: 1, 1024: 2, 2048: 3, 4096: 4, 8192: 5}[t]
    pcm = np.full(t, 128.0)
    pcm[:n] = np.clip(np.round(smp), -127, 127) + 128
    pcm = bytes(np.clip(pcm, 1, 255).astype(np.uint8))
    return dict(pcm=pcm, code=code, size=t, scale=scale, chans=chans,
                loop=loop or False, dur=dur, length=size)


def amiga_events(tab, page, upload, cut=None):
    """The ZMUS events of a table at DOC page `page`: loaded there first
    when `upload`, otherwise it is already there (the bank). `cut`: a loop
    that stops after that many ticks instead of running until stopped."""
    if cut and tab['loop']:
        tab = dict(tab, loop=False, dur=cut)
    ev = bytearray(upload_event(page, tab['pcm']) if upload else b'')
    wp = (page - 0x80) & 0xFF                   # the note's page is counted from $8000
    chans = tab['chans']
    for osc in (0, 1):
        per, vol = chans[osc] if len(chans) == 2 else chans[0]
        fo = doc_fo(AMIGA_CLOCK / per * tab['scale'])
        ev += note_event(osc, wp, tab['code'], fo, step=amiga_step(vol, len(chans) == 1))
        ev += vol_event(osc, amiga_byte(vol))
    if tab['loop']:
        lo = len(ev)
        ev += struct.pack('<BBH', 255, 7, 0)              # a pause, over and over
        ev += struct.pack('<BBH', 255, 5, 0)              # (the end loops back to it)
        return bytes(ev), lo
    hz0 = AMIGA_CLOCK / chans[0][0]
    ticks = tab['dur'] if tab['dur'] else 1 + int(60 * tab['length'] / hz0)
    while ticks > 255:
        ev += struct.pack('<BBH', 255, 7, 0)
        ticks -= 255
    ev += halt_event(0, ticks) + halt_event(1)
    ev += struct.pack('<BBH', 2, 5, 0)
    return bytes(ev), None


def amiga_sound(blob, cls, args, cut=None):
    """One of ScummVM's simple V2A sounds (player_v2a.cpp) as ZMUS events,
    its sample loaded when it starts: (bytes, loop offset or None)."""
    loop = cls in ('SingleLooped', 'MultiLooped', 'MultiLoopedDuration')
    tab = amiga_table(blob, cls, args, AMIGA_LOOP[1])
    if loop or tab['size'] > AMIGA_ONCE[1]:   # a big one-shot (the plane, the till)
        page = AMIGA_LOOP[0]                  # rather than squeezed into 4 KB
    else:
        page = AMIGA_ONCE[0]
    return amiga_events(tab, page, True, cut)


BANK_FIRST, BANK_END = 0x10, 0x80       # DOC RAM $1000-$7FFF: free in Zak (no SFX)


def amiga_bank(items, most=4096):
    """The sounds that play often, or are small, live in DOC RAM for good:
    each table once (footsteps share theirs), on its own size boundary.
    items: n -> (blob, cls, args). Returns {n: (table, page)} for those that
    fit and the event that loads the bank, or None."""
    tabs = {n: amiga_table(*it, most) for n, it in items.items()}
    byp = {}
    for n, t in tabs.items():
        byp.setdefault(t['pcm'], []).append(n)
    used = bytearray(BANK_END)
    for i in range(BANK_FIRST):
        used[i] = 1
    placed, ram = {}, bytearray((BANK_END - BANK_FIRST) * 256)
    for pcm, ns in sorted(byp.items(), key=lambda kv: -len(kv[0])):
        pages = len(pcm) // 256 or 1
        for p in range(BANK_FIRST, BANK_END - pages + 1, pages):
            if not any(used[p:p + pages]):
                used[p:p + pages] = b'\x01' * pages
                o = (p - BANK_FIRST) * 256
                ram[o:o + len(pcm)] = pcm
                for n in ns:
                    placed[n] = (tabs[n], p)
                break
    if not placed:
        return {}, None
    top = max(p + len(t['pcm']) // 256 for t, p in placed.values())
    loader = upload_event(BANK_FIRST, bytes(ram[:(top - BANK_FIRST) * 256]))
    loader += struct.pack('<BBH', 2, 5, 0)
    return placed, loader


def to_wav(path, out):
    x = load(path)
    with wave.open(out, 'wb') as w:
        w.setnchannels(2)
        w.setsampwidth(1)
        w.setframerate(26320)
        chans = []
        for size, code, page, hz, frac in TABLES:
            pcm, fo = table(x, size, hz, frac)
            rate = fo * DOC_DIV / 32.0
            idx = (np.arange(26320 * 8) * rate / 26320.0).astype(int) % size
            chans.append(np.frombuffer(pcm, np.uint8)[idx])
        w.writeframes(np.stack(chans, 1).astype(np.uint8).tobytes())


if __name__ == '__main__':
    to_wav(sys.argv[1], sys.argv[2])
    print('ok')
