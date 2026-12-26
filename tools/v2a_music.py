#!/usr/bin/env python3
"""v2a_music.py - the Amiga V2 music of Zak as ZMUS events.

ScummVM's player_v2a.cpp (GPL-2.0-or-later) plays an Amiga music resource
with V2A_Sound_Music: four lists of notes, each 16 bytes (when, period,
duration, Paula channel, instrument), and instruments that are a sample
(an attack, then a part that loops) with a volume envelope read one entry
per frame. Music() below is that class, ported; it runs at 60 Hz, as there.

compile() turns what it does into the extra-voice events of ZMUS
(zak_music.py). The instruments go into DOC RAM when the music starts,
each table on its own size boundary:

  - a sample that does not loop ends with a zero byte, which halts the
    oscillator where the sample ends, so it needs no room after it;
  - a sample that loops all through is resampled to a table of its own;
  - an attack with a loop after it is two tables: the attack plays, and
    the frame before it would run out the note goes on with the loop.

Room: the wave block from $9800 (the drum and MIDI pages, which only the
PCjr music used) and, when that is not enough (the main titles), $D000 up.
The four Paula channels are extra oscillators 8-15, left ones even, right
ones odd, out of the way of the effects (0-7).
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
VOL_FULL = 122          # DOC byte for Paula volume 63, as the effects
TMAX = 60 * 600         # ten minutes: no loop found by then is an error
OSC0 = 8                # first extra oscillator of the music
# DOC RAM pages the music may use, the first list first
POOLS = (range(0x98, 0xCE), range(0xD0, 0x100))


def be(d, o):
    return struct.unpack_from('>H', d, o)[0]


class Music:
    def __init__(s, d, inst, vol, c1, c2, c3, c4, samp, looped):
        s.d, s.inst, s.voloff, s.samp, s.looped = d, inst, vol, samp, looped
        s.ch = [dict(i=c, p=c, vb=0, vp=0, chan=0, dur=0, ticks=0) for c in (c1, c2, c3, c4)]

    def instrument(s, n):
        b = s.inst + (n << 5)
        return (be(s.d, b + 0x14), be(s.d, b + 0x18), be(s.d, b + 0x16), be(s.d, b + 0x10))

    def state(s):
        return tuple((c['p'], c['vb'], c['vp'], c['chan'], c['dur'], c['ticks']) for c in s.ch)

    def update(s, ops, t):
        d, j = s.d, 0
        for c in s.ch:
            if c['dur']:
                c['dur'] -= 1
                if not c['dur']:
                    ops.append((t, 'stop', c['chan']))
                else:
                    ops.append((t, 'vol', c['chan'], be(d, c['vb'] + (c['vp'] << 1))))
                    c['vp'] = (c['vp'] + 1) & 0xFF
                    if c['vp'] == 0:
                        ops.append((t, 'stop', c['chan']))
                        c['dur'] = 0
            if not c['p']:
                j += 1
                continue
            if be(d, c['p']) <= c['ticks']:
                if be(d, c['p'] + 2) == 0xFFFF:
                    if s.looped:
                        c['p'], c['ticks'] = c['i'], 0
                        if be(d, c['p']) > 0:
                            c['ticks'] += 1
                            continue
                    else:
                        c['p'] = 0
                        j += 1
                        continue
                rate = BASE / be(d, c['p'] + 2)
                n = be(d, c['p'] + 8)
                c['vb'] = s.voloff + (be(d, s.inst + (n << 5)) << 9)
                c['vp'] = 0
                c['chan'] = be(d, c['p'] + 6) & 3
                if c['dur']:
                    ops.append((t, 'stop', c['chan']))
                c['dur'] = be(d, c['p'] + 4)
                vol = be(d, c['vb'])
                c['vp'] = 1
                ops.append((t, 'start', c['chan'], n, rate, vol, c['dur']))
                c['p'] += 16
            c['ticks'] += 1
        return j < 4


def run(d, args):
    """(ops, end tick, loop (a, t) or None)."""
    m = Music(d, *args)
    ops = []
    m.update(ops, 0)
    seen = {m.state(): 0}
    each = [{m.state()[i]: 0} for i in range(4)]
    slow = None                                 # the channel that takes longest to come round
    for t in range(1, TMAX):
        if not m.update(ops, t):
            for ch in range(4):
                ops.append((t, 'stop', ch))
            return m, ops, t, None
        if m.looped:
            k = m.state()
            if k in seen:
                return m, ops, t, (seen[k], t)
            seen[k] = t
            for i in range(4):
                if each[i] is not None:
                    if k[i] in each[i]:
                        slow = (i, each[i][k[i]], t)
                        each[i] = None
                    else:
                        each[i][k[i]] = t
    if m.looped and slow and all(e is None for e in each):
        # the channels never meet again in step: loop when the slowest
        # one comes round (the others jump a little there)
        i, a, b = slow
        return m, [op for op in ops if op[0] <= b], b, (a, b)
    raise ValueError('music: no end and no loop in %d frames' % TMAX)


# --- the instruments in DOC RAM ------------------------------------------------

def _pcm(x):
    return bytes(np.clip(np.round(x) + 128, 1, 255).astype(np.uint8))


def _pow2(n, lo=256):
    t = lo
    while t < n:
        t *= 2
    return t


def _code(t):
    return {256: 0, 512: 1, 1024: 2, 2048: 3, 4096: 4, 8192: 5, 16384: 6}[t]


def _loop_table(x):
    """A loop resampled to the power of two nearest its length: (pcm, size, scale)."""
    n = len(x)
    t = _pow2(n)
    if t > 256 and t / n > 1.41:
        t //= 2
    t = min(t, 8192)
    y = signal.resample(x, t)
    return _pcm(y), t, t / n


class Alloc:
    def __init__(s):
        s.used = set()

    def get(s, table, nbytes):
        """First page of a table of `table` bytes holding `nbytes`."""
        tp = max(1, table // 256)
        occ = -(-nbytes // 256)
        for pool in POOLS:
            for p in range(pool.start - pool.start % tp, pool.stop, tp):
                pages = range(p, p + occ)
                if p >= pool.start and pages.stop <= pool.stop and not s.used & set(pages):
                    s.used |= set(pages)
                    return p
        raise ValueError('music: no room in DOC RAM for a %d-byte table' % table)


BASS_GAIN = 1.2         # the bass instruments' volume, 1.5 dB up


def bass(x, rate):
    """Is it a bass: more than half of its power below 150 Hz at this rate?"""
    if len(x) < 64:
        return False
    p = np.abs(np.fft.rfft((x - x.mean()) * np.hanning(len(x)), 65536)) ** 2
    f = np.fft.rfftfreq(65536, 1.0 / rate)
    return p[f < 150].sum() > 0.5 * p.sum()


def rich(x, rate, wrap):
    """A bass for a small speaker: the IIgs's own gives nothing back at 50-110 Hz,
    so louder would not help. Bent hard, the wave gets the harmonics above it,
    and the ear hears the note they belong to. The bend follows the note's own
    level, or it would stop as the note dies away. wrap: x is a loop."""
    w = max(8, int(rate / 45))                  # one turn of the lowest note
    pad = np.pad(x, 2 * w, mode='wrap' if wrap and len(x) >= 2 * w else 'edge')
    env = np.sqrt(np.convolve(pad ** 2, np.ones(w) / w, 'same')) * 1.5
    env = np.convolve(env, np.ones(w) / w, 'same')[2 * w:2 * w + len(x)]
    u = x / (env + np.abs(x).max() * 0.02)
    s = np.tanh(6 * (u + 0.25))                 # odd harmonics, and by its lean even ones
    r = np.abs(np.clip(u, -1.2, 1.2))           # the octave above, and its own
    y = env * (0.25 * u + 0.45 * s + 0.55 * np.tanh(5 * (r - 0.6)))
    if rate > 3600:                             # no buzz over the note
        sos = signal.butter(2, 1500, 'lowpass', fs=rate, output='sos')
        n = len(y)
        z = np.concatenate([y, y, y]) if wrap else np.pad(y, 200, mode='edge')
        y = signal.sosfiltfilt(sos, z)[n:2 * n] if wrap else signal.sosfiltfilt(sos, z)[200:200 + n]
    y = y - y.mean()
    return y * 126.0 / np.abs(y).max()


def instruments(m, ops):
    """Instrument n -> dict(kind, attack/loop tables), and the upload events."""
    d, smp0 = m.d, m.samp
    need = {}                                   # instrument -> samples a note can reach
    rates = {}
    for op in ops:
        if op[1] == 'start':
            n, rate, dur = op[3], op[4], op[6]
            need[n] = max(need.get(n, 0), int(rate * dur / 60) + 1)
            rates.setdefault(n, []).append(rate)
    al = Alloc()
    made, out, ups = {}, {}, []
    order = sorted(need, key=lambda n: -m.instrument(n)[1])
    for n in order:
        off, ln, loff, llen = m.instrument(n)
        key = (off, ln, loff, llen)
        if key in made:
            out[n] = made[key]
            continue
        x = np.frombuffer(bytes(d[smp0 + off:smp0 + off + ln]), np.int8).astype(np.float64)
        lx = np.frombuffer(bytes(d[smp0 + loff:smp0 + loff + llen]), np.int8).astype(np.float64)
        low = bass(x[:min(ln, need[n])], float(np.median(rates[n])))
        if low:
            hz = float(np.median(rates[n]))
            x = rich(x, hz, llen >= ln)
            if llen > 2 and loff >= off and loff + llen <= off + ln:
                lx = x[loff - off:loff - off + llen]    # the attack and its loop as one
            elif llen > 2:
                lx = rich(lx, hz, True)
        if llen <= 2:                           # plays once: the sample and a zero
            use = min(ln, need[n])
            # The DOC skips bytes when a note goes faster than its scan (26 kHz):
            # a single zero can be missed on the real chip, which then plays
            # what lies after it. Fill the last page with zeros, four at least.
            room = -use % 256
            if room < 4:
                use -= 4 - room
                room = 4
            pcm = _pcm(x[:use]) + b'\x00' * room
            t = _pow2(len(pcm))
            p = al.get(t, len(pcm))
            ins = dict(kind='once', a=(p, _code(t), 1.0))
            ups.append((p, pcm))
        elif loff == off and llen >= ln:        # loops all through
            pcm, t, sc = _loop_table(lx)
            p = al.get(t, t)
            ins = dict(kind='loop', l=(p, _code(t), sc))
            ups.append((p, pcm))
        else:                                   # an attack, then the loop
            pcm = _pcm(x)
            t = _pow2(len(pcm))
            p = al.get(t, len(pcm))
            lpcm, lt, sc = _loop_table(lx)
            lp = al.get(lt, lt)
            ins = dict(kind='attack', a=(p, _code(t), 1.0), l=(lp, _code(lt), sc), alen=ln)
            ups.append((p, pcm))
            ups.append((lp, lpcm))
        ins['gain'] = BASS_GAIN if low else 1.0
        made[key] = out[n] = ins
    events = []
    ups.sort()
    # pages next to each other go up in one event
    while ups:
        p, pcm = ups.pop(0)
        pcm = pcm + b'\x80' * (-len(pcm) % 256)
        while ups and ups[0][0] == p + len(pcm) // 256:
            q, more = ups.pop(0)
            pcm += more + b'\x80' * (-len(more) % 256)
        events.append(S.upload_event(p, pcm))
    return out, events


# --- into ZMUS ---------------------------------------------------------------

def _osc(ch):
    """Paula channels 0 and 3 are on the left, 1 and 2 on the right."""
    return OSC0 + 2 * ch + (0 if ch in (0, 3) else 1)


def _vol(osc, v):
    return struct.pack('<BBH', 0, 7 | 0x80 | ((v >> 4) << 3),
                       osc | ((v & 15) << 4) | (4 << 8))


STEPS = (150, 122, 100, 82, 67, 55, 45, 37, 30, 25, 20, 16, 13, 11, 8)   # ZxVolTab


def _note(osc, tab, rate, mode=1, step=14):
    page, code, scale = tab
    fo = min(0xFFFF, S.doc_fo(rate * scale))
    return (struct.pack('<BBH', 0, 7 | 0x80 | (step << 3), osc | (mode << 8))
            + struct.pack('<BBH', (page - 0x80) & 0xFF, (code << 3) | code, fo))


def compile(blob, args, timers=(), volume=1.0):
    """(ZMUS event bytes, loop offset or None, length in frames).
    args: as V2A_Sound_Music takes them, the last one `looped`.
    timers: (frame, value) music-timer events the scripts wait for."""
    m, ops, end, loop = run(bytes(blob), args)
    ins, ups = instruments(m, ops)
    if any(x['gain'] > 1 for x in ins.values()):
        volume *= 0.93                          # room for the bass: no clipping
    body = loop[0] if loop else None
    evs = [(0, u, -1) for u in ups]
    last = {}

    def byte(v, n):
        return max(0, min(255, int(round(VOL_FULL * volume * ins[n]['gain'] * v / 63.0))))
    on = {}                                     # Paula channel -> its instrument

    def vol(t, o, v, n):
        b = byte(v, n)
        if last.get(o) != b:
            last[o] = b
            evs.append((t, _vol(o, b)))
    ops_at = {}
    for op in ops:
        ops_at.setdefault(op[0], []).append(op)
    reset = body is None
    for op in ops:
        t, kind, ch = op[:3]
        if not reset and t > body:
            last.clear()                        # the loop comes round to here: say it all again
            reset = True
        o = _osc(ch)
        if kind == 'start':
            n, rate, v = op[3], op[4], op[5]
            it = ins[n]
            on[ch] = n
            b = byte(v, n)
            # the note's own volume step when the table has this volume
            st = STEPS.index(b) if b in STEPS else 14
            evs.append((t, _note(o, it['l' if it['kind'] == 'loop' else 'a'], rate, step=st)))
            last[o] = STEPS[st]
            vol(t, o, v, n)
        elif kind == 'vol':
            vol(t, o, op[3], on[ch])
        elif kind == 'stop':
            if not any(q[0] == t and q[1] == 'start' and q[2] == ch for q in ops_at.get(t, ())):
                evs.append((t, S.halt_event(o)))
            last.pop(o, None)
    # an attack goes on with its loop the frame before it would run out,
    # unless the channel was started again or stopped by then
    marks = sorted((op[0], op[2]) for op in ops if op[1] in ('start', 'stop'))
    for op in ops:
        if op[1] == 'start' and ins[op[3]]['kind'] == 'attack':
            t0, ch, it, rate = op[0], op[2], ins[op[3]], op[4]
            tk = t0 + max(1, int(it['alen'] * 60 / rate))
            nxt = [t for t, c in marks if c == ch and t > t0]
            if (not nxt or nxt[0] > tk) and tk < (loop[1] if loop else end) \
                    and (body is None or (t0 > body) == (tk > body)):
                vs = [byte(q[5] if q[1] == 'start' else q[3], op[3]) for q in ops
                      if q[2] == ch and q[1] in ('start', 'vol') and t0 <= q[0] <= tk]
                b = vs[-1]
                st = STEPS.index(b) if b in STEPS else 14
                evs.append((tk, _note(_osc(ch), it['l'], rate, step=st), 0))
                if st == 14 and b != STEPS[14]:
                    evs.append((tk, _vol(_osc(ch), b), 0))
    for tk, val in timers:
        evs.append((min(tk, end), struct.pack('<BBH', 0, 4, val & 0xFFFF)))
    evs = sorted(((e[0], e[2] if len(e) > 2 else 1, i, e[1]) for i, e in enumerate(evs)))
    evs = [(t, b) for t, _, _, b in evs]

    out = bytearray()
    now = 0

    def put(t, b):
        nonlocal now
        dl = t - now
        while dl > 255:
            out.extend(struct.pack('<BBH', 255, 7, 0))
            dl -= 255
        out.extend(bytes([dl]) + b[1:])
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
        dl = loop[1] - now
        while dl > 255:
            out.extend(struct.pack('<BBH', 255, 7, 0))
            dl -= 255
        out.extend(struct.pack('<BBH', dl, 5, 0))
        return bytes(out), lo, loop[1]
    dl = max(0, end - now)
    while dl > 255:
        out.extend(struct.pack('<BBH', 255, 7, 0))
        dl -= 255
    out.extend(struct.pack('<BBH', dl, 7, 0))
    out.extend(struct.pack('<BBH', 2, 5, 0))
    return bytes(out), None, end
