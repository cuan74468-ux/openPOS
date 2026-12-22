# BAKSO LEN POS · Build dan penandatanganan lokal

Panduan internal 1.5.0+16. Pilih revisi yang telah ditinjau. Jangan memuat data operasional, kunci atau sandi di GitHub. Penandatanganan dilakukan oleh pemilik pada komputer tepercaya.

## Verifikasi kode

Gunakan Flutter 3.44.2, Dart 3.12.2, JDK 17, Android SDK sesuai proyek dan Build-Tools 36.0.0. Dari direktori proyek jalankan tiap perintah secara berurutan. Hentikan bila ada kesalahan.

```sh
git rev-parse HEAD
flutter pub get --enforce-lockfile
flutter gen-l10n
flutter analyze --no-pub
flutter test --no-pub
flutter test --no-pub --dart-define=OPENPOS_LANGUAGE=id test/l10n
```

CI untuk PR merakit APK secara sementara, memeriksa manifest, nama, versi, ID, izin, aset, lisensi dan keselarasan. Tidak ada APK yang dibagikan oleh PR. Alur lama untuk tanda tangan di server telah dikeluarkan dari cabang ini.

## APK lokal tanpa tanda tangan di Windows

Dari akar proyek di PowerShell biasa setelah verifikasi. Pastikan JDK dan SDK sudah terdeteksi. Gunakan folder keluaran baru di luar repo.

```powershell
$ErrorActionPreference = 'Stop'
$dir = Join-Path $env:USERPROFILE ('Uji-BLP-' + [guid]::NewGuid())
New-Item -ItemType Directory -Path $dir | Out-Null
$lang = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('OPENPOS_LANGUAGE=id'))
$offline = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('OPENPOS_CLOUD=false'))
Push-Location android
try {
  & .\gradlew.bat :app:assembleOfflineRelease -PlocalSigningLater=true "-Pdart-defines=$lang,$offline"
  if ($LASTEXITCODE -ne 0) { throw 'Build gagal.' }
} finally { Pop-Location }
$files = @(Get-ChildItem .\build\app\outputs\apk\offline\release\*-unsigned.apk)
if ($files.Count -ne 1) { throw 'Harus ada satu APK tanpa tanda tangan.' }
$apk = Join-Path $dir 'BAKSO-LEN-POS-unsigned.apk'
Copy-Item -LiteralPath $files[0].FullName -Destination $apk
Copy-Item .\tool\TandaTangani.ps1, .\LICENSE -Destination $dir
(Get-FileHash $apk -Algorithm SHA256).Hash | Set-Content (Join-Path $dir 'SHA256SUMS') -Encoding ascii
Write-Output $dir
```

Hash lokal mendeteksi perubahan sesudah pembuatan, bukan jaminan asal kode. Periksa revisi dan hasil build secara terpisah.

## Hanya pemilik setelah persetujuan uji

Di direktori keluaran baru, periksa skrip lalu jalankan `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\TandaTangani.ps1` bila kebijakan perangkat mengizinkan. Jangan mengubah kebijakan sistem. Gunakan kunci yang sama dengan instalasi target. Skrip menolak berkas keluaran yang sudah ada, kunci yang hilang, ID atau versi yang salah dan izin jaringan. Masukkan sandi hanya di prompt lokal yang tersembunyi.

Catat SHA-256 APK final, hasil verifikasi skema v2/v3, keselarasan 16 KB dan sidik jari sertifikat publik. Cocokkan sertifikat dengan APK lama sebelum instalasi pembaruan. Jangan mengirim kunci atau kata sandi. Simpan dua cadangan kunci terenkripsi terpisah. Simpan sandi unik di pengelola sandi. Bila sandi pernah dibagikan, amankan ulang secara lokal dengan mempertahankan pasangan kunci dan verifikasi sidik jari sebelum digunakan.
