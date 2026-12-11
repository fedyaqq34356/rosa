#!/usr/bin/env bash
set -uo pipefail
SHOT="${1:?png}"
[ -s "$SHOT" ] || exit 1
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
printf '%s\n' "$PAGE"
