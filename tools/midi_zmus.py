#!/usr/bin/env python3
"""midi_zmus.py - a General MIDI arrangement as a ZMUS sound (the extra voices).

The PCjr scores have four voices. A MIDI file has as many as it likes, and
the DOC has thirty-two oscillators: the engine drives sixteen of them (from
oscillator 12) as "extra voices", and this tool turns the notes of a MIDI
file into the events for them. Each note is one oscillator that plays a
band-limited wave (the page that fits its pitch, so nothing aliases at the
DOC's 26 kHz), whose volume then steps down the way the instrument's sound
dies away: the DOC has no envelope of its own, so the envelope is events.

An extra-voice event is the usual four bytes, with voice 7 and bit 7 set:

    byte  delta, 1/60 s
    byte  bit 7 set, bits 0-2 = 7, bits 3-6 volume step (15 = halt)
    word  low byte oscillator (0..15), high byte 0 = volume only,
                                                  1 = a note, and then four
                                                      more bytes follow:
    byte  wave page   byte size code (0 = 256 bytes, $18 = 2048)   word freq

    python3 tools/midi_zmus.py FILE.MID           (a report, nothing written)

The notes, the timing and the channel's instrument come from the file; how
those instruments are rendered on the DOC is this tool's own choice.
"""
#
# Copyright (C) 2026 Michele Di Paola
# This program is free software under the GNU General Public License,
# version 2 or later. It comes with ABSOLUTELY NO WARRANTY.

import math
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

OUT_HZ = 60
NVOICES = 16
WAVE0 = 48                            # first page of the timbres
BANDS = [110, 220, 440, 880, 1760, 4400]    # top of each band, Hz
NB = len(BANDS)
ALIAS_HZ = 11500                      # no harmonic above this survives

# the pages of the drum samples (zak_music.wave_block)
DRUM_PAGE = {1: 24, 2: 32, 3: 40}
DRUM_HZ = {1: 12000, 2: 9000, 3: 5000}
DOC_DIV = 1645

# step 0 is the loudest; 15 is silent. The engine's table (ZxVolTab) drops
# about 1.7 dB a step.
STEP_DB = 1.7

# timbre: name -> {harmonic: amplitude}
SPECTRA = {
    'pluck':    {k: k ** -1.25 for k in range(1, 25)},
    'bell':     {1: 1.0, 2: 0.55, 3: 0.45, 4: 0.30, 5: 0.22, 6: 0.14, 7: 0.10},
    'bass':     {1: 1.0, 2: 0.55, 3: 0.35, 4: 0.20, 5: 0.12, 6: 0.07, 7: 0.04},
    'marimba':  {1: 1.0, 4: 0.30, 9: 0.08},
    'pad':      {1: 1.0, 2: 0.45, 3: 0.30, 4: 0.18, 5: 0.10, 6: 0.06},
}
TIMBRES = list(SPECTRA)


def page_of(timbre, hz):
    t = TIMBRES.index(timbre)
    for b, top in enumerate(BANDS):
        if hz <= top:
            return WAVE0 + t * NB + b
    return WAVE0 + t * NB + NB - 1


def timbre_waves():
    """The pages for every timbre and band: 256 bytes each."""
    out = bytearray()
    for name in TIMBRES:
        spec = SPECTRA[name]
        for top in BANDS:
            kmax = max(1, int(ALIAS_HZ / top))
            ks = [(k, a) for k, a in sorted(spec.items()) if k <= kmax]
            vals = []
            for i in range(256):
                vals.append(sum(a * math.sin(2 * math.pi * k * i / 256)
                                for k, a in ks))
            peak = max(abs(v) for v in vals) or 1.0
            out += bytes(max(1, min(255, int(round(128 + 112 * v / peak))))
                         for v in vals)
    return bytes(out)


NPAGES = len(TIMBRES) * NB


def doc_fo(hz):
    return max(1, min(65535, int(32 * hz / DOC_DIV + 0.5)))


# What each General MIDI program (and the drum channel) becomes.
# (timbre, base step, decay: [(seconds, steps lower)], longest, release)
PLUCK = [(0.12, 2), (0.35, 2), (0.9, 3)]
INSTR = {
    'pluck': ('pluck', 2, PLUCK, 1.8),
    'synth': ('bell', 3, [(0.25, 2), (0.8, 2), (1.6, 3)], 2.4),
    'dulcimer': ('pluck', 2, [(0.10, 2), (0.30, 2), (0.7, 3)], 1.5),
    'bass': ('bass', 1, [], 99.0),
    'marimba': ('marimba', 2, [(0.08, 2), (0.25, 3)], 0.9),
}


def instrument_of(program):
    if program in (99,):
        return 'synth'
    if program in (15,):
        return 'dulcimer'
    if program in (12,):
        return 'marimba'
    if program in (32, 33, 34, 35, 36, 37, 38, 39, 43):
        return 'bass'
    return 'pluck'


def drum_of(note):
    if note in (35, 36):
        return 3, 5000
    if note in (38, 40, 37, 39):
        return 2, 9000
    if note in (41, 43, 45, 47, 48, 50):          # toms: a kick, tuned up
        return 3, 5000 + (note - 41) * 450
    return 1, 12000


def read_notes(path):
    """[(start s, end s, channel, note, velocity, program)] and the length."""
    import mido
    mid = mido.MidiFile(path)
    prog = {}
    vol = {}
    on = {}
    notes = []
    t = 0.0
    for msg in mid:                       # merged, delta times in seconds
        t += msg.time
        if msg.type == 'program_change':
            prog[msg.channel] = msg.program
        elif msg.type == 'control_change' and msg.control == 7:
            vol[msg.channel] = msg.value
        elif msg.type == 'note_on' and msg.velocity > 0:
            on.setdefault((msg.channel, msg.note), []).append(
                (t, msg.velocity, prog.get(msg.channel, 0),
                 vol.get(msg.channel, 100)))
        elif msg.type in ('note_off', 'note_on'):
            lst = on.get((msg.channel, msg.note))
            if lst:
                t0, v, p, cv = lst.pop(0)
                notes.append((t0, t, msg.channel, msg.note, v, p, cv))
    for (ch, n), lst in on.items():
        for t0, v, p, cv in lst:
            notes.append((t0, t, ch, n, v, p, cv))
    notes.sort()
    return notes, t


def step_of(velocity, chvol, base):
    amp = (velocity / 127.0) * (chvol / 127.0)
    db = 20 * math.log10(max(amp, 1e-3))
    return max(0, min(13, base + int(round(-db / STEP_DB))))


def build_events(path, timers=None, drop_dupes=True, verbose=False):
    """The extra-voice events of a MIDI file as (tick, order, bytes)."""
    notes, length = read_notes(path)
    bass_keys = {(round(t0, 2), n) for t0, t1, ch, n, v, p, cv in notes
                 if ch == 5}
    plan = []                             # (tick, osc-less description)
    for t0, t1, ch, n, v, p, cv in notes:
        if ch == 9:
            kind, rate = drum_of(n)
            plan.append((t0, t1, ch, n, v, cv, ('drum', kind, rate)))
            continue
        inst = instrument_of(p)
        if drop_dupes and ch == 1 and (round(t0, 2), n) in bass_keys:
            continue                      # the synth doubling the contrabass
        if ch == 3:                      # the taiko: a drum, tuned low
            plan.append((t0, t1, ch, n, v, cv, ('drum', 3, 3600 + n * 25)))
            continue
        plan.append((t0, t1, ch, n, v, cv, ('tone', inst)))
    plan.sort(key=lambda x: x[0])

    ev = []                               # (tick, order, osc, bytes, note id)
    free_at = [0] * NVOICES               # tick when each oscillator is free
    owner = [None] * NVOICES
    cut = {}                              # note id -> tick its oscillator was taken
    steals = 0
    maxbusy = 0
    for nid, (t0, t1, ch, n, v, cv, what) in enumerate(plan):
        k0 = int(round(t0 * OUT_HZ))
        k1 = max(k0 + 2, int(round(t1 * OUT_HZ)))
        if what[0] == 'drum':
            _, kind, rate = what
            step = step_of(v, cv, 2)
            end = k0 + int(0.25 * OUT_HZ)
            page, size = DRUM_PAGE[kind], 0x18
            fo = doc_fo(rate)
            steps = []
        else:
            tim, base, decay, longest = INSTR[what[1]]
            hz = 440.0 * 2 ** ((n - 69) / 12.0)
            step = step_of(v, cv, base)
            page, size = page_of(tim, hz), 0
            fo = doc_fo(hz * 256)
            steps = []
            last = k1
            cur = step
            for sec, drop in decay:
                kd = k0 + int(round(sec * OUT_HZ))
                if kd >= k1 - 2:
                    break
                cur = min(14, cur + drop)
                steps.append((kd, cur))
            if longest < 90 and (k1 - k0) > longest * OUT_HZ:
                last = k0 + int(longest * OUT_HZ)
            steps = [(kd, st) for kd, st in steps if kd < last - 3]
            steps.append((last - 3, min(14, cur + 3)))   # a short fade, then halt
            end = last + 1
        cand = [i for i in range(NVOICES) if free_at[i] <= k0]
        if cand:
            osc = cand[0]
        else:
            osc = min(range(NVOICES), key=lambda i: free_at[i])
            cut[owner[osc]] = k0
            steals += 1
        owner[osc] = nid
        free_at[osc] = end
        maxbusy = max(maxbusy, sum(1 for f in free_at if f > k0))
        ev.append((k0, 1, osc, struct.pack('<BBH', 0, 7 | 0x80 | (step << 3),
                                           osc | 0x100)
                   + struct.pack('<BBH', page, size, fo), nid))
        for kd, st in steps:
            ev.append((kd, 2, osc, struct.pack('<BBH', 0, 7 | 0x80 | (st << 3),
                                               osc), nid))
        ev.append((end, 0, osc, struct.pack('<BBH', 0, 7 | 0x80 | (15 << 3),
                                            osc), nid))
    # what a taken oscillator's old note had still to say would cut the new one
    ev = [e for e in ev if e[4] not in cut or e[1] == 1 or e[0] <= cut[e[4]]]
    for k, val in (timers or []):
        ev.append((k, 3, -1, struct.pack('<BBH', 0, 4, val), -1))
    ev.sort(key=lambda e: (e[0], e[1]))
    if verbose:
        print(f'{len(plan)} notes, {steals} stolen oscillators, '
              f'up to {maxbusy} sounding at once, {length:.1f} s')
    return ev, length


def pack(ev, tail=60):
    """Bytes with deltas, a nop for a gap over 255 ticks, and the end."""
    out = bytearray()
    prev = 0
    for k, order, osc, b, _nid in ev:
        dt = k - prev
        prev = k
        while dt > 255:
            out += struct.pack('<BBH', 255, 7, 0)
            dt -= 255
        out += bytes([dt]) + b[1:]
    dt = tail
    while dt > 255:
        out += struct.pack('<BBH', 255, 7, 0)
        dt -= 255
    out += struct.pack('<BBH', dt, 5, 0)
    return bytes(out)


def convert(path, timers=None, verbose=False):
    ev, length = build_events(path, timers, verbose=verbose)
    return pack(ev)


if __name__ == '__main__':
    pk = convert(sys.argv[1], verbose=True)
    print(len(pk), 'bytes')
