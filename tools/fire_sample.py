#!/usr/bin/env python3
"""fire_sample.py - a recorded sound as a looping DOC sample (two tables).

The DOC plays a wave table of up to 32 KB on one oscillator, over and over.
A recording, cut down to 8 bits and a few kHz, becomes such a table. One
loop of a second or so would be heard going round, so there are two, of
different lengths and rates, one in each stereo channel: they only line up
again after a very long time.

    python3 tools/fire_sample.py INPUT.mp3 OUT.wav     (what the DOC will play)

Used by zak_music.py: the pages go at the end of the wave block, DOC RAM
$D000-$FFFF, and the sound itself is five small events.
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
STEP = 4                                 # volume step of both oscillators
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


def build(path):
    """(pages, events, loop offset). pages: 12288 bytes for DOC RAM $D000."""
    x = load(path)
    pages = bytearray(0x3000)
    ev = bytearray()
    for i, (size, code, page, hz, frac) in enumerate(TABLES):
        pcm, fo = table(x, size, hz, frac)
        pages[(page - 80) * 256:(page - 80) * 256 + size] = pcm
        ev += struct.pack('<BBH', 0, 7 | 0x80 | (STEP << 3), i | 0x100)
        ev += struct.pack('<BBH', page, code << 3, fo)
    loop = len(ev)
    ev += struct.pack('<BBH', 255, 7, 0)                  # a pause, over and over
    ev += struct.pack('<BBH', 255, 5, 0)                  # (the end loops back to it)
    return bytes(pages), bytes(ev), loop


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
