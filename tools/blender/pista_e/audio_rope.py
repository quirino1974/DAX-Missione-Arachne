"""Suoni e texture della fune dell'ascensore, generati in codice (nessuna licenza esterna). Eseguire con blender -b --python (serve numpy)."""
import numpy as np, wave, os, bpy
A = os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/audio/pista_e")
M = os.path.join(os.environ.get("DAX_ROOT", os.getcwd()), "assets/models/pista_e")
SR = 22050
rng = np.random.default_rng(7)

def save(name, x):
    x = np.clip(x, -1, 1)
    with wave.open(os.path.join(A, name), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32000).astype("<i2").tobytes())

def lp(x, k):
    y = np.zeros_like(x); a = 0.0
    for i in range(len(x)):
        a += k * (x[i] - a); y[i] = a
    return y

def noise(n):
    return rng.standard_normal(n)

# ---- ciclo di marcia 4 s senza giunture: motore elettrico (50 Hz e armoniche), ingranaggi, rumore delle guide
n = SR * 4
t = np.arange(n) / SR
motor = 0.35 * np.sin(2 * np.pi * 50 * t) + 0.22 * np.sin(2 * np.pi * 100 * t + 0.4) + 0.12 * np.sin(2 * np.pi * 150 * t) + 0.08 * np.sin(2 * np.pi * 200 * t)
gear = 0.05 * np.sin(2 * np.pi * 412 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.5 * t)) + 0.035 * np.sin(2 * np.pi * 824 * t)
rumble = lp(noise(n), 0.04) * 1.6
rails = lp(noise(n), 0.3) * 0.12 * (0.6 + 0.4 * np.sin(2 * np.pi * 2.0 * t))
# giunti delle guide: colpetto ogni 0.5 s (sincronizzato col ciclo)
tick = np.zeros(n)
for k in range(8):
    i0 = int(k * 0.5 * SR)
    L = 1800
    seg = np.exp(-np.arange(L) / 260.0) * (np.sin(2 * np.pi * 95 * np.arange(L) / SR) * 0.5 + 0.3 * noise(L) * np.exp(-np.arange(L) / 120.0))
    tick[i0:i0 + L] += seg[: n - i0] * 0.55
x = motor + gear + rumble + rails + tick
x = x / np.abs(x).max() * 0.8
# chiusura senza scatto: dissolvenza incrociata di 0.1 s tra fine e inizio
f = int(0.1 * SR)
w_ = np.linspace(0, 1, f)
x[:f] = x[:f] * w_ + x[-f:] * (1 - w_)
x = x[:-f]
save("elevator_loop.wav", x)

# ---- avvio: relè, sgancio del freno (clang metallico), motore che sale
def env(L, d):
    return np.exp(-np.arange(L) / d)
n = int(1.6 * SR)
x = np.zeros(n)
L = int(0.25 * SR)
x[:L] += lp(noise(L), 0.5) * env(L, 700) * 0.7                      # relè
i0 = int(0.35 * SR); L = int(0.6 * SR)
tt = np.arange(L) / SR
x[i0:i0 + L] += (np.sin(2 * np.pi * 310 * tt) + 0.6 * np.sin(2 * np.pi * 477 * tt) + 0.4 * np.sin(2 * np.pi * 861 * tt)) * env(L, 3000) * 0.55   # clang del freno
i0 = int(0.7 * SR); L = n - i0
tt = np.arange(L) / SR
x[i0:] += np.sin(2 * np.pi * (20 + 30 * tt / tt[-1]) * tt) * np.linspace(0, 0.5, L) + lp(noise(L), 0.05) * np.linspace(0, 0.9, L)
save("elevator_start.wav", x / np.abs(x).max() * 0.85)

# ---- arresto: freno che si chiude, colpo sordo sull'ammortizzatore, assestamento della cabina
n = int(1.8 * SR)
x = np.zeros(n)
L = int(0.5 * SR); tt = np.arange(L) / SR
x[:L] += lp(noise(L), 0.08) * np.linspace(0.7, 0, L) + np.sin(2 * np.pi * 45 * tt) * np.linspace(0.4, 0, L)   # motore che cala
i0 = int(0.45 * SR); L = int(0.9 * SR); tt = np.arange(L) / SR
x[i0:i0 + L] += (np.sin(2 * np.pi * 70 * tt) * env(L, 2600) * 0.9 + lp(noise(L), 0.2) * env(L, 700) * 0.7)
i0 = int(0.55 * SR); L = int(0.8 * SR); tt = np.arange(L) / SR
x[i0:i0 + L] += (np.sin(2 * np.pi * 255 * tt) + 0.5 * np.sin(2 * np.pi * 612 * tt)) * env(L, 2000) * 0.35  # tintinnio della struttura
save("elevator_stop.wav", x / np.abs(x).max() * 0.9)

# ---- cigolio della fune/puleggia (dura 1.2 s, intermittente)
n = int(1.2 * SR); tt = np.arange(n) / SR
f = 480 + 120 * np.sin(2 * np.pi * 2.3 * tt) + 60 * tt
ph = 2 * np.pi * np.cumsum(f) / SR
x = (np.sign(np.sin(ph)) * 0.25 + np.sin(ph) * 0.5) * np.sin(np.pi * tt / tt[-1]) ** 2
x = lp(x + 0.15 * noise(n) * np.sin(np.pi * tt / tt[-1]) ** 2, 0.35)
save("elevator_creak.wav", x / np.abs(x).max() * 0.6)

# ---- texture fune: 6 trefoli elicoidali, albedo, normale (256x256, piastrellabile)
S = 256
u = np.arange(S)[:, None] / S         # attorno (colonne = u)
v = np.arange(S)[None, :] / S         # lungo
uu = np.tile(np.arange(S) / S, (S, 1))            # [riga=v, col=u]
vv = np.tile((np.arange(S) / S)[:, None], (1, S))
ph = (uu * 6.0 + vv * 3.0) % 1.0                    # 6 trefoli, 3 giri nel tile
h = np.sin(np.pi * ph) ** 0.6
h += 0.12 * rng.standard_normal((S, S))
gy, gx = np.gradient(h)
nx, ny = -gx * 6.0, -gy * 6.0
nz = np.ones_like(h)
l = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
nrm = np.stack([nx / l * 0.5 + 0.5, ny / l * 0.5 + 0.5, nz / l * 0.5 + 0.5, np.ones_like(h)], -1)
grease = 0.06 + 0.07 * h + 0.025 * rng.random((S, S))
alb = np.stack([grease * 1.15, grease, grease * 0.8, np.ones_like(h)], -1)
def png(name, a, cs):
    im = bpy.data.images.new(name, S, S, alpha=True)
    im.colorspace_settings.name = cs
    im.pixels.foreach_set(np.flipud(a).astype(np.float32).reshape(-1))
    im.filepath_raw = os.path.join(M, name)
    im.file_format = "PNG"
    im.save()
png("rope_albedo.png", alb, "sRGB")
png("rope_normal.png", nrm, "Non-Color")
print("DAXOK")
