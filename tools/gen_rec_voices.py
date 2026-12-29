#!/usr/bin/env python3
"""Rigenera assets/audio/voices/rec_1..6.wav (registrazione del convoglio MDSC LAB, di OGGI) con Piper offline + effetto nastro leggero.
Testi = REC_1..REC_6 in localization/dax.csv (tenerli uguali). Piper e i modelli joe/john (licenze in CREDITS.txt) stanno fuori dal repo.
Uso: python3 (con Piper in PIPER_DIR) tools/gen_rec_voices.py   poi: python3 tools/gen_envelopes.py"""
import subprocess, wave, os, numpy as np
VOCI = os.environ.get("PIPER_DIR", "piper")
PY = VOCI + "/venv/bin/python"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio", "voices")
REC = [  # (n, voce, testo, length_scale, disturbo)
 (1, "john", "Day seven. Two days ago we broke through the rock.", 0.95, 0.010),
 (2, "john", "A gas came out. Headaches, then visions.", 0.98, 0.012),
 (3, "john", "Then spiders crawled from the hole. Small, and fast.", 0.95, 0.035),
 (4, "joe", "They bite. One of us has changed.", 1.0, 0.035),
 (5, "joe", "Do not come down here.", 0.95, 0.018),
 (6, "joe", "Seal the gallery. Get out.", 0.85, 0.020),
]
def sintetizza(voce, testo, ls, path):
    m = f"{VOCI}/modelli/en_US-{voce}-medium.onnx"
    subprocess.run([PY, "-m", "piper", "-m", m, "-f", path, "--length-scale", str(ls), "--noise-scale", "0.75"],
                   input=testo.encode(), check=True, capture_output=True)
def leggi(path):
    with wave.open(path) as w:
        sr = w.getframerate(); d = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
    return sr, d
def nastro(sr, x, rumore, seed):
    rng = np.random.default_rng(seed)
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / sr)
    X[(f < 300) | (f > 3400)] *= 0.12
    x = np.fft.irfft(X, len(x))
    x = np.tanh(2.2 * x) / np.tanh(2.2)
    t = np.arange(len(x)) / sr
    idx = np.clip(np.cumsum(1 + 0.004 * np.sin(2 * np.pi * 0.7 * t)), 0, len(x) - 1)
    x = np.interp(idx, np.arange(len(x)), x)
    y = x + rng.normal(0, rumore, len(x)) + 0.004 * np.sin(2 * np.pi * 50 * t) + (rng.random(len(x)) < 0.0004) * rng.normal(0, 0.15, len(x))
    pad = np.zeros(int(0.12 * sr)); y = np.concatenate([pad, y, pad])
    return y / np.max(np.abs(y)) * 0.9
tot = 0.0
for n, voce, testo, ls, rum in REC:
    tmp = f"/tmp/_rec{n}.wav"; sintetizza(voce, testo, ls, tmp)
    sr, d = leggi(tmp); os.remove(tmp)
    y = nastro(sr, d, rum, n)
    with wave.open(os.path.join(OUT, f"rec_{n}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((y * 32767).astype(np.int16).tobytes())
    tot += len(y) / sr
    print("rec", n, voce, round(len(y) / sr, 2), "s")
print("totale", round(tot, 2), "s (limite 19,4 s di audio: +0,1 s a riga)")
