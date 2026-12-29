#!/usr/bin/env python3
"""Rigenera scripts/ui/voice_env.gd dagli WAV in assets/audio/voices (vedi l'intestazione del file generato)."""
import wave, struct, glob, math, os, ctypes
out = ["# GENERATO da tools/gen_envelopes.py: inviluppo (RMS per finestra di 50 ms, 0..1) dei clip di voce, per far pulsare la lampada di Lenin.",
       "# I WAV importati sono compressi (QOA) e non si leggono a campioni a runtime: l'inviluppo si calcola qui dai file originali.",
       "extends RefCounted", "", "const WIN := 0.05", "const DATA := {"]
def read_ogg(path):      # I clip rv_lenin_* e rv_msg_robot_3 sono OGG (libsndfile di sistema, come in gen_robot_voices.py)
    lib = ctypes.CDLL("libsndfile.so.1")
    class Info(ctypes.Structure): _fields_ = [("frames", ctypes.c_int64), ("samplerate", ctypes.c_int), ("channels", ctypes.c_int), ("format", ctypes.c_int), ("sections", ctypes.c_int), ("seekable", ctypes.c_int)]
    lib.sf_open.restype = ctypes.c_void_p; lib.sf_open.argtypes = [ctypes.c_char_p, ctypes.c_int, ctypes.POINTER(Info)]
    lib.sf_read_short.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_short), ctypes.c_int64]; lib.sf_close.argtypes = [ctypes.c_void_p]
    info = Info(); h = lib.sf_open(path.encode(), 0x10, ctypes.byref(info))
    buf = (ctypes.c_short * info.frames)(); lib.sf_read_short(h, buf, info.frames); lib.sf_close(h)
    return list(buf), info.samplerate
files = [f for f in sorted(glob.glob('assets/audio/voices/*.wav')) if not os.path.basename(f).startswith('hero_')] + sorted(glob.glob('assets/audio/voices/rv_lenin_*.ogg')) + ['assets/audio/voices/rv_msg_robot_3.ogg']
for f in files:
    if f.endswith('.ogg'): s, sr = read_ogg(f); n = len(s)
    else: w = wave.open(f); n = w.getnframes(); sr = w.getframerate(); s = struct.unpack('<%dh' % n, w.readframes(n))
    step = int(sr * 0.05); r = []
    for i in range(0, n, step):
        seg = s[i:i + step]; r.append(math.sqrt(sum(x * x for x in seg) / len(seg)))
    pk = max(r) or 1
    out.append('\t"%s": [%s],' % (os.path.basename(f)[:-4], ",".join("%.2f" % (x / pk) for x in r)))
out.append("}")
open('scripts/ui/voice_env.gd', 'w').write("\n".join(out) + "\n")
