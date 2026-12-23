#!/bin/sh
dir=${1:?} marks=${2:?}
base=${3:-https://github.com/fedyaqq34356/rosa/releases/download/rosa-teasers}
command -v curl >/dev/null || exit 0
mkdir -p "$dir" "$marks" || exit 0
exec 9>"$dir/.lock"
flock -n 9 || exit 0
list=$(curl -fsSL --connect-timeout 15 --max-time 40 "$base/teasers.txt") || exit 0
list=$(printf '%s\n' "$list" | tr -d '\r')
if printf '%s\n' "$list" | grep -qx end; then
    rm -f "${dir:?}"/*.mp4 "${dir:?}"/*.part
    echo ok
    exit 0
fi
sum_of() { sha256sum "$1" | cut -d' ' -f1; }
printf '%s\n' "$list" | while read -r id sum file rest; do
    case "$id$file" in *[!A-Za-z0-9._-]*) continue ;; esac
    case "$id" in ''|.*|-*) continue ;; esac
    [ -n "$file" ] && [ "${#sum}" = 64 ] || continue
    film="${dir:?}/$id.mp4" part="${dir:?}/$id.part"
    if [ -e "$marks/$id" ]; then rm -f "$film" "$part"; continue; fi
    if [ ! -s "$film" ] || [ "$(sum_of "$film")" != "$sum" ]; then
        curl -fsSL -C - --connect-timeout 15 --speed-limit 2000 --speed-time 60 -o "$part" "$base/$file"
        code=$?
        if [ "$code" = 22 ]; then rm -f "$part"; continue; fi
        [ "$code" = 0 ] || break
        if [ "$(sum_of "$part")" != "$sum" ]; then rm -f "$part"; continue; fi
        mv -f "$part" "$film" || break
    fi
    echo "ready $id"
    break
done
echo ok
