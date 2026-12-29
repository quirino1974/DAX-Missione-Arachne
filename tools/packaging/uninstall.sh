#!/bin/sh
# DAX: Missione Arachne - rimuove solo quello che ha messo install.sh. I salvataggi restano.
set -eu
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
APP=dax-missione-arachne
DEST="$DATA/$APP"
rm -f "$DATA/applications/$APP.desktop" "$DATA/icons/hicolor/512x512/apps/$APP.png"
for f in "$APP.x86_64" LEGGIMI.txt LICENSE.txt CREDITS.txt THIRD-PARTY-LICENSES.txt uninstall.sh; do
	rm -f "$DEST/$f"
done
rmdir "$DEST" 2>/dev/null || true
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$DATA/applications" >/dev/null 2>&1 || true
echo "DAX: Missione Arachne rimosso. Salvataggi conservati in $DATA/godot/app_userdata/Dax"
