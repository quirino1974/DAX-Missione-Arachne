#!/bin/bash
# Rigenera tutti i cadaveri (alta + MEDIA _lo) con i parametri usati nel gioco. Uso: corpse_batch.sh [cartella di uscita] [id ...]
# Senza id li rifa' tutti. I bozzoli si rifanno con corpse_cocoon_af.py.
cd "$(dirname "$0")/../.."
O=${1:-assets/models/bodies}; shift
L="${BLENDER:-blender}"
ONLY=" $* "
gen() { # id KIND POSE SEED PACK VAR
  [ "$ONLY" != "  " ] && [[ "$ONLY" != *" $1 "* ]] && return
  local pk=(); [ "$5" != "-" ] && pk=(PACK=$5)
  "$L" -b -P tools/blender/corpse.py -- $O/cad_$1.glb KIND=$2 POSE=$3 SEED=$4 "${pk[@]}" VAR=$6 SZ=512 DET=1.0 2>&1 | grep -aE "Error|Traceback|line [0-9]|^BRACCIO|^QUOTA" | sed "s/^/$1 /"
  "$L" -b -P tools/blender/corpse.py -- $O/cad_$1_lo.glb KIND=$2 POSE=$3 SEED=$4 "${pk[@]}" VAR=$6 SZ=256 DET=0.6 2>&1 | grep -aE "Error|Traceback|line [0-9]" | sed "s/^/$1 lo /"
}
gen sovietico_prono    uni  prone_a   1  -  a
gen operaio_gas        ovr  supine_b  2  -  a
gen capoturno_parete   ovr  sit_wall  3  -  a
gen scienziato_fianco  coat side      4  -  a
gen smirnov            coat supine_a  5  -  a
gen spedizione_prono   exp  prone_b   0  1  a
gen spedizione_supino  exp  supine_a  0  0  b
gen spedizione_seduto  exp  sit_wall2 0  1  a
gen spedizione_fianco  exp  side      0  0  a
gen spedizione_teso    exp  prone_a   0  1  b
gen operaio_seduto     ovr  sit_wall2 14 -  a
gen operaio_prono      ovr  prone_a   15 -  b
gen sovietico_seduto   uni  sit_wall2 16 -  b
gen sovietico_fianco   uni  side      17 -  a
gen scienziato_seduto  coat sit_wall2 18 -  a
gen scienziato_prono   coat prone_b   3  1  b
gen scienziato_supino  coat supine_b  5  0  b
gen scienziato_parete  coat sit_wall  8  1  b
gen operaio_fianco     ovr  side      6  0  a
gen sovietico_supino   uni  supine_a  4  0  b
gen operaio_tavola     ovr  sit_table 2  0  a
gen sovietico_tavola   uni  sit_table 3  0  b
gen scienziato_tavola  coat sit_table 4  0  a
gen operaio_sgabello   ovr  sit_stool 9  0  a
gen capo_seduto        exp  sit_wall  11 1  a
gen spedizione_parete  exp  sit_wall  7  1  b
gen infetto_prono      inf  prone_b   3  -  a
gen infetto_supino     inf  supine_a  3  -  b
gen infetto_fianco     inf  side      3  -  a
# Personale della base in tuta di contenimento biologico gialla (pose naturali: a terra o seduti, braccia lungo il corpo o in grembo)
gen tuta_seduto        haz  sit_wall2 21 1  a
gen tuta_prono         haz  prone_b   22 1  b
gen tuta_fianco        haz  side      23 0  a
gen tuta_supino        haz  supine_a  24 0  b
echo FATTO
