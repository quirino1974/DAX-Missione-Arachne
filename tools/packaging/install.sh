#!/bin/sh
# DAX: Missione Arachne - installazione per il solo utente corrente (nessun sudo).
set -eu
SRC=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
DATA="${XDG_DATA_HOME:-$HOME/.local/share}"
APP=dax-missione-arachne
DEST="$DATA/$APP"
MENU="$DATA/applications/$APP.desktop"
ICON="$DATA/icons/hicolor/512x512/apps/$APP.png"
mkdir -p "$DEST" "$DATA/applications" "$DATA/icons/hicolor/512x512/apps"
for f in "$APP.x86_64" LEGGIMI.txt LICENSE.txt CREDITS.txt THIRD-PARTY-LICENSES.txt uninstall.sh; do
	cp -f "$SRC/$f" "$DEST/$f"
done
chmod 755 "$DEST/$APP.x86_64" "$DEST/uninstall.sh"
cp -f "$SRC/icon.png" "$ICON"
cat > "$MENU" <<EOT
[Desktop Entry]
Type=Application
Name=DAX: Missione Arachne
Comment=Gioco di prova senza supporto - www.mdsc.it
Exec="$DEST/$APP.x86_64"
Icon=$ICON
Terminal=false
Categories=Game;
EOT
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$DATA/applications" >/dev/null 2>&1 || true
echo "Installato in $DEST"
echo "Avvio: menu delle applicazioni, voce DAX: Missione Arachne"
echo "Rimozione: sh \"$DEST/uninstall.sh\""
