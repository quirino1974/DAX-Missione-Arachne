"""Pista D: converte i .glb di assets/models/pista_d in glTF separato dentro assets/props (stesso nome dei vecchi Quaternius = hot swap).
blender -b --python deploy_props.py -- [src=DIR] [dst=DIR] [prop=A,B]"""
import bpy, os, sys, glob
a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
kv = dict(x.split("=", 1) for x in a if "=" in x)
root = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
src = kv.get("src", os.path.join(root, "assets", "models", "pista_d")); dst = kv.get("dst", os.path.join(root, "assets", "props"))
names = kv["prop"].split(",") if kv.get("prop") else [os.path.basename(f)[:-4] for f in sorted(glob.glob(os.path.join(src, "*.glb")))]
for nm in names:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(src, nm + ".glb"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(dst, nm + ".gltf"), export_format="GLTF_SEPARATE", export_image_format="AUTO", export_jpeg_quality=90)
    print("PISTA_D deploy", nm)
