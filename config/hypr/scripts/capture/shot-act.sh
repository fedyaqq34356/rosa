#!/usr/bin/env bash
set -uo pipefail
ACT="${1:-}"
FILE="${2:-}"
NOTIFY="$HOME/.config/hypr/scripts/notify/dbus-notify.sh"
[ -s "$FILE" ] || exit 1

have() { command -v "$1" >/dev/null 2>&1; }
say() {
    local kind="$1" text="$2"
    qs -c f ipc call island "$kind" "$text" >/dev/null 2>&1 \
        || bash "$NOTIFY" "Screenshot" "$text" -t 2500 -a screenshot -r 9993 >/dev/null 2>&1
}

case "$ACT" in
    ocr)
        have tesseract || { say fail "pacman -S tesseract"; exit 1; }
        TMP=$(mktemp -t ocr-XXXXXX.png)
        trap 'rm -f "$TMP"' EXIT
        if have magick; then
            magick "$FILE" -colorspace Gray -resize 300% -sharpen 0x1 "$TMP" 2>/dev/null \
                || command cp -f "$FILE" "$TMP"
        else
            command cp -f "$FILE" "$TMP"
        fi
        TEXT=$(tesseract "$TMP" - -l "${OCR_LANG:-rus+eng}" 2>/dev/null \
               | sed -e 's/[[:space:]]*$//' -e '/./,$!d')
        if [ -z "$TEXT" ]; then
            say fail "Текста не нашлось"
            exit 1
        fi
        printf '%s' "$TEXT" | wl-copy
        say done "$(printf '%s' "$TEXT" | tr '\n' ' ' | head -c 60)"
        ;;
    pretty)
        have magick || { say fail "pacman -S imagemagick"; exit 1; }
        OUT="${FILE%.png}-pretty.png"
        WALL=$(cat "$HOME/.config/hypr/current-wallpaper" 2>/dev/null)
        read -r W H < <(magick identify -format '%w %h' "$FILE" 2>/dev/null)
        [ -n "${W:-}" ] || exit 1
        M=$(( W > H ? W : H ))
        PAD=$(( M / 12 )); [ "$PAD" -lt 48 ] && PAD=48
        R=$(( M / 80 )); [ "$R" -lt 10 ] && R=10
        SH=$(( PAD / 4 )); [ "$SH" -gt 24 ] && SH=24
        BW=$(( W + 2 * PAD )); BH=$(( H + 2 * PAD ))
        if [ -f "$WALL" ]; then
            BG=( "$WALL" -resize "${BW}x${BH}^" -gravity center -extent "${BW}x${BH}"
                 -resize 8% -blur 0x3 -resize "${BW}x${BH}!" -modulate 92,110 )
        else
            BG=( -size "${BW}x${BH}" gradient:'#2b2f3a-#14161c' )
        fi
        magick "${BG[@]}" \
            \( "$FILE" -alpha set \
               \( +clone -alpha transparent -fill white \
                  -draw "roundrectangle 0,0 $((W-1)),$((H-1)) $R,$R" \) \
               -compose DstIn -composite \
               \( +clone -background black -shadow 60x${SH}+0+$(( SH / 2 )) \) \
               +swap -background none -compose over -layers merge +repage \) \
            -gravity center -compose over -composite \
            "$OUT" 2>/dev/null || { say fail "Не получилось"; exit 1; }
        have exiftool && exiftool -overwrite_original -all= "$OUT" >/dev/null 2>&1
        wl-copy --type image/png < "$OUT"
        [ "$(qs -c f ipc call island shot "$OUT" 2>/dev/null)" = ok ] || say done "Красивый снимок в буфере"
        ;;
    lens)
        PAGE=$("$HOME/.config/hypr/scripts/capture/lens-page.sh" "$FILE") || exit 1
        setsid -f chromium --app="file://$PAGE" >/dev/null 2>&1
        ;;
    hide)
        have tesseract || { say fail "pacman -S tesseract"; exit 1; }
        RU=0; case "${LANG:-}" in ru*) RU=1 ;; esac
        OUT="${FILE%.png}-clean.png"
        N=$(python3 "$HOME/.config/hypr/scripts/capture/redact.py" "$FILE" "$OUT" 2>/dev/null) \
            || { ((RU)) && say fail "Не получилось прочитать снимок" || say fail "Could not read the shot"; exit 1; }
        if [ "$N" = 0 ]; then
            ((RU)) && say done "Личного не нашёл, глянь сам" || say done "Nothing personal found, look yourself"
            exit 0
        fi
        wl-copy --type image/png < "$OUT"
        [ "$(qs -c f ipc call island shot "$OUT" 2>/dev/null)" = ok ] \
            || { ((RU)) && say done "Закрыто мест: $N, снимок в буфере" || say done "Hidden: $N, the shot is copied"; }
        ;;
    crop|blur)
        have satty || { say fail "pacman -S satty"; exit 1; }
        TOOL=$ACT; [ "$ACT" = blur ] && TOOL=blur
        satty --filename "$FILE" --output-filename "$FILE" --initial-tool "$TOOL" \
              --early-exit --copy-command wl-copy \
              --actions-on-enter save-to-clipboard,save-to-file,exit >/dev/null 2>&1
        [ -s "$FILE" ] && qs -c f ipc call island shot "$FILE" >/dev/null 2>&1
        ;;
    *)
        echo "usage: shot-act.sh <ocr|pretty|lens|crop|blur|hide> <png>" >&2
        exit 2
        ;;
esac
