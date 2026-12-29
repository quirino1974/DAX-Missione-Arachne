#!/usr/bin/env python3
"""Generates assets/audio/voices/rv_*.ogg: voices of Moschito, Rex and the Lenin Drone (voice 178) with Piper offline.
Voices (licences in CREDITS.txt): Moschito = en_US-kristin-medium (public domain), Rex = en_US-john-medium (public domain),
Lenin Drone = en_US-joe-medium (CC0, same metallic effect as lenin_01..08). Piper is an offline tool, NOT part of the game.
The texts are read from localization/dax.csv (key -> text, speaker prefix removed). No ffmpeg/sox on this PC: effects with numpy,
OGG Vorbis written through the system libsndfile (ctypes). Also writes scripts/ui/robot_voice_keys.gd.
Second part: messages with numbers are composed from short clips (rv_<key>_<i>.ogg + rv_n_00..99.ogg, kristin),
mixed narration/Moschito messages voice only Moschito's part, MSG_SW_DROID_* = Lenin Drone (joe), MSG_COMPANY_1 = john with a radio effect.
Existing clips are NOT regenerated: use --force KEY[,KEY] to redo a key.
Russian lines (MSG_ROBOT_RU*) = ru_RU-dmitri-medium (dataset CC0), same metallic effect as the English Lenin Drone; the Russian text is
written here with numbers and dates in words (the subtitle in dax.csv keeps the digits).
Usage: python3 (with Piper in PIPER_DIR) tools/gen_robot_voices.py [--only KEY] [--force KEY[,KEY...]]"""
import subprocess, wave, os, sys, csv, re, ctypes, zlib, numpy as np
VOCI = os.environ.get("PIPER_DIR", "piper")
PY = VOCI + "/venv/bin/python"
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "audio", "voices")
SAY = {  # spoken forms of things the TTS would read badly
    "1870": "eighteen seventy", "Zogred-2": "Zogred two", "MDSC": "M D S C", "DogBot Series 999": "DogBot series nine nine nine",
    "ROVENGA 0023050": "Rovenga zero zero two three zero five zero", "01042": "zero one zero four two", "FlyBot 1200": "FlyBot twelve hundred",
    "30 s of fire, then 30 s": "thirty seconds of fire, then thirty seconds", "60 seconds": "sixty seconds", "60 s": "sixty seconds", "30 s": "thirty seconds",
    "(or V)": "or V", "(shock hazard)": ", shock hazard,", "«LENIN»": "Lenin", "DATA CENTER": "Data Center", "TRACE": "trace", "ATTACK": "attack",
    "ENGLISH v2.1": "English version two point one", "LENIN DRONE 01042": "Lenin Drone zero one zero four two",
    "LIFE FORM DETECTED": "Life form detected", "-": ", ", "...": ".", "\n": " ", "\"": "",
}
# messages with %d: key -> (who, [text | index of the %d]); each text is a clip rv_<key>_<i>, each number a clip rv_n_NN (0..99)
COMPOSITE = {
    "MSG_DRONE_OFF_WAIT": ("moschito", ["Weapon recharging. Ready in", 0, "seconds."]),
    "MSG_DRONE_CONTACT": ("moschito", ["Contact:", 0, "life signs ahead, nearest", 1, "meters."]),
    "MSG_DRONE_UNKNOWN": ("moschito", ["Unknown presence,", 0, "meters, moving."]),
}
# spoken text different from the subtitle (long text shortened / narration turned into the robot's own words)
OVERRIDE = {
    "MSG_DRONE_COMMS": ("moschito", "Radio room. An experimental Russian unit is parked inside, and the breaker panel is tripped. Its plate reads Rovenga and Lenin Drone: one robot, two names. Throw the main lever on the west wall to wake it."),
    "MSG_ROBOT_RU": ("lenin_ru", "Я блок «Ровенга» ноль ноль два три ноль пять ноль, на базе меня зовут «Ленин-дрон» ноль один ноль четыре два. "
                     "Активирован двадцать восьмого октября тысяча девятьсот девяностого года. Готов к службе."),
    "MSG_ROBOT_RU_AGAIN": ("lenin_ru", "Не понимаю. Язык не загружен."),
    "MSG_SW_DROID_ON": ("lenin", "Lamp on."), "MSG_SW_DROID_OFF": ("lenin", "Going to standby."),
}
def keys_for(rows):
    ks = {}
    for k, t in rows:
        if k in COMPOSITE: continue
        if k in OVERRIDE: ks[k] = OVERRIDE[k]; continue
        if "%" in t: continue
        if k == "MSG_COMPANY_1": ks[k] = ("company", t.split("):", 1)[1].strip()); continue
        if "Moschito:" in t and not t.startswith("Moschito:") and k.startswith("MSG_LANG_"):      # narration + Moschito: only Moschito speaks
            ks[k] = ("moschito", t.split("Moschito:", 1)[1].strip()); continue
        if t.startswith("Moschito:"):      # any message the drone says (MSG_DRONE_*, MSG_MOSCHITO_*, MSG_SEALHINT_*...)
            ks[k] = ("moschito", t.split(":", 1)[1].strip())
        elif k == "MSG_DRONE_PROG_DONE": ks[k] = ("moschito", t)
        elif k.startswith(("MSG_DOG_", "MSG_REX_")) and t.startswith("Rex (DogBot"):
            ks[k] = ("rex", t.split("):", 1)[1].strip() if "):" in t else t)
        elif k in ("MSG_ROBOT_3", "LENIN_REPORT", "LENIN_STOP"):
            ks[k] = ("lenin", re.sub(r'^LENIN DRONE 01042: "|"$', "", t))
    return ks
VOICE = {"moschito": ("kristin", 0.92, 0.55), "rex": ("john", 0.90, 0.6), "lenin": ("joe", 1.12, 0.4), "company": ("john", 0.95, 0.55),
         "lenin_ru": ("dmitri", 1.12, 0.4)}  # model, length-scale, noise-scale
LANG = {"lenin_ru": "ru_RU"}      # every other voice is en_US
def spoken(t):
    for a, b in SAY.items(): t = t.replace(a, b)
    return re.sub(r"\s+", " ", t).replace(" ,", ",").strip()
def synth(who, text, path):
    m, ls, ns = VOICE[who]
    subprocess.run([PY, "-m", "piper", "-m", f"{VOCI}/modelli/{LANG.get(who, 'en_US')}-{m}-medium.onnx", "-f", path, "--length-scale", str(ls), "--noise-scale", str(ns)],
                   input=text.encode(), check=True, capture_output=True)
def bandpass(x, sr, lo, hi, floor):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / sr); X[(f < lo) | (f > hi)] *= floor
    return np.fft.irfft(X, len(x))
def fx(who, x, sr, seed, padlen=0.15):
    t = np.arange(len(x)) / sr; rng = np.random.default_rng(seed)
    if who in ("lenin", "lenin_ru"):      # same chain as lenin_01..08 (strumenti/voci/genera_lenin_drone.py)
        x = x * (0.55 + 0.45 * np.sin(2 * np.pi * 55 * t)); x = bandpass(x, sr, 250, 3800, 0.1)
        x = np.round(x * 28) / 28; x = np.tanh(2 * x) + rng.normal(0, 0.006, len(x)) + 0.004 * np.sin(2 * np.pi * 50 * t)
    elif who == "moschito":  # small flying drone: thin radio channel, light 140 Hz ring modulation, faint hiss
        x = x * (0.8 + 0.2 * np.sin(2 * np.pi * 140 * t)); x = bandpass(x, sr, 350, 4200, 0.15)
        x = np.tanh(1.6 * x) + rng.normal(0, 0.004, len(x))
    elif who == "company":   # human voice over a weak long-distance radio: narrow band, crackle, soft clipping, no ring modulation
        x = bandpass(x, sr, 400, 3000, 0.08); x = np.tanh(2.0 * x) + rng.normal(0, 0.012, len(x)) * (1 + 3 * (rng.random(len(x)) > 0.998))
    else:                    # Rex, heavy combat dog: low metallic ring modulation, coarser bits
        x = x * (0.65 + 0.35 * np.sin(2 * np.pi * 85 * t)); x = bandpass(x, sr, 180, 3500, 0.12)
        x = np.round(x * 40) / 40; x = np.tanh(2.2 * x) + rng.normal(0, 0.005, len(x))
    pad = np.zeros(int(padlen * sr)); x = np.concatenate([pad, x, pad])
    rms = np.sqrt((x ** 2).mean()); x = x * (10 ** (-20 / 20) / rms)      # RMS -20 dBFS, like lenin_*.wav (-19.9..-23.4)
    pk = np.abs(x).max()
    return x * (0.9 / pk) if pk > 0.9 else x
def write_ogg(path, x, sr):
    lib = ctypes.CDLL("libsndfile.so.1")
    class Info(ctypes.Structure): _fields_ = [("frames", ctypes.c_int64), ("samplerate", ctypes.c_int), ("channels", ctypes.c_int), ("format", ctypes.c_int), ("sections", ctypes.c_int), ("seekable", ctypes.c_int)]
    lib.sf_open.restype = ctypes.c_void_p; lib.sf_open.argtypes = [ctypes.c_char_p, ctypes.c_int, ctypes.POINTER(Info)]
    lib.sf_write_float.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_float), ctypes.c_int64]
    lib.sf_command.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p, ctypes.c_int]
    info = Info(0, sr, 1, 0x200000 | 0x0060, 0, 0)
    h = lib.sf_open(path.encode(), 0x20, ctypes.byref(info))
    if not h: raise RuntimeError("sf_open failed " + path)
    q = ctypes.c_double(0.4); lib.sf_command(h, 0x1300, ctypes.byref(q), 8)      # SFC_SET_VBR_ENCODING_QUALITY
    a = np.ascontiguousarray(x, dtype=np.float32); lib.sf_write_float(h, a.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), len(a))
    lib.sf_close.argtypes = [ctypes.c_void_p]; lib.sf_close(h)
def render(who, text, name, seed, padlen=0.15):
    tmp = f"/tmp/_rv_{name}.wav"; synth(who, text if who in LANG else spoken(text), tmp)      # SAY is English only (and would break "Ленин-дрон")
    with wave.open(tmp) as w: sr = w.getframerate(); d = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768
    os.remove(tmp)
    if padlen < 0.1:      # short parts glued together: cut the silence Piper leaves before and after the words
        idx = np.nonzero(np.abs(d) > 0.02 * np.abs(d).max())[0]
        if len(idx): d = d[max(0, idx[0] - int(0.03 * sr)):idx[-1] + int(0.06 * sr)]
    y = fx(who, d, sr, seed, padlen); write_ogg(os.path.join(OUT, name + ".ogg"), y, sr)
    return len(y) / sr
NUMS = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
TENS = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
def num_words(n): return NUMS[n] if n < 20 else TENS[n // 10] + ("" if n % 10 == 0 else " " + NUMS[n % 10])
def main():
    rows = [(r[0], r[1]) for r in csv.reader(open(os.path.join(ROOT, "localization", "dax.csv"), encoding="utf-8"))][1:]
    ks = keys_for(rows); only = sys.argv[sys.argv.index("--only") + 1] if "--only" in sys.argv else None
    force = sys.argv[sys.argv.index("--force") + 1].split(",") if "--force" in sys.argv else []
    tot = 0.0; log = []
    for i, (k, (who, text)) in enumerate(sorted(ks.items())):
        name = "rv_" + k.lower()
        if (only and k != only) or (os.path.exists(os.path.join(OUT, name + ".ogg")) and k not in force): continue
        d = render(who, text, name, zlib.crc32(k.encode()))
        tot += d; log.append((k, who, VOICE[who][0], round(d, 1)))
        print(name + ".ogg", VOICE[who][0], round(d, 1), "s")
    for k, (who, parts) in COMPOSITE.items():
        for n, p in enumerate(parts):
            name = "rv_" + k.lower() + "_" + str(n)
            if isinstance(p, int) or (only and k != only) or (os.path.exists(os.path.join(OUT, name + ".ogg")) and k not in force): continue
            d = render(who, p, name, zlib.crc32(name.encode()), 0.04); tot += d; log.append((k + "#" + str(n), who, VOICE[who][0], round(d, 1))); print(name + ".ogg", round(d, 1), "s")
    for n in range(100):
        name = "rv_n_%02d" % n
        if only or (os.path.exists(os.path.join(OUT, name + ".ogg")) and "NUMS" not in force): continue
        for _try in range(8):      # Piper sometimes draws a stuttering word: draw again until the number is short
            d = render("moschito", num_words(n) + ".", name, n + 7000, 0.04)
            if d < 1.5: break
        tot += d; log.append(("NUM " + str(n), "moschito", "kristin", round(d, 2)))
    print("total", round(tot, 1), "s,", len(log), "new files")
    if not only:
        body = ["# GENERATED by tools/gen_robot_voices.py: message keys that have a voice clip assets/audio/voices/rv_<key lowercase>.ogg (voice 178).", "extends RefCounted", "", "const KEYS := ["]
        body += ['\t"%s",' % k for k in sorted(ks)] + ["]", "", "## messages with numbers: key -> parts, a String is the clip rv_<key lowercase>_<i>, an int is the index of the %d (clips rv_n_00..99)", "const PARTS := {"]
        body += ['\t"%s": %s,' % (k, str([p if isinstance(p, int) else k.lower() + "_" + str(n) for n, p in enumerate(v[1])]).replace("'", '"')) for k, v in COMPOSITE.items()] + ["}"]
        open(os.path.join(ROOT, "scripts", "ui", "robot_voice_keys.gd"), "w").write("\n".join(body) + "\n")
main()
