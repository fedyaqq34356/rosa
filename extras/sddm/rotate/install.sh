#!/bin/sh
set -eu

SRC=$(cd "$(dirname "$0")" && pwd)
CACHE=${CACHE:-$HOME/.local/share/f-sddm/qylock}
REPO=Darkkal44/qylock
THEMES="pixel-munchlax pixel-rainyroom pixel-sakura pixel-waterfall enfield sword forest field nothing windows_7 ninja_gaiden clockwork nier-automata minecraft wuwa"

if [ "$(id -u)" != 0 ]; then
    if [ ! -f "$CACHE/wuwa/Main.qml" ]; then
        echo "downloading themes from $REPO"
        tmp=$(mktemp -d)
        trap 'rm -rf "$tmp"' EXIT
        re=$(echo $THEMES | tr ' ' '|')
        curl -sfL "https://api.github.com/repos/$REPO/git/trees/main?recursive=1" \
            | jq -r '.tree[] | select(.type=="blob") | .path' \
            | grep -E "^themes/($re)/" > "$tmp/want"
        cd "$tmp"
        while IFS= read -r p; do
            printf '%s\t%s\n' "$p" "$(printf %s "$p" | jq -sRr @uri | sed 's|%2F|/|g')"
        done < want | xargs -P 16 -d '\n' -n 1 sh -c '
            p=${1%%	*}; u=${1#*	}
            mkdir -p "$(dirname "$p")"
            curl -sfL --retry 3 -o "$p" "https://raw.githubusercontent.com/'"$REPO"'/main/$u" || echo "FAIL $p"
        ' _
        mkdir -p "$CACHE"
        for t in themes/*; do
            n=$(basename "$t")
            if [ "$n" = clockwork ]; then
                for v in "$t"/*/; do
                    v=$(basename "$v")
                    rm -rf "$CACHE/clockwork-$v"
                    cp -r "$t/$v" "$CACHE/clockwork-$v"
                    sed -i "s/^Name=.*/Name=clockwork-$v/" "$CACHE/clockwork-$v/metadata.desktop"
                done
            else
                rm -rf "$CACHE/$n"
                cp -r "$t" "$CACHE/$n"
            fi
        done
        curl -sfL -o "$CACHE/dog-samurai-preview.jpg" \
            "https://raw.githubusercontent.com/$REPO/main/themes/dog-samurai/preview.jpg" || true
        cd "$SRC"
    fi
    exec sudo CACHE="$CACHE" sh "$0" "$@"
fi

USR=${SUDO_USER:?run as your own user, the script asks for sudo itself}
HOMEDIR=$(getent passwd "$USR" | cut -d: -f6)
DEST=/usr/share/sddm/themes

for d in "$CACHE"/*/; do
    n=$(basename "$d")
    [ -f "$d/metadata.desktop" ] || continue
    rm -rf "${DEST:?}/$n"
    cp -r "$d" "$DEST/$n"
    chmod -R a+rX,go-w "$DEST/$n"
    echo "theme: $n"
done
if [ -d "$DEST/dog-samurai" ] && [ -f "$CACHE/dog-samurai-preview.jpg" ]; then
    install -m 644 "$CACHE/dog-samurai-preview.jpg" "$DEST/dog-samurai/preview.jpg"
fi

mkdir -p /var/lib/f-sddm
chown "$USR": /var/lib/f-sddm
chmod 755 /var/lib/f-sddm
rm -rf "$DEST/f-rotate"
ln -sfn /var/lib/f-sddm/current "$DEST/f-rotate"

install -m 755 "$SRC/sddm-rotate" /usr/local/bin/sddm-rotate
su "$USR" -c "HOME='$HOMEDIR' /usr/local/bin/sddm-rotate apply"
[ -e /var/lib/f-sddm/current ] || ln -sfn "$DEST/dog-samurai" /var/lib/f-sddm/current
chown -h "$USR": /var/lib/f-sddm/current

CONF=/etc/sddm.conf.d/theme.conf
[ -f "$CONF" ] && cp -f "$CONF" /etc/sddm-theme.conf.bak-rotate
printf '[Theme]\nCurrent=f-rotate\n' > "$CONF"
echo "SDDM: f-rotate -> $(readlink /var/lib/f-sddm/current)"
