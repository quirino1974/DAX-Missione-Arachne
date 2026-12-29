"""Brani del jukebox della sala giochi (voce 176): quattro pezzi anni 50-60 di composizione PROPRIA (blues a 12 battute, slow blues, twist, valzer), sintetizzati qui
(onde additive, rumore filtrato, nessun campione e nessuna musica di terzi) e resi un po' "da disco": passa-banda, saturazione leggera, fruscio e qualche click.
Ogni brano e' un anello senza giunture (la coda dell'ultima battuta e' risommata all'inizio). Si esegue con Blender (ha numpy):
blender --background --python tools/music/jukebox.py -- <cartella_uscita>     poi  tools/music/to_ogg.py  (OGG Vorbis, bitrate 56k)
Titoli (come sul pannello del jukebox): A1 NEON ROAD BOOGIE, A2 LAST TRAM HOME, B1 COPPER MOON TWIST, B2 SNOWED IN AT BAR 12."""
import sys, os, math, wave
import numpy as np

SR = 24000
rng = np.random.default_rng(1945)

def midi(n): return 440.0 * 2 ** ((n - 69) / 12.0)

def lp(x, fc):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1.0 / SR)
    return np.fft.irfft(X / (1.0 + (f / fc) ** 4), len(x))

def hp(x, fc): return x - lp(x, fc)

def env(n, atk=0.005, dec=0.3, rel=0.02):
    t = np.arange(n) / SR
    e = np.exp(-t / dec) * np.minimum(1.0, t / max(atk, 1e-4))
    r = np.minimum(1.0, (n - np.arange(n)) / max(rel * SR, 1.0))
    return e * r

def tone(f, n, harm, dec, atk=0.005, vib=0.0, vib_hz=5.5):
    t = np.arange(n) / SR
    ph = 2 * np.pi * f * t + (vib * np.sin(2 * np.pi * vib_hz * t) if vib else 0.0)
    x = sum(a * np.sin(ph * (k + 1)) for k, a in enumerate(harm) if a)
    return x * env(n, atk, dec)

def epiano(note, dur, g=1.0):        # piano elettrico a tine: fondamentale + campana veloce
    n = int(SR * dur); f = midi(note)
    return g * (tone(f, n, [1.0, 0.35, 0.12, 0.05], 0.9) + 0.25 * tone(f * 4.0, n, [1.0], 0.12)) * 0.5

def organ(note, dur, g=1.0):         # organo a tiranti con leggero tremolo
    n = int(SR * dur); f = midi(note); t = np.arange(n) / SR
    x = tone(f, n, [1.0, 0.0, 0.7, 0.0, 0.4, 0.0, 0.0, 0.25], 60.0, 0.015) * (0.85 + 0.15 * np.sin(2 * np.pi * 6.2 * t))
    return g * x * 0.4

def bassn(note, dur, g=1.0):         # contrabbasso suonato: sinusoide con un po' di armoniche e attacco
    n = int(SR * dur); f = midi(note)
    return g * tone(f, n, [1.0, 0.45, 0.2, 0.1], 0.35, 0.004) * 0.9

def gtr(note, dur, g=1.0):           # chitarra pulita a corde pizzicate (dente di sega filtrato)
    n = int(SR * dur); f = midi(note); t = np.arange(n) / SR
    x = 2.0 * ((t * f) % 1.0) - 1.0 + 0.5 * (2.0 * ((t * f * 1.004) % 1.0) - 1.0)
    return g * lp(x, 2600) * env(n, 0.003, 0.28) * 0.35

def lead(note, dur, g=1.0):          # melodia: tono caldo con vibrato che entra dopo un attimo
    n = int(SR * dur); f = midi(note); t = np.arange(n) / SR
    vib = 0.0035 * np.minimum(1.0, t / 0.15) * np.sin(2 * np.pi * 5.3 * t)
    x = np.sin(2 * np.pi * f * t + 6.0 * vib) + 0.35 * np.sin(4 * np.pi * f * t + 6.0 * vib) + 0.15 * np.sin(6 * np.pi * f * t)
    return g * x * env(n, 0.02, 0.6, 0.04) * 0.45

def kick(): n = int(SR * 0.25); t = np.arange(n) / SR; f = 50 + 70 * np.exp(-t / 0.03); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.09) * 0.9
def snare(): n = int(SR * 0.22); t = np.arange(n) / SR; return (hp(rng.standard_normal(n), 1800) * np.exp(-t / 0.07) * 0.5 + np.sin(2 * np.pi * 185 * t) * np.exp(-t / 0.04) * 0.4) * 0.8
def brush(): n = int(SR * 0.2); t = np.arange(n) / SR; return hp(lp(rng.standard_normal(n), 6000), 2500) * np.minimum(1.0, t / 0.03) * np.exp(-t / 0.08) * 0.5
def hat(op=False): n = int(SR * (0.16 if op else 0.05)); t = np.arange(n) / SR; return hp(rng.standard_normal(n), 6500) * np.exp(-t / (0.07 if op else 0.015)) * 0.3
def rim(): n = int(SR * 0.05); t = np.arange(n) / SR; return np.sin(2 * np.pi * 900 * t) * np.exp(-t / 0.01) * 0.4

class Mix:
    def __init__(self, secs): self.n = int(SR * (secs + 2.0)); self.x = np.zeros(self.n)
    def add(self, t, s, g=1.0):
        i = int(t * SR)
        if i >= self.n: return
        j = min(self.n, i + len(s)); self.x[i:j] += s[:j - i] * g

def master(m, secs):
    x = m.x
    L = int(SR * secs)
    loop = x[:L].copy(); tail = x[L:]
    loop[:len(tail)] += tail[:L]          # anello senza giunture
    x = loop
    x = hp(lp(x, 7500), 70)
    x = np.tanh(x * 1.5) / np.tanh(1.5)
    n = len(x)
    cr = np.zeros(n); idx = rng.integers(0, n, int(secs * 1.5)); cr[idx] = rng.uniform(-0.04, 0.04, len(idx))
    x = x + hp(rng.standard_normal(n), 3000) * 0.004 + lp(cr, 6000)
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.85
    return x

def write(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())

BL = [0, 0, 0, 0, 5, 5, 0, 0, 7, 5, 0, 7]       # 12 battute: gradi (semitoni dalla tonica) dell'accordo
def chord(root, deg, minor7=False):
    r = root + deg
    return [r, r + 4, r + 7, r + 10] if not minor7 else [r, r + 3, r + 7, r + 10]

def a1_boogie():             # C, 142 bpm, shuffle, 2 giri
    bpm = 142; beat = 60.0 / bpm; bars = 24; secs = bars * 4 * beat; m = Mix(secs); root = 48
    pat = [0, 4, 7, 9, 10, 9, 7, 4]       # boogie-woogie del basso (ottavi)
    lead_ph = [[12, 15, 16, 19, 16, 15, 12, None], [19, 22, 21, 19, 16, 15, 12, None]]
    for b in range(bars):
        deg = BL[b % 12]; t0 = b * 4 * beat
        for i in range(8):
            t = t0 + (i // 2) * beat + (beat * 2.0 / 3.0 if i % 2 else 0.0)
            m.add(t, bassn(root - 12 + deg + pat[i], beat * 0.55), 0.8)
        for k in (1, 3):
            m.add(t0 + k * beat, epiano(root + 12 + deg + 4, 0.2) + epiano(root + 12 + deg + 10, 0.2), 0.55)
            m.add(t0 + k * beat + beat * 2.0 / 3.0, epiano(root + 12 + deg + 7, 0.2), 0.45)
        for k in range(4):
            m.add(t0 + k * beat, kick() if k in (0, 2) else snare(), 0.55 if k in (0, 2) else 0.45)
            m.add(t0 + k * beat, hat(), 0.5); m.add(t0 + k * beat + beat * 2.0 / 3.0, hat(), 0.35)
        if b >= 4:
            ph = lead_ph[(b // 2) % 2]
            for i, nt in enumerate(ph):
                if nt is not None: m.add(t0 + i * beat * 0.5 + (0.03 if i % 2 else 0.0), lead(root + 12 + nt + (0 if b % 4 < 2 else 0), beat * 0.45), 0.8)
    return master(m, secs)

def a2_slow():               # Si bemolle, 64 bpm in 12/8 (terzine), un giro
    bpm = 64; beat = 60.0 / bpm; bars = 12; secs = bars * 4 * beat; m = Mix(secs); root = 46
    mel = [(0, 15, 1.0), (1.5, 18, 0.5), (2, 17, 0.5), (2.5, 15, 1.2), (4, 12, 1.0), (5.5, 15, 0.5), (6, 15, 0.5), (7, 10, 1.0)]
    for b in range(bars):
        deg = BL[b]; t0 = b * 4 * beat
        m.add(t0, organ(root + deg, 3.9 * beat) + organ(root + deg + 4, 3.9 * beat) + organ(root + deg + 7, 3.9 * beat) + organ(root + deg + 10, 3.9 * beat), 0.35)
        for k in range(4):
            m.add(t0 + k * beat, bassn(root - 12 + deg + [0, 4, 7, 9][k], beat * 0.9), 0.85)
            for tr in (0, 2):
                m.add(t0 + k * beat + tr * beat / 3.0, brush(), 0.35 if tr == 0 else 0.22)
            if k in (1, 3): m.add(t0 + k * beat, rim(), 0.5)
        if b % 4 in (1, 3) or b >= 8:
            for (bt, nt, ln) in mel:
                m.add(t0 + bt * beat * 0.5, lead(root + 12 + nt, ln * beat * 0.9), 0.65)
    return master(m, secs)

def b1_twist():              # Mi, 160 bpm, ottavi dritti, riff di chitarra pulita, 2 giri
    bpm = 160; beat = 60.0 / bpm; bars = 24; secs = bars * 4 * beat; m = Mix(secs); root = 40
    riff = [0, 0, 7, 7, 9, 9, 7, 7]
    for b in range(bars):
        deg = BL[b % 12]; t0 = b * 4 * beat
        for i in range(8):
            t = t0 + i * beat * 0.5
            m.add(t, bassn(root - 0 + deg + [0, 0, 7, 7, 9, 9, 7, 7][i], beat * 0.45), 0.75)
            m.add(t, gtr(root + 24 + deg + riff[i], beat * 0.4) + gtr(root + 31 + deg + riff[i], beat * 0.4), 0.45)
            m.add(t, hat(i % 4 == 3), 0.5)
        for k in range(4):
            m.add(t0 + k * beat, kick() if k % 2 == 0 else snare(), 0.6 if k % 2 == 0 else 0.5)
        if b >= 4 and (b // 2) % 2 == 0:
            for i, nt in enumerate([24, 27, 28, 31, 28, 27, 24, 22]):
                m.add(t0 + i * beat * 0.5, lead(root + 24 + nt - 12, beat * 0.4), 0.55)
    return master(m, secs)

def b2_waltz():              # Fa, 118 bpm in 3/4, giro di 8 battute x3
    bpm = 118; beat = 60.0 / bpm; bars = 24; secs = bars * 3 * beat; m = Mix(secs); root = 41
    prog = [(0, 0), (5, 0), (7, 1), (0, 0), (9, 1), (2, 1), (7, 0), (0, 0)]      # (grado, minore7)
    mel = [[12, 14, 16], [17, 16, 14], [19, 17, 16], [12, 12, 14]]
    for b in range(bars):
        deg, mn = prog[b % 8]; t0 = b * 3 * beat
        m.add(t0, bassn(root - 12 + deg, beat * 0.9), 0.85)
        for k in (1, 2):
            for nt in chord(root + 12, deg, bool(mn))[:4]:
                m.add(t0 + k * beat, epiano(nt, beat * 0.8), 0.28)
        m.add(t0, brush(), 0.35); m.add(t0 + beat, brush(), 0.25); m.add(t0 + 2 * beat, brush(), 0.25); m.add(t0 + beat * 1.66, hat(), 0.3)
        if b >= 2:
            ph = mel[(b // 2) % 4] if b % 2 == 0 else mel[(b // 2 + 1) % 4][::-1]
            for i, nt in enumerate(ph):
                m.add(t0 + i * beat, lead(root + 12 + nt + deg * 0, beat * 0.95), 0.6)
    return master(m, secs)

if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "."
    os.makedirs(out, exist_ok=True)
    for name, fn in (("jukebox_a1", a1_boogie), ("jukebox_a2", a2_slow), ("jukebox_b1", b1_twist), ("jukebox_b2", b2_waltz)):
        x = fn(); write(os.path.join(out, name + ".wav"), x)
        print("WAV", name, round(len(x) / SR, 1), "s peak", round(float(np.max(np.abs(x))), 2), "rms", round(float(np.sqrt(np.mean(x ** 2))), 3))
