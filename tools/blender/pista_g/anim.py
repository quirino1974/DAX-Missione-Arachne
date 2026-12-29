"""PISTA G - clip riusabili (stesso rig per tutti): idle_calm, talk_calm, talk_urgent, talk_grave.
Bocca (jaw, mouthc_*) NON animata qui: il lip-sync e' guidato dal codice (rec_person.gd) a tempo sul testo.
Rotazioni espresse in assi MONDO nella posa di riposo, convertite nello spazio locale dell'osso."""
import bpy, math
import numpy as np
from mathutils import Vector, Quaternion, Matrix

PI = math.pi
FPS = 12
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def S(t, L, k, ph=0.0):
    return math.sin(2 * PI * k * t / L + ph)


def pulse(t, t0, dur):
    if t < t0 or t > t0 + dur: return 0.0
    return math.sin(PI * (t - t0) / dur) ** 2


def hold(t, keys):
    """keys [(t, v)] interpolazione morbida tra i valori (per sguardi)."""
    if t <= keys[0][0]: return keys[0][1]
    for (a, va), (b, vb) in zip(keys, keys[1:]):
        if a <= t <= b:
            u = (t - a) / max(b - a, 1e-6); u = u * u * (3 - 2 * u); return va + (vb - va) * u
    return keys[-1][1]


class Pose:
    def __init__(self): self.q = {}; self.loc = {}
    def rot(self, bone, axis, ang):
        q = Quaternion(axis, ang); self.q[bone] = q @ self.q.get(bone, Quaternion())
    def mv(self, bone, v): self.loc[bone] = self.loc.get(bone, Vector()) + Vector(v)


FINGERS = ["idx", "mid", "rng", "pnk"]


def fingers(P, side, curl, spread=0.0, thumb=0.2):
    """curl: rad per falange (curva verso il basso, asse mondo X positivo); spread: apertura laterale."""
    for i, f in enumerate(FINGERS):
        for s in (1, 2, 3):
            c = curl * (0.8 + 0.2 * s) * (1.0 + 0.1 * i)
            P.rot(f"{f}_{s}_{side}", X, c)
        P.rot(f"{f}_1_{side}", Z, spread * (i - 1.5) * (1 if side == "L" else -1) * 0.5)
    for s in (1, 2, 3):
        P.rot(f"thm_{s}_{side}", X, thumb * 0.5)
    P.rot(f"thm_1_{side}", Z, (0.25 - spread * 0.5) * (1 if side == "L" else -1))


def make_clips(ao, who):
    arm = ao.data
    rest = {b.name: b.matrix_local.to_3x3().to_quaternion() for b in arm.bones}
    bones = list(arm.bones.keys())
    skip = {"root", "jaw", "mouthc_L", "mouthc_R"}
    ao.rotation_mode = "XYZ"
    for pb in ao.pose.bones: pb.rotation_mode = "QUATERNION"
    ao.animation_data_create()

    def clip(name, L, fn, blinks, gaze):
        act = bpy.data.actions.new(name); act.use_fake_user = True
        ao.animation_data.action = act
        n = int(L * FPS)
        for f in range(n + 1):
            t = (f % n) / FPS
            P = Pose(); fn(P, t, L)
            # palpebre e sguardo
            bl = 0.0
            for b0 in blinks:
                bl = max(bl, pulse(t, b0, 0.26))
            lidopen = P.__dict__.get("lidopen", 0.0)
            gy, gp = gaze(t)
            for sg in ("L", "R"):
                P.rot("lid_" + sg, X, -0.52 - P.extra_open + bl * 1.22 - 0.0)
                P.rot("eye_" + sg, Z, gy); P.rot("eye_" + sg, X, gp)
            for bn in bones:
                if bn in skip: continue
                pb = ao.pose.bones[bn]
                q = P.q.get(bn, Quaternion())
                Bq = rest[bn]
                ql = Bq.inverted() @ q @ Bq
                pb.rotation_quaternion = ql
                pb.keyframe_insert("rotation_quaternion", frame=f + 1)
                if bn in P.loc:
                    v = Bq.inverted() @ P.loc[bn]
                    pb.location = v; pb.keyframe_insert("location", frame=f + 1)
                elif bn.startswith("brow_"):
                    pb.location = (0, 0, 0); pb.keyframe_insert("location", frame=f + 1)
        act.frame_range = (1, n + 1)

    def lowbody(P, t, L, breath_k, amp=1.0, sway=1.0):
        P.extra_open = 0.0
        b = S(t, L, breath_k)
        P.rot("chest", X, 0.014 * amp * b); P.rot("spine", X, 0.006 * amp * b)
        for sg, s in (("L", -1), ("R", 1)):
            P.rot("clav_" + sg, Y, s * 0.02 * amp * b)
        P.rot("spine", Z, 0.010 * sway * S(t, L, 1, 0.5)); P.rot("spine", Y, 0.008 * sway * S(t, L, 1))
        P.rot("neck", Z, 0.02 * sway * S(t, L, 1, 1.0))

    def settle_hands(P, t, L, curl=0.12, lift=0.0):
        for sg in ("L", "R"):
            fingers(P, sg, curl)
            P.rot("hand_" + sg, X, 0.02 * S(t, L, 1, 0.3))

    # ---------------- idle_calm (8 s)
    def idle(P, t, L):
        lowbody(P, t, L, 2)
        P.rot("head", Z, 0.05 * S(t, L, 1) + 0.025 * S(t, L, 3, 1)); P.rot("head", X, 0.025 * S(t, L, 1, 2) + 0.01)
        P.rot("head", Y, 0.015 * S(t, L, 2))
        P.mv("brow_L", (0, 0, 0.0006 * S(t, L, 1))); P.mv("brow_R", (0, 0, 0.0006 * S(t, L, 1, 0.4)))
        settle_hands(P, t, L)
        P.rot("forearm_L", X, 0.01 * S(t, L, 2)); P.rot("forearm_R", X, 0.01 * S(t, L, 2, 1))
    clip("idle_calm", 8.0, idle, [1.3, 4.4, 6.6],
         lambda t: (0.04 * hold(t, [(0, 0), (2.5, 0), (3.0, 1), (5.5, 1), (6.0, -0.5), (8.0, 0)]), 0.02 * S(t, 8, 1)))

    # ---------------- talk_calm (8 s): annuisce, gesto mano destra, guarda gli appunti
    def talk(P, t, L):
        lowbody(P, t, L, 2, 1.2)
        nod = sum(pulse(t, a, 0.45) for a in (0.8, 2.3, 3.9, 5.5, 6.9))
        P.rot("head", X, 0.07 * nod + 0.03 * S(t, L, 2) + 0.02 - 0.12 * pulse(t, 4.6, 1.4))
        P.rot("head", Z, 0.07 * S(t, L, 1, 0.2) + 0.03 * S(t, L, 3)); P.rot("head", Y, 0.02 * S(t, L, 1, 2))
        P.rot("neck", X, 0.02 * nod)
        em = max(pulse(t, 2.2, 0.5), pulse(t, 5.4, 0.5))
        P.mv("brow_L", (0, 0, 0.0035 * em)); P.mv("brow_R", (0, 0, 0.0035 * em))
        g = pulse(t, 1.6, 2.6)      # gesto: avambraccio destro si alza, mano si apre
        P.rot("forearm_R", X, -0.55 * g - 0.12 * pulse(t, 5.0, 1.6)); P.rot("upperarm_R", X, -0.18 * g)
        P.rot("hand_R", X, 0.25 * g - 0.1 * g * S(t, L, 3)); P.rot("hand_R", Z, 0.2 * g * S(t, L, 2))
        P.rot("forearm_L", X, -0.20 * pulse(t, 5.2, 1.8)); P.rot("upperarm_L", X, -0.06 * pulse(t, 5.2, 1.8))
        settle_hands(P, t, L, 0.12 - 0.10 * g * 0)
        if g > 0.05: fingers(P, "R", -0.10 * g, 0.5 * g, 0.0)
        P.rot("lid_L", X, 0.0)
    clip("talk_calm", 8.0, talk, [1.1, 3.6, 4.4, 7.0],
         lambda t: (hold(t, [(0, 0.0), (4.0, 0.0), (4.6, 0.05), (6.0, 0.05), (6.3, 0.0), (8, 0)]) * 1.0,
                    0.30 * pulse(t, 4.5, 1.6) + 0.02 * S(t, 8, 2)))

    # ---------------- talk_urgent (6 s): in avanti, occhi sgranati, sguardi dietro la spalla, tremore
    def urgent(P, t, L):
        lowbody(P, t, L, 6, 2.4, 0.6)
        P.extra_open = 0.22
        lean = 0.10 + 0.04 * S(t, L, 2)
        P.rot("spine", X, lean); P.rot("chest", X, 0.05); P.rot("neck", X, 0.10)
        P.rot("head", X, 0.03 + 0.04 * S(t, L, 3) - 0.05)
        look = pulse(t, 1.6, 0.8) - pulse(t, 3.9, 0.7)
        P.rot("head", Z, 0.22 * look + 0.03 * S(t, L, 4)); P.rot("head", Y, -0.05 * look)
        for sg in ("L", "R"):
            P.rot("clav_" + sg, Y, (-1 if sg == "L" else 1) * 0.10)
        tr = 0.012 * S(t, L, 4) + 0.007 * S(t, L, 6, 1)
        gl = 0.55 + 0.15 * S(t, L, 2)
        P.rot("forearm_L", X, -gl * 0.8 + tr); P.rot("forearm_R", X, -gl * 0.9 - tr)
        P.rot("upperarm_L", X, -0.25); P.rot("upperarm_R", X, -0.28)
        P.rot("upperarm_L", Z, 0.12 * S(t, L, 2)); P.rot("upperarm_R", Z, -0.12 * S(t, L, 2, 1))
        for sg in ("L", "R"):
            fingers(P, sg, -0.05, 0.7, 0.0)
            P.rot("hand_" + sg, X, 0.2 + 0.1 * S(t, L, 3))
        P.mv("brow_L", (0, 0, 0.007 + 0.002 * S(t, L, 2))); P.mv("brow_R", (0, 0, 0.007 + 0.002 * S(t, L, 2, 1)))
        P.rot("brow_L", Y, 0.20); P.rot("brow_R", Y, -0.20)
    clip("talk_urgent", 6.0, urgent, [2.6, 5.1],
         lambda t: (0.45 * (pulse(t, 1.6, 0.8) - pulse(t, 3.9, 0.7)) + 0.03 * S(t, 6, 4), -0.04 + 0.03 * S(t, 6, 3)))

    # ---------------- talk_grave (8 s): testa bassa, lento, mani giunte
    def grave(P, t, L):
        lowbody(P, t, L, 2, 0.9, 0.5)
        P.extra_open = -0.12
        P.rot("spine", X, 0.05); P.rot("neck", X, 0.08)
        P.rot("head", X, 0.10 + 0.04 * S(t, L, 1) - 0.12 * pulse(t, 3.6, 1.8))
        P.rot("head", Z, 0.03 * S(t, L, 1, 1) + 0.04 * hold(t, [(0, 0), (3, 0), (4, 1), (6, 1), (7, 0)]))
        P.mv("brow_L", (0, 0, 0.003)); P.mv("brow_R", (0, 0, 0.003))
        P.rot("brow_L", Y, 0.18); P.rot("brow_R", Y, -0.18)
        for sg, s in (("L", -1), ("R", 1)):
            P.rot("upperarm_" + sg, X, -0.05); P.rot("forearm_" + sg, X, -0.10)
            P.rot("upperarm_" + sg, Z, s * -0.0)
            P.rot("hand_" + sg, Z, s * 0.35)
            fingers(P, sg, 0.35, 0.0, 0.3)
    clip("talk_grave", 8.0, grave, [2.0, 5.2],
         lambda t: (0.0, 0.28 * hold(t, [(0, 0.3), (3, 0.3), (3.5, 1.0), (5.5, 1.0), (6.0, 0.2), (8, 0.3)])))
    # lascia una clip attiva come default
    ao.animation_data.action = bpy.data.actions["idle_calm"]
    bpy.context.scene.frame_start = 1; bpy.context.scene.frame_end = 97
