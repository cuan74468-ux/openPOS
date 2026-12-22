#!/usr/bin/env bash
# Capture the offline draft at three widths in the standard Ubuntu CI runner.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp landing/* "$tmp/"
mkdir -p bukti-landing
sed -i '/<\/body>/i <script>window.addEventListener("load", () => {if(document.documentElement.scrollWidth===innerWidth && [...document.images].every(i=>i.naturalWidth>0) && !document.querySelector("a[href*=\\".apk\\"]"))document.body.dataset.lulus=innerWidth;});</script>' "$tmp/index.html"
for w in 360 768 1366; do
  args=(--headless --force-device-scale-factor=1 --disable-gpu --hide-scrollbars --no-first-run --user-data-dir="$tmp/profil" --window-size="$w,1800")
  google-chrome "${args[@]}" --dump-dom "file://$tmp/index.html" > "$tmp/test"
  grep -Fq "data-lulus=\"$w\"" "$tmp/test"
  google-chrome "${args[@]}" --screenshot="$PWD/bukti-landing/$w.png" "file://$tmp/index.html"
done
