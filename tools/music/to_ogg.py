"""Converte i WAV generati da synth.py in OGG Vorbis con il mixdown di Blender. Uso:
blender --background --python tools/music/to_ogg.py -- <cartella_wav> <cartella_ogg>"""
import bpy, sys, os, wave
argv = sys.argv[sys.argv.index("--") + 1:]
src, dst = argv[0], argv[1]
br = int(argv[2]) if len(argv) > 2 else 80      # bitrate kbps (opzionale)
os.makedirs(dst, exist_ok=True)
for fn in sorted(os.listdir(src)):
    if not fn.endswith(".wav"):
        continue
    p = os.path.join(src, fn)
    with wave.open(p) as w:
        secs = w.getnframes() / w.getframerate()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = 240
    sc.sequence_editor_create()
    sc.sequence_editor.sequences.new_sound("s", p, 1, 1) if hasattr(sc.sequence_editor, "sequences") else sc.sequence_editor.strips.new_sound("s", p, 1, 1)
    sc.frame_start = 1
    sc.frame_end = int(secs * 240) + 1
    out = os.path.join(dst, fn[:-4] + ".ogg")
    bpy.ops.sound.mixdown(filepath=out, check_existing=False, container='OGG', codec='VORBIS', format='S16', bitrate=br, split_channels=False)
    print("OGG", out, os.path.getsize(out))
