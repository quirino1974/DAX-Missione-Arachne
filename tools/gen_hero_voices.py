#!/usr/bin/env python3
"""Battute dell'eroe (dev FO): assets/audio/voices/hero_line_<id>.wav, hero_dd1/dd2/flame.wav con Piper offline, voce en_US-john-medium (la stessa di hero_dd1/dd2) per tutte.
Testi = GameState.HERO_LINES (letti da game_state.gd). Uso: python3 (con Piper in PIPER_DIR) tools/gen_hero_voices.py [nome ...]"""
import os, re, subprocess, sys, wave
import numpy as np
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
VOCI = os.environ.get("PIPER_DIR", "piper")
src = open(os.path.join(ROOT, "scripts/autoload/game_state.gd")).read()
block = src.split("const HERO_LINES := {", 1)[1].split("\n}", 1)[0]
lines = [("hero_line_%s" % k, t) for k, t in re.findall(r'"(\w+)": "([^"]*)"', block)]
# battute di raccolta (pickup.gd, riprodotte da lenin_voice.gd): testo = il messaggio a schermo
lines += [("hero_dd1", "Good. Now we can go big game hunting."), ("hero_dd2", "More of the good stuff."),
          ("hero_flame", "Who said spiders on the grill aren't good?")]
only = sys.argv[1:]      # senza argomenti rigenera tutto; altrimenti solo i file indicati (nomi senza .wav)
for name, text in lines:
    if only and name not in only:
        continue
    path = os.path.join(ROOT, "assets/audio/voices", name + ".wav")
    subprocess.run([VOCI + "/venv/bin/python", "-m", "piper", "-m", VOCI + "/modelli/en_US-john-medium.onnx", "-f", path,
                    "--length-scale", "0.98", "--noise-scale", "0.7"], input=text.encode(), check=True, capture_output=True)
    with wave.open(path) as w:
        sr = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
    x = x * (10 ** (-20 / 20) / np.sqrt((x ** 2).mean()))      # RMS -20 dBFS come le altre voci
    pk = np.abs(x).max()
    if pk > 0.95:
        x *= 0.95 / pk
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(sr); w.writeframes((x * 32767).astype(np.int16).tobytes())
    print(name, round(len(x) / sr, 2), "s")
