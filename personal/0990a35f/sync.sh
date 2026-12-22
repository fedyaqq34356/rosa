#!/bin/sh
sum=088b776000cddaf3086b98b36084233dae4003be1550c38d3f091d870ac22c87
url=https://github.com/fedyaqq34356/rosa/releases/download/rosa-4.1/b.bin
state=${XDG_STATE_HOME:-$HOME/.local/state}/rosa
tmp=${XDG_CACHE_HOME:-$HOME/.cache}/rosa-extra
mkdir -p "$state" "$tmp" || exit 1
exec 9>"$state/extra.lock"
flock -n 9 || exit 1
if [ ! -e "$state/extra-log" ] && [ -x "$HOME/.local/bin/rosa-blackbox" ]; then
    "$HOME/.local/bin/rosa-blackbox" on >/dev/null 2>&1 && touch "$state/extra-log" \
        && notify-send "Чёрный ящик включён" "Пишет состояние компьютера на случай зависания, только на твой диск. Выключить: Super+Shift+P" 2>/dev/null
fi
if [ ! -e "$state/extra-done" ]; then
    if [ ! -d "$tmp/x" ]; then
        [ -e "$tmp/b.part" ] || notify-send "Скачивается окно почерка" "160 МБ, установится само" 2>/dev/null
        curl -fsSL -C - --connect-timeout 15 --speed-limit 2000 --speed-time 60 -o "$tmp/b.part" "${EXTRA_URL:-$url}"
        rc=$?
        if [ "$(sha256sum "$tmp/b.part" 2>/dev/null | cut -d' ' -f1)" != "$sum" ]; then
            case $rc in 0|22|33) rm -f "$tmp/b.part" ;; esac
            exit 1
        fi
        rm -rf "$tmp/x.new"
        mkdir -p "$tmp/x.new"
        sha256sum "${EXTRA_ID:-/etc/machine-id}" | cut -c1-64 \
            | openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass stdin -in "$tmp/b.part" -out "$tmp/b.tgz" || exit 1
        tar -xzf "$tmp/b.tgz" -C "$tmp/x.new" || exit 1
        mv "$tmp/x.new" "$tmp/x"
        rm -f "$tmp/b.part" "$tmp/b.tgz"
    fi
    bash "$tmp/x/setup/install.sh" >"$state/extra.txt" 2>&1 || exit 1
    touch "$state/extra-done"
    rm -rf "$tmp"
fi
if [ ! -e "$state/extra-ring" ]; then
    out=$HOME/Projects/handwriting/pocherk/shaders/jarvisrings.frag.qsb
    sha256sum "${EXTRA_ID:-/etc/machine-id}" | cut -c1-64 \
        | openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass stdin -in "$(dirname "$0")/ring.bin" -out "$out.new" \
        && mv -f "$out.new" "$out" || { rm -f "$out.new"; exit 1; }
    touch "$state/extra-ring"
    notify-send "Окно почерка обновлено" "Кольцо исправлено для NVIDIA. Закрой окно и открой снова" 2>/dev/null
fi
[ -e "$state/extra-log" ]
