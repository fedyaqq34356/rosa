#!/bin/sh
dir=$1 marks=$2
base=https://github.com/fedyaqq34356/rosa/releases/download/rosa-4.1
command -v curl >/dev/null || exit 0
mkdir -p "$dir" || exit 0
exec 9>"$dir/.lock"
flock -n 9 || exit 0
list=$(curl -fsSL --connect-timeout 15 --max-time 40 "$base/reels.txt") || exit 0
printf '%s\n' "$list" | while read -r id sum file; do
    case "$id$file" in ''|*[!a-z0-9.-]*) continue ;; esac
    case "$id" in chair|blind) continue ;; seat) old=chair ;; spot) old=blind ;; *) old=$id ;; esac
    [ -e "$marks/$old" ] && continue
    [ "${#sum}" = 64 ] || continue
    [ -e "$marks/stop" ] && break
    [ -e "$marks/$id" ] || [ -s "$dir/$id.mp4" ] && continue
    curl -fsSL -C - --connect-timeout 15 --speed-limit 2000 --speed-time 60 -o "$dir/$id.part" "$base/$file" || {
        [ $? = 22 ] && rm -f "$dir/$id.part"
        continue
    }
    if [ "$(sha256sum "$dir/$id.part" | cut -d' ' -f1)" = "$sum" ]; then
        mv -f "$dir/$id.part" "$dir/$id.mp4" && echo new
    else
        rm -f "$dir/$id.part"
    fi
done
