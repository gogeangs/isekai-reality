"""아르카 배경음악 6곡 — 직접 작곡(MIDI) → FluidR3_GM(MIT)로 소리 → 이음매 없는 반복 mp3."""
import random, subprocess, os, sys
from midiutil import MIDIFile

random.seed(7)
NOTE = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def p(name):
    """'F#5' → midi number"""
    n = NOTE[name[0]]
    i = 1
    while i < len(name) and name[i] in '#b':
        n += 1 if name[i] == '#' else -1
        i += 1
    return n + 12 * (int(name[i:]) + 1)


def chord(sym):
    """'Dm', 'C7', 'A/C#', 'Bb', 'Em/G', 'Gsus' → (bass pc, [pcs])"""
    bass = None
    if '/' in sym:
        sym, bass = sym.split('/')
    r = NOTE[sym[0]]
    i = 1
    while i < len(sym) and sym[i] in '#b':
        r += 1 if sym[i] == '#' else -1
        i += 1
    q = sym[i:]
    if q.startswith('m') and not q.startswith('maj'):
        ivs = [0, 3, 7]
        q = q[1:]
    else:
        ivs = [0, 4, 7]
    if q == '7':
        ivs = ivs + [10]
    if q == 'sus':
        ivs = [0, 5, 7]
    pcs = [(r + x) % 12 for x in ivs]
    if bass:
        b = NOTE[bass[0]] + (1 if '#' in bass else -1 if 'b' in bass[1:] else 0)
    else:
        b = r
    return b % 12, pcs


def near(pc, lo):
    """pc 를 lo 이상 가장 가까운 음으로"""
    n = lo + ((pc - lo) % 12)
    return n


class Song:
    def __init__(self, name, bpm, beats_per_bar):
        self.name, self.bpm, self.bpb = name, bpm, beats_per_bar
        self.m = MIDIFile(16, deinterleave=False)
        self.tracks = {}
        for t in range(16):
            self.m.addTempo(t, 0, bpm)

    def inst(self, ch, program, vol=100, pan=64, rev=60):
        self.m.addProgramChange(ch, ch, 0, program)
        self.m.addControllerEvent(ch, ch, 0, 7, vol)
        self.m.addControllerEvent(ch, ch, 0, 10, pan)
        self.m.addControllerEvent(ch, ch, 0, 91, rev)

    def note(self, ch, pitch, t, dur, vel):
        vel = max(1, min(127, int(vel + random.randint(-5, 5))))
        self.m.addNote(ch, ch, pitch, t, dur, vel)

    def melody(self, ch, mel, t0, vel=90, octave=0, legato=0.95):
        t = t0
        for bar in mel:
            for (nm, d) in bar:
                if nm != 'r':
                    self.note(ch, p(nm) + 12 * octave, t, d * legato, vel)
                t += d
        return t

    def save(self, path):
        with open(path, 'wb') as f:
            self.m.writeFile(f)


def bars_len(prog, bpb):
    return len(prog) * bpb


# ───────── 반주 모양들
def pad(s, ch, prog, t0, bpb, lo=55, vel=55):
    for i, c in enumerate(prog):
        b, pcs = chord(c)
        for pc in pcs[:3]:
            s.note(ch, near(pc, lo), t0 + i * bpb, bpb * 0.98, vel)


def bass_line(s, ch, prog, t0, bpb, lo=36, pattern='root', vel=80):
    for i, c in enumerate(prog):
        b, pcs = chord(c)
        root = near(b, lo)
        tb = t0 + i * bpb
        if pattern == 'root':
            s.note(ch, root, tb, bpb * 0.9, vel)
        elif pattern == 'half':
            s.note(ch, root, tb, bpb / 2 * 0.9, vel)
            s.note(ch, near(pcs[2], lo), tb + bpb / 2, bpb / 2 * 0.9, vel - 10)
        elif pattern == 'eighth':
            for k in range(int(bpb * 2)):
                s.note(ch, root if k % 4 != 3 else root + 12, tb + k * 0.5, 0.42, vel - (0 if k % 2 == 0 else 15))
        elif pattern == 'waltz':
            s.note(ch, root, tb, 0.9, vel)


def arp(s, ch, prog, t0, bpb, lo=55, step=0.5, vel=60, shape=(0, 1, 2, 1)):
    for i, c in enumerate(prog):
        b, pcs = chord(c)
        notes = sorted(near(pc, lo) for pc in pcs[:3])
        notes = notes + [notes[0] + 12]
        tb = t0 + i * bpb
        k = 0
        while k * step < bpb - 1e-6:
            n = notes[shape[k % len(shape)] % len(notes)]
            s.note(ch, n, tb + k * step, step * 1.6, vel - (0 if k % 2 == 0 else 8))
            k += 1


def waltz_chords(s, ch, prog, t0, lo=57, vel=55):
    for i, c in enumerate(prog):
        b, pcs = chord(c)
        for beat in (1, 2):
            for pc in pcs[:3]:
                s.note(ch, near(pc, lo), t0 + i * 3 + beat, 0.5, vel)


def stabs(s, ch, prog, t0, bpb, lo=52, vel=70, every=0.5):
    for i, c in enumerate(prog):
        b, pcs = chord(c)
        k = 0
        while k * every < bpb - 1e-6:
            for pc in pcs[:3]:
                s.note(ch, near(pc, lo), t0 + i * bpb + k * every, every * 0.45, vel - (0 if k % 2 == 0 else 12))
            k += 1


def drums(s, prog_len_bars, t0, bpb, style, vel=80):
    ch = 9
    for bar in range(prog_len_bars):
        tb = t0 + bar * bpb
        if style == 'light':
            for k in range(int(bpb * 2)):
                s.note(ch, 42, tb + k * 0.5, 0.2, vel - 35 - (0 if k % 2 == 0 else 10))
            s.note(ch, 36, tb, 0.3, vel - 25)
            s.note(ch, 37, tb + 1, 0.2, vel - 35)
            s.note(ch, 36, tb + 2, 0.3, vel - 30)
            s.note(ch, 37, tb + 3, 0.2, vel - 35)
        elif style == 'battle':
            for k in range(int(bpb * 2)):
                s.note(ch, 42, tb + k * 0.5, 0.2, vel - 20 - (0 if k % 2 == 0 else 12))
            for kb in (0, 1.5, 2, 3.5) if bar % 2 else (0, 2, 2.5):
                s.note(ch, 36, tb + kb, 0.3, vel)
            s.note(ch, 38, tb + 1, 0.3, vel - 5)
            s.note(ch, 38, tb + 3, 0.3, vel - 5)
            if bar % 8 == 0:
                s.note(ch, 49, tb, 1.5, vel - 5)
            if bar % 4 == 3:
                for k in range(4):
                    s.note(ch, 38, tb + 3 + k * 0.25, 0.2, vel - 25 + k * 6)
        elif style == 'boss':
            for k in range(int(bpb * 2)):
                s.note(ch, 36, tb + k * 0.5, 0.3, vel - (0 if k % 2 == 0 else 18))
            s.note(ch, 38, tb + 1, 0.3, vel)
            s.note(ch, 38, tb + 3, 0.3, vel)
            for k in range(int(bpb * 4)):
                s.note(ch, 42, tb + k * 0.25, 0.15, vel - 45)
            if bar % 4 == 0:
                s.note(ch, 49, tb, 2, vel)
                s.note(ch, 57, tb, 2, vel - 15)


def timpani(s, ch, prog, t0, bpb, lo=41, vel=85, roll_last=True):
    for i, c in enumerate(prog):
        b, pcs = chord(c)
        s.note(ch, near(b, lo), t0 + i * bpb, 0.8, vel)
        if i % 4 == 3 and roll_last:
            for k in range(8):
                s.note(ch, near(b, lo), t0 + i * bpb + 2 + k * 0.25, 0.25, vel - 30 + k * 4)


def harmony_below(mel, scale_pcs):
    """멜로디 3도 아래(음계 안에서)"""
    out = []
    for bar in mel:
        nb = []
        for nm, d in bar:
            if nm == 'r':
                nb.append((nm, d)); continue
            m = p(nm)
            cand = m - 3 if (m - 3) % 12 in scale_pcs else m - 4
            nb.append((cand, d))
        out.append(nb)
    return out


def melody_raw(s, ch, mel, t0, vel=70, octave=0):
    t = t0
    for bar in mel:
        for (n, d) in bar:
            if n != 'r':
                s.note(ch, n + 12 * octave, t, d * 0.95, vel)
            t += d


def M(*bars):
    out = []
    for bar in bars:
        nb = []
        for tok in bar.split():
            nm, d = tok.split(':')
            nb.append((nm, float(d)))
        out.append(nb)
    return out


# ══════════════════ 1. 마을 — 햇살 드는 마을 (F장조 · 3/4 · 96)
def town():
    s = Song('town', 96, 3)
    prog = ['F', 'C/E', 'Dm', 'Bb', 'F', 'C', 'Bb', 'C', 'Dm', 'Am', 'Bb', 'F', 'Gm', 'C', 'F', 'C7']
    mel = M('A4:1 C5:1 F5:1', 'E5:2 D5:0.5 C5:0.5', 'D5:1 F5:1 A5:1', 'G5:2 F5:1',
            'C5:1.5 D5:0.5 C5:1', 'G4:1 A4:1 Bb4:1', 'D5:1 C5:1 Bb4:1', 'C5:3',
            'F5:1 E5:1 D5:1', 'C5:1.5 A4:0.5 C5:1', 'D5:1 F5:1 Bb5:1', 'A5:2 F5:1',
            'G5:1 Bb5:1 A5:1', 'G5:1 F5:1 E5:1', 'F5:3', 'E5:1 G5:1 Bb4:1')
    s.inst(0, 73, 100, 64, 70)   # flute
    s.inst(1, 46, 90, 40, 70)    # harp
    s.inst(2, 45, 80, 88, 50)    # pizzicato
    s.inst(3, 32, 85, 64, 40)    # acoustic bass
    s.inst(4, 71, 85, 80, 70)    # clarinet
    s.inst(5, 48, 55, 64, 80)    # strings pad
    L = bars_len(prog, 3)
    for rep in range(2):          # 두 번 그려서 가운데를 잘라 이음매 없게
        for pas in range(2):
            t0 = (rep * 2 + pas) * L
            arp(s, 1, prog, t0, 3, lo=53, step=0.5, vel=55, shape=(0, 1, 2, 3, 2, 1))
            waltz_chords(s, 2, prog, t0, lo=57, vel=45)
            bass_line(s, 3, prog, t0, 3, lo=41, pattern='waltz', vel=75)
            if pas == 0:
                s.melody(0, mel, t0, vel=85)
            else:
                s.melody(0, mel, t0, vel=88)
                melody_raw(s, 4, harmony_below(mel, [5, 7, 9, 10, 0, 2, 4]), t0, vel=60)
                pad(s, 5, prog, t0, 3, lo=53, vel=40)
    return s, 2 * L


# ══════════════════ 2. 지도 · 걷기 — 바람 따라 걷는 길 (D장조 · 4/4 · 112)
def field():
    s = Song('field', 112, 4)
    prog = ['D', 'A/C#', 'Bm', 'G', 'D', 'A', 'G', 'A', 'Bm', 'F#m', 'G', 'D', 'Em', 'A', 'D', 'A7']
    mel = M('F#5:1 A5:1 D6:1.5 C#6:0.5', 'B5:1 A5:2 E5:1', 'F#5:1 G5:0.5 A5:0.5 B5:1.5 A5:0.5', 'G5:3 D5:1',
            'F#5:1 E5:0.5 D5:0.5 E5:1 F#5:1', 'E5:1 C#5:1 A4:2', 'B4:1 D5:1 G5:1 F#5:1', 'E5:4',
            'D5:1 F#5:1 B5:1.5 A5:0.5', 'A5:1 F#5:1 C#5:2', 'D5:1 E5:0.5 F#5:0.5 G5:1 B5:1', 'A5:3 F#5:1',
            'G5:1 F#5:1 E5:1 B4:1', 'C#5:1 E5:1 A5:1.5 G5:0.5', 'F#5:4', 'E5:1 G5:1 C#5:1 A4:1')
    s.inst(0, 79, 100, 64, 70)   # ocarina
    s.inst(1, 0, 80, 50, 60)     # piano
    s.inst(2, 48, 60, 78, 80)    # strings
    s.inst(3, 33, 85, 64, 40)    # finger bass
    s.inst(4, 40, 75, 90, 70)    # violin counter
    L = bars_len(prog, 4)
    for rep in range(2):
        for pas in range(2):
            t0 = (rep * 2 + pas) * L
            arp(s, 1, prog, t0, 4, lo=57, step=0.5, vel=55, shape=(0, 1, 2, 3, 2, 1, 2, 1))
            pad(s, 2, prog, t0, 4, lo=55, vel=45)
            bass_line(s, 3, prog, t0, 4, lo=38, pattern='half', vel=75)
            drums(s, len(prog), t0, 4, 'light', vel=85)
            s.melody(0, mel, t0, vel=88 if pas == 0 else 92)
            if pas == 1:
                melody_raw(s, 4, harmony_below(mel, [2, 4, 6, 7, 9, 11, 1]), t0, vel=55)
    return s, 2 * L


# ══════════════════ 3. 전투 — 칼끝의 리듬 (A단조 · 4/4 · 140)
def battle():
    s = Song('battle', 140, 4)
    prog = ['Am', 'F', 'G', 'Em', 'Am', 'F', 'Dm', 'E', 'F', 'G', 'Am', 'Am', 'F', 'G', 'E', 'E']
    mel = M('A4:1.5 C5:0.5 E5:1 A5:1', 'G5:1 F5:1 E5:1 C5:1', 'D5:1.5 E5:0.5 G5:1 B5:1', 'G5:2 E5:2',
            'A5:1 G5:0.5 E5:0.5 A5:1 C6:1', 'B5:1 A5:1 F5:2', 'D5:1 F5:1 A5:1 D6:1', 'B5:2 G#5:2',
            'C6:2 A5:1 F5:1', 'B5:2 G5:1 D5:1', 'E5:1 A5:1 C6:1 E6:1', 'E6:3 D6:0.5 C6:0.5',
            'A5:1.5 C6:0.5 A5:1 F5:1', 'G5:1.5 B5:0.5 D6:1 B5:1', 'G#5:1 B5:1 E6:1 D6:1', 'B5:2 G#5:1 E5:1')
    s.inst(0, 61, 105, 64, 50)   # brass section
    s.inst(1, 48, 85, 40, 50)    # strings stabs
    s.inst(2, 33, 95, 64, 30)    # bass
    s.inst(3, 47, 95, 64, 50)    # timpani
    s.inst(4, 56, 85, 90, 50)    # trumpet double
    L = bars_len(prog, 4)
    for rep in range(2):
        for pas in range(2):
            t0 = (rep * 2 + pas) * L
            stabs(s, 1, prog, t0, 4, lo=52, vel=72, every=0.5)
            bass_line(s, 2, prog, t0, 4, lo=33, pattern='eighth', vel=92)
            drums(s, len(prog), t0, 4, 'battle', vel=100)
            timpani(s, 3, prog, t0, 4, lo=40, vel=90)
            s.melody(0, mel, t0, vel=100, legato=0.85)
            if pas == 1:
                s.melody(4, mel, t0, vel=80, octave=0, legato=0.8)
    return s, 2 * L


# ══════════════════ 4. 보스 — 잿빛의 왕좌 (D단조 · 4/4 · 152)
def boss():
    s = Song('boss', 152, 4)
    prog = ['Dm', 'Bb', 'C', 'A', 'Dm', 'Gm', 'A', 'A', 'Bb', 'C', 'Dm', 'Dm', 'Gm', 'A', 'Dm', 'A']
    mel = M('D5:2 F5:1 A5:1', 'Bb5:2 A5:1 G5:1', 'A5:1.5 G5:0.5 E5:1 C5:1', 'E5:2 C#5:2',
            'D5:1 F5:1 A5:1 D6:1', 'C6:1 Bb5:1 G5:2', 'A5:1 C#6:1 E6:1 G5:1', 'A5:4',
            'F5:1 Bb5:1 D6:2', 'E6:1 D6:1 C6:2', 'D6:1.5 A5:0.5 F5:1 D5:1', 'A5:4',
            'G5:1 Bb5:1 D6:1 G6:1', 'F6:1 E6:1 C#6:2', 'D6:1 A5:1 F5:1 D5:1', 'E5:1 A5:1 C#6:1 E6:1')
    s.inst(0, 60, 105, 64, 60)   # french horn
    s.inst(1, 48, 90, 40, 50)    # strings ostinato
    s.inst(2, 57, 90, 64, 50)    # trombone
    s.inst(3, 47, 100, 64, 50)   # timpani
    s.inst(4, 52, 70, 64, 90)    # choir
    s.inst(5, 56, 90, 88, 50)    # trumpet
    s.inst(6, 43, 95, 64, 30)    # contrabass
    L = bars_len(prog, 4)
    for rep in range(2):
        for pas in range(2):
            t0 = (rep * 2 + pas) * L
            # 16분 오스티나토
            for i, c in enumerate(prog):
                b, pcs = chord(c)
                r = near(b, 50)
                for k in range(16):
                    n = r if k % 2 == 0 else (r + 12 if k % 4 == 1 else near(pcs[2], r))
                    s.note(1, n, t0 + i * 4 + k * 0.25, 0.2, 78 - (k % 2) * 12)
            pad(s, 2, prog, t0, 4, lo=43, vel=70)
            pad(s, 4, prog, t0, 4, lo=60, vel=60)
            bass_line(s, 6, prog, t0, 4, lo=31, pattern='eighth', vel=95)
            drums(s, len(prog), t0, 4, 'boss', vel=100)
            timpani(s, 3, prog, t0, 4, lo=38, vel=100)
            s.melody(0, mel, t0, vel=105, legato=0.9)
            if pas == 1:
                s.melody(5, mel, t0, vel=88, legato=0.85)
    return s, 2 * L


# ══════════════════ 5. 이야기 장면 — 다섯 등불의 노래 (C장조 · 4/4 · 72)
def story():
    s = Song('story', 72, 4)
    prog = ['C', 'G/B', 'Am', 'Em/G', 'F', 'C/E', 'Dm', 'G', 'Am', 'Em', 'F', 'C', 'Dm', 'G', 'C', 'G']
    mel = M('E5:1 G5:1 C6:2', 'B5:1 A5:0.5 G5:0.5 D5:2', 'C5:1 E5:1 A5:1.5 G5:0.5', 'G5:3 E5:1',
            'F5:1 A5:1 C6:1.5 B5:0.5', 'G5:2 E5:1 G5:1', 'F5:1 E5:1 D5:1 A4:1', 'B4:2 D5:2',
            'C5:1 E5:1 A5:2', 'G5:1 E5:1 B4:2', 'A4:1 C5:1 F5:1.5 E5:0.5', 'E5:3 G5:1',
            'A5:1.5 G5:0.5 F5:1 D5:1', 'B4:1 D5:1 G5:1 F5:1', 'E5:4', 'D5:2 B4:2')
    s.inst(0, 0, 95, 64, 75)     # piano melody
    s.inst(1, 0, 75, 64, 75)     # piano arp
    s.inst(2, 48, 70, 64, 90)    # strings
    s.inst(3, 42, 75, 40, 80)    # cello
    s.inst(4, 40, 85, 80, 85)    # violin melody
    L = bars_len(prog, 4)
    for rep in range(2):
        for pas in range(2):
            t0 = (rep * 2 + pas) * L
            arp(s, 1, prog, t0, 4, lo=48, step=0.5, vel=50, shape=(0, 2, 3, 2, 1, 2, 3, 2))
            bass_line(s, 3, prog, t0, 4, lo=36, pattern='root', vel=65)
            if pas == 0:
                s.melody(0, mel, t0, vel=80, octave=0)
            else:
                pad(s, 2, prog, t0, 4, lo=55, vel=50)
                s.melody(4, mel, t0, vel=80, legato=1.0)
                s.melody(0, mel, t0, vel=55, octave=1)
    return s, 2 * L


# ══════════════════ 6. 밤 — 별 아래 쉼터 (Eb장조 · 4/4 · 66)
def night():
    s = Song('night', 66, 4)
    prog = ['Eb', 'Cm', 'Ab', 'Bb', 'Eb', 'Gm', 'Ab', 'Bb', 'Cm', 'Gm', 'Ab', 'Eb', 'Fm', 'Bb', 'Eb', 'Bb']
    mel = M('G5:2 Bb5:2', 'C6:2 G5:2', 'Ab5:1 C6:1 Eb6:2', 'D6:3 Bb5:1',
            'G5:1 F5:1 Eb5:2', 'D5:2 G5:2', 'C6:1 Bb5:1 Ab5:1 F5:1', 'Bb5:4',
            'Eb6:2 C6:2', 'D6:2 Bb5:2', 'C6:1 Ab5:1 Eb5:2', 'G5:4',
            'Ab5:2 C6:2', 'Bb5:1 F5:1 D5:2', 'Eb5:4', 'F5:2 D5:2')
    s.inst(0, 8, 95, 64, 90)     # celesta
    s.inst(1, 46, 80, 40, 90)    # harp
    s.inst(2, 89, 60, 64, 100)   # warm pad
    s.inst(3, 32, 65, 64, 60)    # soft bass
    s.inst(4, 10, 70, 88, 90)    # music box
    L = bars_len(prog, 4)
    for rep in range(2):
        for pas in range(2):
            t0 = (rep * 2 + pas) * L
            arp(s, 1, prog, t0, 4, lo=51, step=1.0, vel=50, shape=(0, 1, 2, 1))
            pad(s, 2, prog, t0, 4, lo=55, vel=50)
            bass_line(s, 3, prog, t0, 4, lo=36, pattern='root', vel=55)
            s.melody(0, mel, t0, vel=75)
            if pas == 1:
                s.melody(4, mel, t0, vel=55, octave=-1)
    return s, 2 * L


SONGS = {'bgm_town': town, 'bgm_field': field, 'bgm_battle': battle,
         'bgm_boss': boss, 'bgm_story': story, 'bgm_night': night}

if __name__ == '__main__':
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    sf = '/usr/share/sounds/sf2/FluidR3_GM.sf2'
    for name, fn in SONGS.items():
        s, loop_beats = fn()
        mid = f'{out}/{name}.mid'
        s.save(mid)
        wav = f'{out}/{name}_full.wav'
        subprocess.run(['fluidsynth', '-ni', '-g', '0.6', '-r', '44100', '-F', wav, sf, mid],
                       check=True, capture_output=True)
        sec = loop_beats * 60 / s.bpm
        # 가운데 한 바퀴(앞 바퀴의 울림이 이어진 부분)를 잘라 이음매 없게
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-ss', f'{sec:.4f}', '-t', f'{sec:.4f}',
                        '-af', 'loudnorm=I=-18:TP=-1.5:LRA=11', '-ar', '44100', '-ac', '2',
                        '-c:a', 'libmp3lame', '-b:a', '160k', f'{out}/{name}.mp3'], check=True)
        os.remove(wav)
        print(name, f'{sec:.1f}s')
