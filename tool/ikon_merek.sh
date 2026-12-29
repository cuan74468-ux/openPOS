#!/usr/bin/env bash
# Run from the repository root. Platform assets use the owner's artwork.
set -euo pipefail
src=assets/brand/mark.jpg
wide=assets/brand/wordmark.jpg
test "$(magick identify -format '%wx%h' "$src")" = 1024x1024
test "$(magick identify -format '%wx%h' "$wide")" = 1344x756
# Keep the shape inside Android's circular adaptive icon mask, even on zoom.
export MAGICK_THREAD_LIMIT=1
png() { magick "$@" -strip -define png:exclude-chunk=date,time "PNG24:$target"; }
target=assets/icon/icon-1024.png
png "$src"
cp "$target" assets/icon/macos-1024.png
target=assets/icon/android-adaptive-background-1024.png
png -size 1024x1024 xc:white
target=assets/icon/android-adaptive-foreground-1024.png
png "$src" -resize 740x740 -background white -gravity center -extent 1024x1024
# Android themed icons take their silhouette from the alpha channel.
magick "$target" -colorspace gray -level 62%,94% -negate -alpha copy -channel RGB -evaluate set 100% +channel -strip PNG32:assets/icon/android-monochrome-1024.png
target=assets/images/app_icon_144.png
png "$src" -resize 144x144
target=landing/favicon.png
png "$src" -resize 96x96
# Trim only the blank margins of the horizontal lockup. Preserve its ratio.
target=assets/images/wordmark.png
png "$wide" -crop 1060x480+142+138 +repage -resize 795x360
cp "$target" landing/wordmark.png
dart run flutter_launcher_icons
