#!/bin/bash
# Pista D: un comando rigenera ed esporta tutto.  uso: tools/blender/pista_d/build.sh [props|tex|deploy|all]
# props -> assets/models/pista_d/*.glb (512 per i piccoli, 1024 per tavolo/banco/catena); tex -> assets/tex/pista_d/*.jpg; deploy -> assets/props/*.gltf (hot swap)
cd "$(dirname "$0")/../../.."
B="${BLENDER:-blender}"
W=${1:-all}
if [ $W = props ] || [ $W = all ]; then
  "$B" -b --python tools/blender/pista_d/props_d.py -- prop=Stool,Bucket_Metal,Bucket_Wooden_1,Rope_1,Torch_Metal,Pouch_Large,Pickaxe_Bronze,Shelf_Simple,Bag size=512 samples=16
  "$B" -b --python tools/blender/pista_d/props_d.py -- prop=Table_Large,Workbench size=1024 samples=24
  "$B" -b --python tools/blender/pista_d/props_d.py -- prop=Chain_Coil size=512 samples=16 ratio=0.6
fi
if [ $W = tex ] || [ $W = all ]; then
  "$B" -b --python tools/blender/pista_d/textures_d.py -- tex=all
fi
if [ $W = deploy ] || [ $W = all ]; then
  "$B" -b --python tools/blender/pista_d/deploy_props.py --
fi
