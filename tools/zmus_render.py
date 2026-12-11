#!/usr/bin/env python3
"""zmus_render.py - an offline DOC model: plays the extra voices of one ZMUS
sound into a WAV, and says how often the mix would clip.

    python3 tools/zmus_render.py ZMUS SOUND OUT.wav
"""
#
# Copyright (C) 2026 Michele Di Paola
# This program is free software under the GNU General Public License,
# version 2 or later. It comes with ABSOLUTELY NO WARRANTY.

import struct
import sys
import wave

import numpy as np

RATE = 26316
VOLTAB = [150, 122, 100, 82, 67, 55, 45, 37, 30, 25, 20, 16, 13, 11, 8, 0]
TONEVOL = [140, 111, 88, 70, 56, 44, 35, 28, 22, 18, 14, 11, 9, 7, 6, 0]


def main(zmus, sound, out):
    d = open(zmus, 'rb').read()
    npages = (len(d) - 0) and 76
    waves = d[2054:2054 + npages * 256]
    # find the header size from the slot table: first event offset
    off, ln = struct.unpack_from('<II', d, 6 + sound * 16)
    ev = d[off:off + ln]
    page = lambda p: np.frombuffer(waves[p * 256:(p + 1) * 256], np.uint8)
    # state per oscillator
    osc = {}
    t = 0
    timeline = []                         # (tick, kind, osc, ...)
    j = 0
    while j < len(ev):
        dl, ctl, w = ev[j], ev[j + 1], struct.unpack_from('<H', ev, j + 2)[0]
        t += dl
        j += 4
        v = ctl & 7
        if v == 5:
            end = t
            break
        if v == 7 and ctl & 0x80:
            n, mode = w & 0xFF, w >> 8
            step = (ctl >> 3) & 15
            if mode == 1:
                pg, sz, fo = ev[j], ev[j + 1], struct.unpack_from('<H', ev, j + 2)[0]
                j += 4
                timeline.append((t, 'on', n, step, pg, sz, fo))
            elif step == 15:
                timeline.append((t, 'off', n))
            else:
                timeline.append((t, 'vol', n, step))
    end = t + 60
    nsamp = int(end / 60 * RATE)
    mix = np.zeros(nsamp)
    ti = 0
    state = {}
    # render by oscillator in numpy chunks between events (per tick)
    per = RATE // 60
    acc = {}
    clipped = 0
    peak = 0
    for tick in range(end):
        while ti < len(timeline) and timeline[ti][0] <= tick:
            e = timeline[ti]
            ti += 1
            if e[1] == 'on':
                _, _, n, step, pg, sz, fo = e
                state[n] = dict(pg=pg, sz=sz, fo=fo, vol=VOLTAB[step], acc=0.0,
                                run=True)
            elif e[1] == 'off':
                state.pop(e[2], None)
            else:
                if e[2] in state:
                    state[e[2]]['vol'] = VOLTAB[e[3]]
        chunk = np.zeros(per)
        for n, s in list(state.items()):
            size = 2048 if s['sz'] == 0x18 else 256
            data = np.frombuffer(waves[s['pg'] * 256:s['pg'] * 256 + size],
                                 np.uint8)
            idx = (s['acc'] + np.arange(per) * s['fo'] / 512.0)
            ip = idx.astype(np.int64)
            if s['sz'] == 0x18 and (ip >= size).any():
                k = int(np.argmax(ip >= size))
                ip = ip[:k]
                chunk[:k] += (data[ip].astype(float) - 128) * s['vol'] / 256
                state.pop(n)
                continue
            samp = data[ip % size].astype(float) - 128
            chunk += samp * s['vol'] / 256
            s['acc'] = idx[-1] + s['fo'] / 512.0
            if size == 256:
                s['acc'] %= 256
        peak = max(peak, np.abs(chunk).max())
        clipped += int((np.abs(chunk) > 127).sum())
        mix[tick * per:(tick + 1) * per] = chunk
    print(f'{end / 60:.1f} s, peak {peak:.0f}/127, clipped samples '
          f'{clipped} ({100.0 * clipped / nsamp:.2f}%)')
    w = wave.open(out, 'wb')
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(RATE)
    w.writeframes((np.clip(mix, -127, 127) * 250).astype('<i2').tobytes())
    w.close()


if __name__ == '__main__':
    main(sys.argv[1], int(sys.argv[2]), sys.argv[3])
