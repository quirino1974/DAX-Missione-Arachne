#!/bin/bash
# Esporta le tre persone (ALTA e MEDIA) in assets/models/pista_g. Un solo Blender alla volta.
B="${BLENDER:-blender}"
D=$(cd "$(dirname "$0")" && pwd)
OUT=$D/../../../assets/models/pista_g
for w in tech sci doc; do for q in alta media; do
  "$B" -b --python $D/person.py -- who=$w q=$q out=$OUT 2>&1 | grep -E "PISTA_G|Error|Traceback" 
done; done
nice -n 10 "$B" -b --python $D/set.py -- out=$OUT 2>&1 | grep -E "PISTA_G|Error|Traceback"
