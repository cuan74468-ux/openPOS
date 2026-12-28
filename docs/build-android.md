# BAKSO LEN POS · Build dan penandatanganan lokal

Panduan internal 1.8.3+22 (skema 30). Pilih revisi yang telah ditinjau. Jangan memuat data operasional, kunci atau sandi di GitHub. Penandatanganan dilakukan oleh pemilik pada komputer tepercaya.

Untuk uji pembaruan dari 1.8.2, gunakan APK yang sudah diuji dalam [alur 52122914134](https://github.com/cuan74468-ux/openPOS/actions/runs/52122914134), dari commit `519f4d9da7c7abc4aa59fab5a8046122d0ddd5b0`. Isi pohon Git identik dengan hasil penggabungan PR #23 di `b8898a773896e838ebe06a3c57ec9ac9982cf59b`. Lihat [ukuran, SHA-256 dan sertifikat](rilis-1.8.2.md). Jangan mengganti nama arsip ZIP Actions menjadi APK.

Untuk 1.8.3+22, lihat [hasil build dan uji pembaruan](https://github.com/cuan74468-ux/openPOS/actions/runs/52209239706) serta [identitas APK](rilis-1.8.3.md).

Sesudah CI pada commit utama lulus, verifikasi APK hasil ekstraksi sebelum membuat draf. Unggah hanya APK. Cocokkan ulang isi unduhan draf dan unduhan publik dengan berkas yang telah diuji. Perbarui halaman unduhan setelah tautan rilis terbukti benar. Penerbitan versi berikutnya perlu persetujuan baru dari Ferry.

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

CI untuk PR merakit APK secara sementara, memeriksa manifest, nama, versi, ID, izin, aset, lisensi dan keselarasan. Tidak ada APK yang dibagikan oleh PR.

## APK rilis bertanda tangan lewat GitHub Actions

Workflow `.github/workflows/rilis-bertanda-tangan.yml` (`workflow_dispatch`, hanya berjalan di `main`) merakit `:app:assembleOfflineRelease` lalu menandatanganinya dengan kunci rilis pemilik. Kunci tidak pernah ditulis di repo, chat, laporan, atau log: nilainya hanya ada di **Settings → Secrets and variables → Actions**:

| Secret | Isi |
| --- | --- |
| `KEYSTORE_BASE64` | berkas keystore rilis (JKS), di-base64 satu baris (`base64 -w0 upload-keystore.jks`) |
| `KEYSTORE_PASSWORD` | sandi keystore |
| `KEY_ALIAS` | alias kunci di dalam keystore |
| `KEY_PASSWORD` | sandi kunci |

Workflow menulis `android/key.properties` dan keystore sementara di `$RUNNER_TEMP` (izin 600), membangun APK, lalu memeriksa: `zipalign -c -P 16 4`, `apksigner verify` dan cetak sertifikat (menolak sertifikat debug), izin (menolak INTERNET/ACCESS_NETWORK_STATE), label `BAKSO LEN POS`, `id.linggauai.kasirumkm` versi `1.8.3` (versionCode 22), minSdk 26, `LICENSE` + ikon + struk di dalam APK. Hasilnya artifact `BAKSO-LEN-POS-apk` berisi `BAKSO-LEN-POS.apk`, `SHA256SUMS`, `source.txt` dan `permissions.txt`. Berkas rahasia dihapus di langkah akhir. Lampirkan `BAKSO-LEN-POS.apk` ke GitHub Release `v1.8.3`; build gratis di Releases tetap ada.

Workflow `tangkapan-layar.yml` (manual) menjalankan aplikasi di emulator Android dan mengambil tangkapan layar asli untuk landing.

## Tangkapan layar landing

Untuk 1.8.3, enam PNG di `landing/tangkapan/` direkam langsung dari APK bertanda tangan pada [emulator Android 13](https://github.com/cuan74468-ux/openPOS/actions/runs/52210643842) dengan toko latihan dan `adb exec-out screencap`. Perekam uji Flutter terpisah memakai Mi ayam dan Pempek lenjer yang terlihat di awal katalog. Halaman landing diperiksa `tool/check_landing.cjs` (tata letak 360/412/768/1366, gambar termuat, tombol Beli nonaktif, klaim teks dan satu tautan APK di halaman pembaruan) di job `landing` pada PR.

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
