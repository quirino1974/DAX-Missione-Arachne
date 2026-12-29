#!/bin/sh
# Costruisce i pacchetti Windows e Linux da due eseguibili gia' esportati.
# Uso: sh build.sh CARTELLA_REPO CARTELLA_EXPORT CARTELLA_SETUP CARTELLA_NSIS
# CARTELLA_EXPORT contiene dax-missione-arachne.x86_64 e DAX-Missione-Arachne.exe; CARTELLA_NSIS e' la radice estratta dai .deb.
set -eu
REPO=$1; EXP=$2; SETUP=$3; NSIS=$4
P="$REPO/tools/packaging"
W=$(mktemp -d "$EXP/pkg.XXXXXX")
mkdir -p "$W/linux/dax-missione-arachne" "$W/win" "$SETUP/linux" "$SETUP/windows"
mkdir -p "$W/tmp"

L="$W/linux/dax-missione-arachne"
cp "$EXP/dax-missione-arachne.x86_64" "$P/install.sh" "$P/uninstall.sh" "$L/"
cp "$P/LEGGIMI_linux.txt" "$L/LEGGIMI.txt"
cp "$REPO/LICENSE" "$L/LICENSE.txt"
cp "$REPO/CREDITS.txt" "$REPO/THIRD-PARTY-LICENSES.txt" "$L/"
cp "$REPO/assets/icon/icon_512.png" "$L/icon.png"
chmod 755 "$L"/*.sh "$L/dax-missione-arachne.x86_64"
(cd "$L" && sha256sum dax-missione-arachne.x86_64 install.sh uninstall.sh LEGGIMI.txt LICENSE.txt CREDITS.txt THIRD-PARTY-LICENSES.txt icon.png > SHA256.txt)
tar -C "$W/linux" --owner=0 --group=0 -czf "$SETUP/linux/DAX-Missione-Arachne-linux-x86_64.tar.gz" dax-missione-arachne
cp "$L/LEGGIMI.txt" "$L/LICENSE.txt" "$SETUP/linux/"
(cd "$SETUP/linux" && sha256sum DAX-Missione-Arachne-linux-x86_64.tar.gz > SHA256.txt)

S="$W/win"
cp "$EXP/DAX-Missione-Arachne.exe" "$S/"
# Windows: fine riga CRLF, il Blocco note li legge
sed 's/$/\r/' "$P/LEGGIMI_windows.txt" > "$S/LEGGIMI.txt"
sed 's/$/\r/' "$REPO/LICENSE" > "$S/LICENSE.txt"
sed 's/$/\r/' "$REPO/CREDITS.txt" > "$S/CREDITS.txt"
sed 's/$/\r/' "$REPO/THIRD-PARTY-LICENSES.txt" > "$S/THIRD-PARTY-LICENSES.txt"
# icona .ico con dentro il PNG 192x192
python3 -I -c 'import struct,sys
d=open(sys.argv[1],"rb").read()
open(sys.argv[2],"wb").write(struct.pack("<HHHBBBBHHII",0,1,1,192,192,0,0,1,32,len(d),22)+d)' "$REPO/assets/icon/icon_192.png" "$S/icon.ico"
# makensis mette in /tmp file temporanei grandi (ignora TMPDIR): con /tmp pieno va in Bus error. Se c'e' bwrap, /tmp diventa una cartella su disco.
BW=""
command -v bwrap >/dev/null 2>&1 && BW="bwrap --dev-bind / / --bind $W/tmp /tmp"
NSISDIR="$NSIS/usr/share/nsis" $BW "$NSIS/usr/bin/makensis" -V2 -INPUTCHARSET UTF8 "-DSRC=$S" "-DOUTFILE=$SETUP/windows/DAX-Missione-Arachne-setup.exe" "$P/installer.nsi"
cp "$S/LEGGIMI.txt" "$S/LICENSE.txt" "$SETUP/windows/"
(cd "$SETUP/windows" && sha256sum DAX-Missione-Arachne-setup.exe > SHA256.txt)
echo "Cartella di lavoro: $W"
