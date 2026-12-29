"""Sintesi della musica di dax: composizione propria (riff scritti qui sotto), nessun campione e nessuna musica di terzi.
Si esegue con Blender (ha numpy): blender --background --python tools/music/synth.py -- <cartella_uscita> [brano ...]
Produce WAV mono 32 kHz per ogni stem, poi li converte in OGG Vorbis con il mixdown di Blender (se disponibile)."""
import sys, os, math
import numpy as np

SR = 32000
rng = np.random.default_rng(1992)

def midi(n): return 440.0 * 2 ** ((n - 69) / 12.0)

def lowpass(x, fc):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    X *= 1.0 / (1.0 + (f / fc) ** 4)
    return np.fft.irfft(X, len(x))

def highpass(x, fc):
    return x - lowpass(x, fc)

def env_exp(n, decay):
    t = np.arange(n) / SR
    return np.exp(-t / decay)

def saw(f, n, detune=0.0):
    t = np.arange(n) / SR
    return 2.0 * ((t * f * (1 + detune)) % 1.0) - 1.0

def kick(dur=0.35):
    n = int(SR * dur)
    t = np.arange(n) / SR
    f = 45 + 90 * np.exp(-t / 0.04)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return (np.sin(ph) * np.exp(-t / 0.12) + 0.3 * rng.standard_normal(n) * np.exp(-t / 0.004)) * 1.0

def snare(dur=0.3):
    n = int(SR * dur)
    t = np.arange(n) / SR
    noise = highpass(rng.standard_normal(n), 1500) * np.exp(-t / 0.09)
    tone = np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.06)
    return 0.7 * noise + 0.5 * tone

def hat(dur=0.08, open_=False):
    n = int(SR * (0.25 if open_ else dur))
    t = np.arange(n) / SR
    return highpass(rng.standard_normal(n), 7000) * np.exp(-t / (0.12 if open_ else 0.02)) * 0.35

def guitar(note, dur, gain=9.0, mute=True, power=True):
    n = int(SR * dur)
    f = midi(note)
    x = saw(f, n) + 0.8 * saw(f, n, 0.004) + 0.6 * saw(f, n, -0.003)
    if power:
        x += 0.7 * saw(f * 1.5, n) + 0.5 * saw(f * 2, n, 0.002)
    x = lowpass(x, 2800 if mute else 3500)
    x = np.tanh(x * gain * 0.25)
    e = env_exp(n, 0.10 if mute else 1.2)
    atk = np.minimum(1.0, np.arange(n) / (0.004 * SR))
    rel = np.minimum(1.0, (n - np.arange(n)) / (0.01 * SR))
    return x * e * atk * rel

def bass(note, dur):
    n = int(SR * dur)
    f = midi(note)
    x = saw(f, n) * 0.6 + np.sin(2 * np.pi * f * np.arange(n) / SR)
    x = lowpass(x, 700)
    e = env_exp(n, 0.5)
    rel = np.minimum(1.0, (n - np.arange(n)) / (0.01 * SR))
    return x * e * rel * 0.9

def pad(notes, dur, bright=900):
    n = int(SR * dur)
    x = np.zeros(n)
    for nt in notes:
        f = midi(nt)
        x += saw(f, n, 0.003) + saw(f, n, -0.004) + 0.5 * saw(f * 0.5, n)
    x = lowpass(x, bright)
    t = np.arange(n) / SR
    x *= (0.6 + 0.4 * np.sin(2 * np.pi * t / dur * 2 - 1.2))
    a = np.minimum(1.0, t / 1.5) * np.minimum(1.0, (dur - t) / 1.5)
    return x * a * 0.25

def place(buf, snd, start):
    i = int(start * SR)
    if i >= len(buf):
        return
    j = min(len(buf), i + len(snd))
    buf[i:j] += snd[: j - i]

def render(bpm, bars, drums, riff, bass_line, pad_chords, gtr_gain=9.0, mute=True, parts=("pad", "bass", "gtr", "drums")):
    """drums: dict 'k','s','h','o' -> stringhe di 16 caratteri per battuta ('x' colpo); riff: lista di (step, nota, durata_in_step) su 16 step per battuta (ripetuta);
    bass_line: come riff; pad_chords: un accordo (lista di note) per battuta."""
    spb = 60.0 / bpm
    step = spb / 4.0
    total = bars * 4 * spb
    buf = np.zeros(int(total * SR) + SR)
    k, s, hh, o = kick(), snare(), hat(), hat(open_=True)
    for b in range(bars):
        t0 = b * 4 * spb
        if "drums" in parts:
            for i in range(16):
                ch = lambda key: drums.get(key, "." * 16)[i % len(drums.get(key, "."))] == "x"
                if ch("k"): place(buf, k * 0.9, t0 + i * step)
                if ch("s"): place(buf, s * 0.8, t0 + i * step)
                if ch("h"): place(buf, hh, t0 + i * step)
                if ch("o"): place(buf, o, t0 + i * step)
        if "gtr" in parts:
            for (st, nt, du) in riff[b % len(riff)]:
                place(buf, guitar(nt, du * step, gtr_gain, mute) * 0.55, t0 + st * step)
        if "bass" in parts:
            for (st, nt, du) in bass_line[b % len(bass_line)]:
                place(buf, bass(nt, du * step) * 0.8, t0 + st * step)
        if "pad" in parts:
            place(buf, pad(pad_chords[b % len(pad_chords)], 4 * spb), t0)
    out = buf[: int(total * SR)]
    # loop senza click: la coda che sborda si somma all'inizio
    tail = buf[int(total * SR):]
    out[: len(tail)] += tail[: len(out)]
    pk = np.max(np.abs(out)) + 1e-9
    return np.tanh(out / pk * 1.4) * 0.8

def write_wav(path, x):
    import wave
    pcm = (np.clip(x, -1, 1) * 32767).astype('<i2')
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())

E2, F2, G2, A2, B2, C3, D3, E3 = 40, 41, 43, 45, 47, 48, 50, 52

def track_mine():
    """MINIERA ZOGRED: E frigio, 66 BPM, riff lento e cupo; stem a (ambiente: pad+basso) e b (metallo: chitarre+batteria)"""
    riffs = [[(0, E2 + 12, 2), (2, E2 + 12, 2), (4, E2 + 12, 2), (6, F2 + 12, 2), (8, E2 + 12, 2), (10, E2 + 12, 2), (12, G2 + 12, 3), (15, F2 + 12, 1)],
             [(0, E2 + 12, 2), (2, E2 + 12, 2), (4, E2 + 12, 2), (6, B2 + 12, 2), (8, A2 + 12, 4), (12, G2 + 12, 2), (14, F2 + 12, 2)]]
    bass_l = [[(0, E2, 8), (8, E2, 4), (12, G2, 4)], [(0, E2, 8), (8, A2 - 12 + 12, 4), (12, F2, 4)]]
    drums = {"k": "x.......x.x.....", "s": "........x.......", "h": "x.x.x.x.x.x.x.x.", "o": "..............x."}
    chords = [[E2 + 12, B2 + 12], [E2 + 12, F2 + 12 + 7], [E2 + 12, G2 + 12], [F2 + 12, C3 + 12]]
    a = render(66, 8, drums, riffs, bass_l, chords, parts=("pad", "bass"))
    b = render(66, 8, drums, riffs, bass_l, chords, gtr_gain=9.0, parts=("gtr", "drums"))
    mix = a + b
    mix = mix / (np.max(np.abs(mix)) + 1e-9) * 0.85
    return {"mine_a": a, "mine_b": b, "mine_preview": np.concatenate([mix, mix])}

def track_base():
    """BUNKER / LABORATORI / SALA CONTROLLO: industrial metal, 100 BPM, D frigio"""
    D = 38
    riffs = [[(0, D + 12, 1), (1, D + 12, 1), (2, D + 12, 2), (4, D + 12, 1), (5, D + 12, 1), (6, D + 13, 2), (8, D + 12, 1), (9, D + 12, 1), (10, D + 12, 2), (12, D + 15, 2), (14, D + 13, 2)],
             [(0, D + 12, 1), (1, D + 12, 1), (2, D + 12, 2), (4, D + 12, 1), (5, D + 12, 1), (6, D + 17, 2), (8, D + 15, 4), (12, D + 13, 2), (14, D + 12, 2)]]
    bass_l = [[(0, D, 4), (4, D, 4), (8, D, 4), (12, D + 3, 2), (14, D + 1, 2)], [(0, D, 4), (4, D, 4), (8, D + 3, 4), (12, D + 1, 4)]]
    drums = {"k": "x..xx...x.x.x...", "s": "....x.......x...", "h": "x.x.x.x.x.x.x.x.", "o": "......x.......x."}
    chords = [[D + 12, D + 19], [D + 13, D + 20], [D + 12, D + 15], [D + 13, D + 17]]
    return {"base_a": render(100, 8, drums, riffs, bass_l, chords, parts=("pad", "bass")),
            "base_b": render(100, 8, drums, riffs, bass_l, chords, gtr_gain=12.0, parts=("gtr", "drums"))}

def track_combat():
    """COMBATTIMENTO / RAGNI / ALLARME: strato veloce, 140 BPM, E frigio, doppia cassa"""
    E = 40
    riffs = [[(0, E + 12, 1), (1, E + 12, 1), (2, E + 12, 1), (3, E + 13, 1), (4, E + 12, 1), (5, E + 12, 1), (6, E + 12, 1), (7, E + 15, 1),
              (8, E + 12, 1), (9, E + 12, 1), (10, E + 12, 1), (11, E + 13, 1), (12, E + 18, 2), (14, E + 17, 2)]]
    bass_l = [[(0, E, 2), (2, E, 2), (4, E, 2), (6, E, 2), (8, E, 2), (10, E, 2), (12, E + 6, 2), (14, E + 5, 2)]]
    drums = {"k": "xxxxxxxxxxxxxxxx", "s": "....x.......x...", "h": "x.x.x.x.x.x.x.x.", "o": "..............x."}
    chords = [[E + 12, E + 19]]
    return {"combat": render(140, 8, drums, riffs, bass_l, chords, gtr_gain=14.0, parts=("gtr", "bass", "drums"))}

def track_reactor():
    """SALA DEL PROPULSORE: lo stesso riff a 110 e a 170 BPM (il gioco passa dall'uno all'altro durante il timer)"""
    E = 40
    riffs = [[(0, E + 12, 1), (1, E + 12, 1), (2, E + 13, 2), (4, E + 12, 1), (5, E + 12, 1), (6, E + 15, 2), (8, E + 12, 1), (9, E + 12, 1), (10, E + 18, 2), (12, E + 17, 2), (14, E + 13, 2)]]
    bass_l = [[(0, E, 4), (4, E, 4), (8, E + 6, 4), (12, E + 5, 4)]]
    drums = {"k": "x.x.x.x.xx.xxx.x", "s": "....x.......x...", "h": "xxxxxxxxxxxxxxxx", "o": "..............x."}
    chords = [[E + 12, E + 19, E + 25]]
    return {"reactor_slow": render(110, 8, drums, riffs, bass_l, chords, gtr_gain=13.0),
            "reactor_fast": render(170, 8, drums, riffs, bass_l, chords, gtr_gain=15.0)}

def track_intro():
    """INTRO / MENU: tema lento ed epico, 54 BPM, E frigio"""
    E = 40
    riffs = [[(0, E + 12, 8), (8, F2 + 12, 4), (12, E + 12, 4)], [(0, E + 12, 8), (8, G2 + 12, 4), (12, F2 + 12, 4)]]
    bass_l = [[(0, E, 16)], [(0, E, 8), (8, F2 - 0, 8)]]
    drums = {"k": "x.......x.......", "s": "........x.......", "h": "..x...x...x...x.", "o": "................"}
    chords = [[E + 12, E + 19], [F2 + 12, C3 + 12], [E + 12, B2 + 12], [G2 + 12, D3 + 12]]
    return {"intro": render(54, 8, drums, riffs, bass_l, chords, gtr_gain=10.0, mute=False)}

def stingers():
    out = {}
    t = np.arange(int(SR * 3.0)) / SR
    death = (guitar(E2 + 12, 2.5, 11.0, mute=False) + 0.7 * bass(E2 - 12 + 12, 2.5) + 0.5 * kick(2.5)[: int(SR * 2.5)] if False else guitar(E2 + 12, 2.5, 11.0, mute=False))
    out["st_death"] = np.concatenate([death * 0.8, np.zeros(int(SR * 0.5))])
    win = guitar(E2 + 24, 1.0, 8.0, mute=False) + guitar(G2 + 24, 1.0, 8.0, mute=False) * 0.0
    seq = np.concatenate([guitar(n, 0.35, 9.0, mute=False) for n in (E2 + 12, G2 + 12, B2 + 12)] + [guitar(E3 + 12, 1.8, 9.0, mute=False)])
    out["st_win"] = seq * 0.8
    out["st_key"] = np.concatenate([bass(E2 + 24, 0.2), bass(B2 + 24, 0.5)]) * 0.8
    out["st_door"] = np.concatenate([bass(E2 + 12, 0.15), bass(G2 + 12, 0.35)]) * 0.8
    return out

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    outdir = argv[0]
    only = argv[1:]
    os.makedirs(outdir, exist_ok=True)
    jobs = {"mine": track_mine, "base": track_base, "combat": track_combat, "reactor": track_reactor, "intro": track_intro, "stingers": stingers}
    for nm, fn in jobs.items():
        if only and nm not in only:
            continue
        for k, x in fn().items():
            write_wav(os.path.join(outdir, k + ".wav"), x)
            print("WAV", k, round(len(x) / SR, 2), "s")
