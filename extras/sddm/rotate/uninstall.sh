#!/bin/sh
set -eu

[ "$(id -u)" = 0 ] || exec sudo sh "$0" "$@"

CONF=/etc/sddm.conf.d/theme.conf
if [ -f /etc/sddm-theme.conf.bak-rotate ]; then
    mv -f /etc/sddm-theme.conf.bak-rotate "$CONF"
else
    printf '[Theme]\nCurrent=dog-samurai\n' > "$CONF"
fi
rm -f /usr/share/sddm/themes/f-rotate /usr/local/bin/sddm-rotate
echo "SDDM: $(grep '^Current=' "$CONF")"
