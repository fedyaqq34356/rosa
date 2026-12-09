#!/bin/sh
set -eu

[ "$(id -u)" = 0 ] || exec sudo sh "$0" "$@"

SRC=$(cd "$(dirname "$0")" && pwd)
DEST=/usr/share/sddm/themes/island

rm -rf "$DEST"
mkdir -p "$DEST/shaders"
cp "$SRC/Main.qml" "$SRC/Digit.qml" "$SRC/metadata.desktop" "$SRC/theme.conf" "$DEST/"
[ -f "$SRC/preview.jpg" ] && cp "$SRC/preview.jpg" "$DEST/"
cp "$SRC/shaders/scene.frag.qsb" "$DEST/shaders/"
chmod -R a+rX,go-w "$DEST"
echo "theme: island -> $DEST"

install -m 755 "$SRC/../rotate/sddm-rotate" /usr/local/bin/sddm-rotate
USR=${SUDO_USER:-}
if [ -n "$USR" ]; then
    HOMEDIR=$(getent passwd "$USR" | cut -d: -f6)
    CONF="$HOMEDIR/.config/f-sddm/login.json"
    if [ -f "$CONF" ] && ! jq -e '.pool | index("island")' "$CONF" >/dev/null; then
        su "$USR" -c "jq '.pool = [\"island\"] + .pool' '$CONF' > '$CONF.tmp' && mv -f '$CONF.tmp' '$CONF'"
        echo "island added to rotation"
    fi
fi
echo "sddm-rotate updated"
