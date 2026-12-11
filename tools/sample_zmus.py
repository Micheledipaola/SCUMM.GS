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
