"""Pipistrello a bassa definizione per lo sciame (riga 426.23): parte da tools/blender/src/bat.glb (modello proprio di bat.py), unisce corpo e ali in una sola mesh
(trasformazioni applicate, ali aperte) e la semplifica con Decimate fino a poche centinaia di triangoli, cosi' se ne possono disegnare centinaia con un MultiMesh.
Le ali vanno lungo +/-X: il battito e' fatto nello shader (spostamento in Y proporzionale a |x|). Esporta bat_lo.glb. blender --background --python tools/blender/bat_lo.py"""
import bpy, os
BASE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "creatures"))
SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "src", "bat.glb")      # sorgente (bat.py): il gioco non la carica
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
tri0 = sum(len(p.vertices) - 2 for p in o.data.polygons)
m = o.modifiers.new("dec", 'DECIMATE'); m.ratio = 0.35
bpy.ops.object.modifier_apply(modifier="dec")
tri1 = sum(len(p.vertices) - 2 for p in o.data.polygons)
print("BATLO tri", tri0, "->", tri1, "dim", tuple(round(x, 3) for x in o.dimensions))
for ob in bpy.data.objects: ob.select_set(ob is o)
bpy.ops.export_scene.gltf(filepath=os.path.join(BASE, "bat_lo.glb"), export_format='GLB', use_selection=True, export_apply=True)
