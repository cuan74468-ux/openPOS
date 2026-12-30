#!/usr/bin/env bash
# Run on both the unsigned rehearsal and the signed candidate.
set -euo pipefail
apk="$1"
aapt="$2"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"$aapt" dump permissions "$apk" > "$work/permissions"
for required in INTERNET REQUEST_INSTALL_PACKAGES BLUETOOTH; do
  grep -Fq "android.permission.$required'" "$work/permissions"
done
if grep -Eq 'android.permission.(ACCESS_NETWORK_STATE|INSTALL_PACKAGES|QUERY_ALL_PACKAGES|MANAGE_EXTERNAL_STORAGE|POST_NOTIFICATIONS)' "$work/permissions"; then
  echo 'Izin di luar kebutuhan pembaruan.' >&2
  exit 1
fi
unzip -p "$apk" lib/arm64-v8a/libapp.so > "$work/app"
grep -aqF 'cuan74468-ux.github.io/openPOS/version.json' "$work/app"
if grep -aqE 'api[.]github[.]com/repos/cuan74468-ux/openPOS|/openPOS/releases/download|/releases/latest' "$work/app"; then exit 1; fi
if grep -aqE 'cloud_backup_auto|features/cloud_backup/(data|state)/|supabase.co' "$work/app"; then
  echo 'Kode pencadangan daring ditemukan.' >&2
  exit 1
fi
echo 'PASS pembaruan aktif, tanpa cadangan daring dan tanpa instalasi senyap'
