#!/usr/bin/env bash
# Dijalankan DI DALAM runner emulator oleh .github/workflows/tangkapan-layar.yml.
#
# Menjalankan integration_test/tangkapan_layar_test.dart pada emulator.
# Saat aplikasi mencetak "SHOT <nama>" di log, skrip ini mengambil gambar
# layar asli dengan `adb exec-out screencap` ke landing/tangkapan/<nama>.png.
# Gambar diambil dari layar yang sedang tampil — bukan mockup, bukan render.
set -euo pipefail

mkdir -p landing/tangkapan
rm -f landing/tangkapan/*.png

log="$RUNNER_TEMP/tangkapan-test.log"
: > "$log"
adb logcat -c || true
adb shell svc power stayon true || true
adb shell input keyevent KEYCODE_WAKEUP || true
adb shell wm dismiss-keyguard || true

# APK uji sudah dibangun sebelum emulator hidup (langkah "Bangun APK uji"):
# Gradle -Xmx8G + emulator sekaligus pernah membuat build gagal tanpa pesan.
# Dengan --flavor offline, Flutter menamai berkasnya app-offline-debug.apk;
# app-debug.apk dipakai bila build dijalankan tanpa flavor.
if [ -n "${APK_UJI:-}" ] && [ -s "$APK_UJI" ]; then
  app="$APK_UJI"
else
  app=""
  for candidate in \
    "$PWD/build/app/outputs/flutter-apk/app-offline-debug.apk" \
    "$PWD/build/app/outputs/flutter-apk/app-debug.apk"; do
    if [ -s "$candidate" ]; then app="$candidate"; break; fi
  done
fi
if [ -z "$app" ]; then
  echo "GAGAL: APK uji tidak ada di build/app/outputs/flutter-apk/" >&2
  ls -l build/app/outputs/flutter-apk/ >&2 || true
  exit 1
fi
echo "APK uji: $app"

flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/tangkapan_layar_test.dart \
  --use-application-binary="$app" \
  -d emulator-5554 --no-pub >> "$log" 2>&1 &
# Emulator tanpa GPU kadang memunculkan dialog "System UI isn't responding"
# di atas aplikasi; dialog itu ikut masuk gambar. Ketuk "Wait" lalu tunggu
# sampai dialog hilang, beberapa kali bila perlu.
tutup_dialog_anr() {
  for _ in 1 2 3 4 5; do
    local dump
    dump=$(adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 \
      && adb shell cat /sdcard/ui.xml 2>/dev/null || true)
    if ! printf '%s' "$dump" | grep -q "isn't responding"; then
      return 0
    fi
    # Ambil koordinat tombol Wait dari dump; cadangan: posisi tetap tengah.
    local b
    b=$(printf '%s' "$dump" | grep -oE 'text="Wait"[^>]*bounds="\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]"' | head -1 || true)
    local xy="540 1130"
    if [ -n "$b" ]; then
      local nums
      nums=$(printf '%s' "$b" | grep -oE '[0-9]+' | tail -4 | tr '\n' ' ')
      set -- $nums
      xy="$(( ($1 + $3) / 2 )) $(( ($2 + $4) / 2 ))"
    fi
    echo "Dialog ANR emulator muncul; ketuk Wait di $xy"
    adb shell input tap $xy || true
    sleep 2
  done
  return 0
}

test_pid=$!

seen=" "
while kill -0 "$test_pid" 2>/dev/null; do
  names=$(
    {
      adb logcat -d 2>/dev/null || true
      cat "$log" 2>/dev/null || true
    } | grep -oE 'SHOT [0-9a-z-]+' | awk '{print $2}' | sort -u || true
  )
  for name in $names; do
    case "$seen" in
      *" $name "*) continue ;;
    esac
    seen="$seen$name "
    echo "Mengambil layar: $name"
    # Beri jeda agar transisi layar selesai, lalu rekam layar yang tampil.
    sleep 2
    tutup_dialog_anr
    adb exec-out screencap -p > "landing/tangkapan/$name.png"
  done
  sleep 1
done

status=0
wait "$test_pid" || status=$?
if [ "$status" -ne 0 ]; then
  echo "Tes tangkapan layar gagal (status $status). 80 baris terakhir log:"
  tail -80 "$log" || true
  exit "$status"
fi

ls -l landing/tangkapan

# Keenam gambar yang diminta landing harus ada dan tidak kosong.
count=0
for name in 01-kasir 02-keranjang 03-pembayaran 03b-uang-pas 04-struk 05-laporan; do
  file="landing/tangkapan/$name.png"
  if [ ! -s "$file" ]; then
    echo "GAGAL: $file tidak ada atau kosong"
    tail -60 "$log" || true
    exit 1
  fi
  count=$((count + 1))
done
echo "OK: $count tangkapan layar asli tersimpan"
