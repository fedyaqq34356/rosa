#!/usr/bin/env bash

set -uo pipefail

MODE="${1:-region}"
OUTDIR="${SCREENSHOT_DIR:-$HOME/Pictures/Screenshots}"
SAVE=$(cat "${XDG_STATE_HOME:-$HOME/.local/state}/f/shot-save" 2>/dev/null || echo 1)
if [ "$SAVE" = 0 ]; then
    OUTDIR="${XDG_RUNTIME_DIR:-/tmp}/shots"
    mkdir -p "$OUTDIR" && chmod 700 "$OUTDIR"
    ls -1t "$OUTDIR"/*.png 2>/dev/null | tail -n +21 | xargs -r rm -f
fi
NOTIFY="$HOME/.config/hypr/scripts/notify/dbus-notify.sh"
FILE="$OUTDIR/$(date +%Y-%m-%d_%H-%M-%S).png"

mkdir -p "$OUTDIR"

notify() { bash "$NOTIFY" "$@" >/dev/null 2>&1; }

have() { command -v "$1" >/dev/null 2>&1; }

FREEZE_PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/screenshot-freeze.$$"
freeze() {
    have hyprpicker || return 0
    hyprpicker -r -z >/dev/null 2>&1 &
    echo $! > "$FREEZE_PIDFILE"
    sleep 0.12
}
unfreeze() {
    [ -s "$FREEZE_PIDFILE" ] && kill "$(cat "$FREEZE_PIDFILE")" 2>/dev/null
    rm -f "$FREEZE_PIDFILE"
}
OPAQUE_LIST=()
setopaque() {
    hyprctl dispatch "hl.dsp.window.set_prop({ window = 'address:$1', prop = 'opaque', value = '$2' })" >/dev/null 2>&1
}
solid() {
    local visible a
    visible=$(hyprctl -j monitors | jq -c '[.[].activeWorkspace.id, .[].specialWorkspace.id]')
    while read -r a; do
        [ -n "$a" ] || continue
        [ "$(hyprctl getprop "address:$a" opaque 2>/dev/null)" = true ] && continue
        setopaque "$a" 1
        OPAQUE_LIST+=("$a")
    done < <(hyprctl -j clients | jq -r --argjson ws "$visible" '
        .[] | select(.mapped and (.hidden | not) and (.workspace.id as $i | $ws | index($i))) | .address')
    [ ${#OPAQUE_LIST[@]} -gt 0 ] && sleep 0.05
}
unsolid() {
    local a
    for a in "${OPAQUE_LIST[@]}"; do setopaque "$a" unset; done
    OPAQUE_LIST=()
}
trap 'unfreeze; unsolid' EXIT

ACCENT=$(sed -n 's/^\$accent *= *rgb(\([0-9a-fA-F]\{6\}\)).*/\1/p' "$HOME/.config/hypr/config/colors.conf" 2>/dev/null | head -1)
[ -n "$ACCENT" ] || ACCENT=ffffff
SLURP_STYLE=(-d -b 00000055 -c "${ACCENT}ff" -s "${ACCENT}22" -w 2)

pick_region() {
    freeze
    slurp "${SLURP_STYLE[@]}"
}

pick_window() {
    local visible
    visible=$(hyprctl -j monitors | jq -c '[.[].activeWorkspace.id]')
    freeze
    hyprctl -j clients \
        | jq -r --argjson ws "$visible" '
            .[] | select(.mapped and (.hidden | not) and (.workspace.id as $i | $ws | index($i)))
                | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"' \
        | slurp "${SLURP_STYLE[@]}" -r
}

pick_output() {
    hyprctl -j monitors | jq -r '.[] | select(.focused) | "\(.x),\(.y) \(.width/.scale|floor)x\(.height/.scale|floor)"'
}

scrub_meta() {
    [ -s "$1" ] || return 0
    if have exiftool; then
        exiftool -overwrite_original -all= "$1" >/dev/null 2>&1 && return 0
    fi
    if have magick; then
        magick "$1" -strip "$1" >/dev/null 2>&1
    fi
}

scan_secrets() {
    have tesseract || return 0
    exec 9>"${XDG_RUNTIME_DIR:-/tmp}/shot-scan.lock"
    flock -w 90 9 || return 0
    text=$(OMP_THREAD_LIMIT=1 timeout 60 nice -n 19 ionice -c3 \
        tesseract "$1" - -l eng 2>/dev/null) || return 0
    hits=$(printf '%s' "$text" | grep -oiE \
        'sk-ant-[a-z0-9_-]{8,}|ghp_[A-Za-z0-9]{16,}|github_pat_[A-Za-z0-9_]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|AKIA[0-9A-Z]{16}|[0-9]{8,10}:AA[A-Za-z0-9_-]{30,}|BEGIN [A-Z ]*PRIVATE KEY|/home/[a-z0-9_-]+/' \
        | sort -u | head -4)
    [ -z "$hits" ] && return 0
    notify "Screenshot: check what it caught" \
        "$(printf '%s' "$hits" | tr '\n' ' ')" -u critical -t 6000 -a screenshot
}

finish() {
    if [ ! -s "$FILE" ]; then
        rm -f "$FILE"
        exit 1
    fi
    unsolid
    scrub_meta "$FILE"
    if [ "$(qs -c f ipc call island shot "$FILE" 2>/dev/null)" != ok ]; then
        notify "Screenshot" "$(basename "$FILE")" -i "$FILE" -t 2500 -a screenshot -r 9992
    fi
    wl-copy --type image/png < "$FILE"
    scan_secrets "$FILE" &
}

case "$MODE" in
    blur|region|edit|window|output|all) solid ;;
esac

case "$MODE" in
    blur)
        GEOM=$(pick_region) || exit 1
        [ -z "$GEOM" ] && exit 1
        unfreeze
        grim -g "$GEOM" "$FILE" || exit 1

        if ! have magick; then
            notify "Screenshot" "Blurring needs imagemagick" -t 3000
            finish
            exit 0
        fi

        BASE_X=${GEOM%%,*}
        REST=${GEOM#*,}
        BASE_Y=${REST%% *}

        while :; do
            freeze
            SUB=$(slurp "${SLURP_STYLE[@]}" 2>/dev/null) || { unfreeze; break; }
            unfreeze
            [ -z "$SUB" ] && break

            SX=${SUB%%,*}
            SR=${SUB#*,}
            SY=${SR%% *}
            SSIZE=${SUB##* }
            SW=${SSIZE%%x*}
            SH=${SSIZE##*x}

            RX=$((SX - BASE_X))
            RY=$((SY - BASE_Y))
            [ "$RX" -lt 0 ] && RX=0
            [ "$RY" -lt 0 ] && RY=0

            magick "$FILE" \
                \( +clone -crop "${SW}x${SH}+${RX}+${RY}" +repage \
                   -resize 6% -resize "${SW}x${SH}!" -blur 0x8 \) \
                -geometry "+${RX}+${RY}" -composite "$FILE" 2>/dev/null

            notify "Screenshot" "Region blurred — pick another or press Esc" \
                   -t 1800 -a screenshot -r 9993
        done

        finish
        ;;
    region|edit)
        GEOM=$(pick_region) || exit 1
        [ -z "$GEOM" ] && exit 1
        unfreeze
        grim -g "$GEOM" "$FILE" || exit 1
        unsolid
        if [ "$MODE" = edit ]; then
            if have satty; then
                satty --filename "$FILE" --output-filename "$FILE" --early-exit --copy-command wl-copy
            elif have swappy; then
                swappy -f "$FILE" -o "$FILE"
            else
                notify "Screenshot" "Editor missing: pacman -S satty" -t 3000
            fi
        fi
        finish
        ;;
    window)
        GEOM=$(pick_window) || exit 1
        [ -z "$GEOM" ] && exit 1
        unfreeze
        grim -g "$GEOM" "$FILE" || exit 1
        finish
        ;;
    output)
        GEOM=$(pick_output)
        [ -z "$GEOM" ] && exit 1
        grim -g "$GEOM" "$FILE" || exit 1
        finish
        ;;
    all)
        grim "$FILE" || exit 1
        finish
        ;;
    color)
        if have hyprpicker; then
            HEX=$(hyprpicker -a -f hex)
        else
            POINT=$(slurp -p -b 00000000) || exit 1
            [ -z "$POINT" ] && exit 1
            HEX=$(grim -g "$POINT" -t ppm - \
                  | magick - -format '#%[hex:p{0,0}]' info:)
            HEX=${HEX:0:7}
            [ -n "$HEX" ] && printf '%s' "$HEX" | wl-copy
        fi
        [ -z "$HEX" ] && exit 1
        SWATCH=$(mktemp -t swatch-XXXX.png)
        magick -size 96x96 "xc:$HEX" "$SWATCH" 2>/dev/null
        notify "Colour" "$HEX copied" -i "$SWATCH" -t 3000 -a screenshot
        (sleep 6; rm -f "$SWATCH") >/dev/null 2>&1 &
        ;;
    lens)
        SLURP_STYLE=(-d -b 000000aa -c "${ACCENT}ff" -s "${ACCENT}33" -w 3)

        GEOM=$(pick_region) || {
            notify "Lens" "No region selected" -t 2000 -a screenshot -r 9993
            exit 1
        }
        if [ -z "$GEOM" ]; then
            notify "Lens" "No region selected" -t 2000 -a screenshot -r 9993
            exit 1
        fi
        unfreeze

        SHOT=$(mktemp -t lens-XXXXXX.png)
        trap 'unfreeze; unsolid; rm -f "$SHOT"' EXIT

        grim -g "$GEOM" "$SHOT" || exit 1
        scrub_meta "$SHOT"
        unsolid

        PAGEDIR="$HOME/.cache/chromium/f-lens"
        mkdir -p "$PAGEDIR" && chmod 700 "$PAGEDIR"
        find "$PAGEDIR" -name '*.html' -mmin +10 -delete 2>/dev/null
        PAGE="$PAGEDIR/lens-$(date +%s%N).html"
        HL=$(printf %s "${LANG:-en}" | cut -c1-2)
        {
            printf '<!doctype html><meta charset=utf-8><title>Google Lens</title>'
            printf '<style>html,body{margin:0;height:100%%;background:radial-gradient(circle at 50%% 45%%,#2a1748,#0d0a14 70%%);}</style>'
            printf '<form id=f method=POST enctype="multipart/form-data" action="https://lens.google.com/v3/upload?hl=%s&stcs=%s000"><input type=file name=encoded_image id=i hidden></form>' "$HL" "$(date +%s)"
            printf '<script>const b=atob("'
            base64 -w0 "$SHOT"
            printf '");const u=new Uint8Array(b.length);for(let k=0;k<b.length;k++)u[k]=b.charCodeAt(k);'
            printf 'const d=new DataTransfer();d.items.add(new File([u],"shot.png",{type:"image/png"}));'
            printf 'document.getElementById("i").files=d.files;document.getElementById("f").submit();</script>'
        } > "$PAGE"

        FULL=""
        MON=$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')
        if [ -n "$MON" ]; then
            FULL=$(mktemp -t lensfull-XXXXXX.png)
            grim -o "$MON" "$FULL" 2>/dev/null || { rm -f "$FULL"; FULL=""; }
        fi

        scan_secrets "$SHOT" &

        if [ "$(qs -c f ipc call lens start "$SHOT" "$GEOM" "$FULL" 2>/dev/null)" = ok ]; then
            trap 'unfreeze; unsolid' EXIT
            qs -c f ipc call lens done "file://$PAGE" >/dev/null 2>&1
        else
            rm -f "$FULL"
            chromium --app="file://$PAGE" >/dev/null 2>&1 &
            disown
        fi
        ;;
    ocr)
        have tesseract || {
            notify "OCR" "Missing: pacman -S tesseract tesseract-data-eng" -t 4000
            exit 1
        }

        SLURP_STYLE=(-d -b 000000aa -c "${ACCENT}ff" -s "${ACCENT}33" -w 3)

        GEOM=$(pick_region) || {
            notify "OCR" "No region selected" -t 2000 -a screenshot -r 9993
            exit 1
        }
        if [ -z "$GEOM" ]; then
            notify "OCR" "No region selected" -t 2000 -a screenshot -r 9993
            exit 1
        fi
        unfreeze

        SHOT=$(mktemp -t ocr-XXXXXX.png)
        trap 'unfreeze; unsolid; rm -f "$SHOT"' EXIT

        grim -g "$GEOM" "$SHOT" || exit 1

        if have magick; then
            magick "$SHOT" -colorspace Gray -resize 300% -sharpen 0x1 "$SHOT" 2>/dev/null
        fi

        TEXT=$(tesseract "$SHOT" - -l "${OCR_LANG:-rus+eng}" 2>/dev/null)
        TEXT=$(printf '%s' "$TEXT" | sed -e 's/[[:space:]]*$//' -e '/./,$!d')

        if [ -z "$TEXT" ]; then
            notify "OCR" "No text recognised" -t 2500 -a screenshot -r 9993
            exit 1
        fi

        printf '%s' "$TEXT" | wl-copy
        PREVIEW=$(printf '%s' "$TEXT" | head -c 160)
        notify "OCR" "$PREVIEW" -t 4000 -a screenshot -r 9993
        ;;
    qr)
        have zbarimg || {
            notify "QR" "Missing: pacman -S zbar" -t 4000 -a screenshot
            exit 1
        }

        SLURP_STYLE=(-d -b 000000aa -c "${ACCENT}ff" -s "${ACCENT}33" -w 3)

        GEOM=$(pick_region) || exit 1
        [ -z "$GEOM" ] && exit 1
        unfreeze

        SHOT=$(mktemp -t qr-XXXXXX.png)
        trap 'unfreeze; unsolid; rm -f "$SHOT"' EXIT

        grim -g "$GEOM" "$SHOT" || exit 1

        CODE=$(zbarimg -q --raw "$SHOT" 2>/dev/null)
        if [ -z "$CODE" ] && have magick; then
            magick "$SHOT" -colorspace Gray -resize 300% "$SHOT" 2>/dev/null
            CODE=$(zbarimg -q --raw "$SHOT" 2>/dev/null)
        fi
        CODE=$(printf '%s' "$CODE" | sed -e 's/[[:space:]]*$//')

        if [ -z "$CODE" ]; then
            notify "QR" "No code found" -t 2500 -a screenshot -r 9993
            exit 1
        fi

        printf '%s' "$CODE" | wl-copy
        PREVIEW=$(printf '%s' "$CODE" | head -c 160)

        if printf '%s' "$CODE" | head -1 | grep -qiE '^(https?://|www\.)'; then
            URL=$(printf '%s' "$CODE" | head -1)
            case "$URL" in www.*) URL="https://$URL" ;; esac
            trap - EXIT
            rm -f "$SHOT"
            (
                ACT=$(bash "$NOTIFY" "QR · link copied" "$PREVIEW" -A "open,Open" -t 8000 -a screenshot -r 9993 2>/dev/null)
                [ "$ACT" = open ] && xdg-open "$URL" >/dev/null 2>&1
            ) &
            disown
            exit 0
        fi

        notify "QR · copied" "$PREVIEW" -t 4000 -a screenshot -r 9993
        ;;
    *)
        echo "usage: screenshot.sh [region|window|output|all|edit|color|ocr|qr|lens]" >&2
        exit 2
        ;;
esac
