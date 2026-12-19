#!/bin/sh

DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
STATE="$DIR/mic-boost.state"
PIDF="$DIR/mic-boost.pid"
TARGET_FILE="$DIR/mic-lock.target"
PERSIST_FILE="$HOME/.local/state/hypr/mic-level"
TEMPLATE="$(dirname "$(readlink -f "$0")")/mic-boost-chain.conf"
CHAIN="$DIR/mic-boost-chain.run.conf"
NODE=mic_boost
RAW_FALLBACK="${MIC_BOOST_LEVEL:-400}"

level() {
    l=$(cat "$PERSIST_FILE" 2>/dev/null)
    case "$l" in ''|*[!0-9]*) l=100 ;; esac
    echo "$l"
}

note() {
    notify-send -a mic-boost -t 1500 -i "$1" "Микрофон" "$2"
}

pick_source() {
    s=$(pactl get-default-source 2>/dev/null)
    case "$s" in ''|"$NODE"|*.monitor)
        s=$(pactl list short sources | awk -v n="$NODE" '$2 != n && $2 !~ /\.monitor$/ {print $2; exit}') ;;
    esac
    echo "$s"
}

card_of() {
    pactl list sources | awk -v n="$1" '
        /^[ \t]*Name:/ { cur = ($2 == n) }
        cur && /alsa.card =/ { gsub(/"/, "", $3); print $3; exit }'
}

mixer_ctl() {
    for c in Mic Capture; do
        amixer -c "$1" sget "$c" >/dev/null 2>&1 && { echo "$c"; return; }
    done
}

if [ -f "$STATE" ]; then
    read -r hw lvl src card ctl < "$STATE"
    [ "$hw" = - ] && hw=
    [ "$card" = - ] && card=
    [ "$ctl" = - ] && ctl=
    rm -f "$STATE"
    [ -f "$PIDF" ] && kill "$(cat "$PIDF")" 2>/dev/null
    rm -f "$PIDF"
    case "$lvl" in ''|*[!0-9]*) lvl=$(level) ;; esac
    printf '%s' "$lvl" > "$TARGET_FILE"
    printf '%s' "$lvl" > "$PERSIST_FILE"
    [ -n "$hw" ] && [ -n "$card" ] && [ -n "$ctl" ] && amixer -q -c "$card" sset "$ctl" "$hw" 2>/dev/null
    [ -n "$src" ] && [ "$src" != "$NODE" ] && pactl set-default-source "$src"
    [ -n "$src" ] && pactl set-source-volume "$src" "${lvl}%" 2>/dev/null
    pactl set-source-volume @DEFAULT_SOURCE@ "${lvl}%"
    note audio-input-microphone "Обычный режим · ${lvl}%"
    exit 0
fi

src="${MIC_BOOST_SOURCE:-$(pick_source)}"
[ -n "$src" ] || { note audio-input-microphone-muted "Микрофон не найден"; exit 1; }
RAW="$src"
card=$(card_of "$src")
ctl=""
hw=""
if [ -n "$card" ]; then
    ctl=$(mixer_ctl "$card")
    [ -n "$ctl" ] && hw=$(amixer -c "$card" sget "$ctl" 2>/dev/null | sed -n 's/.*Capture \([0-9][0-9]*\) \[.*/\1/p' | head -1)
fi
printf '%s %s %s %s %s' "${hw:--}" "$(level)" "$src" "${card:--}" "${ctl:--}" > "$STATE"

esc=$(printf '%s' "$src" | sed 's/[|&\\]/\\&/g')
sed "s|@SRC@|$esc|" "$TEMPLATE" > "$CHAIN"
setsid -f sh -c 'echo $$ > "$1"; exec pipewire -c "$2"' _ "$PIDF" "$CHAIN" >/dev/null 2>&1
i=0
until pactl list short sources | grep -q "	$NODE	"; do
    i=$((i + 1))
    [ "$i" -gt 30 ] && break
    sleep 0.1
done

if pactl list short sources | grep -q "	$NODE	"; then
    printf '100' > "$TARGET_FILE"
    pactl set-source-mute "$RAW" 0
    pactl set-source-volume "$RAW" 100%
    pactl set-default-source "$NODE"
    pactl set-source-volume "$NODE" 100%
    note audio-input-microphone-high "BOOST · максимум"
else
    [ -f "$PIDF" ] && kill "$(cat "$PIDF")" 2>/dev/null
    rm -f "$PIDF"
    [ -n "$card" ] && [ -n "$ctl" ] && amixer -q -c "$card" sset "$ctl" 100% unmute 2>/dev/null
    printf '%s' "$RAW_FALLBACK" > "$TARGET_FILE"
    pactl set-source-mute @DEFAULT_SOURCE@ 0
    pactl set-source-volume @DEFAULT_SOURCE@ "${RAW_FALLBACK}%"
    note audio-input-microphone-high "BOOST · ${RAW_FALLBACK}% (нет swh-plugins)"
fi
