# Kasir UMKM di Android

**Versi uji 1.3.0+14** berbasis Open POS (lisensi MIT). Terjemahan dan penyiapan untuk UMKM oleh Linggau AI Studio. [Kode sumber asli](https://github.com/onepiece92/openPOS) · [Lisensi lengkap](../LICENSE)

Copyright (c) 2026 Open POS contributors

## Dari unduhan sampai siap dipasang

1. Jika Anda sudah memiliki paket uji pendamping dengan berkas BACA-DULU.txt, lanjutkan ke langkah 2. Jika belum, buka [hasil GitHub Actions](https://github.com/cuan74468-ux/openPOS/actions/runs/50737671677). Masuk ke GitHub bila diperlukan. Di bagian **Artifacts**, unduh **Kasir-UMKM-untuk-ditandatangani**. Artefak GitHub disimpan tujuh hari. Simpan ZIP secara lokal. Unduhan GitHub berisi lima berkas inti untuk penandatanganan. Gambar dan PDF contoh ada di paket uji pendamping.
2. Ekstrak seluruh ZIP di komputer Windows. Biarkan APK, `SHA256SUMS`, `permissions.txt`, `LICENSE`, dan `TandaTangani.ps1` dalam folder yang sama. Berkas dengan akhiran `-unsigned.apk` belum bisa dipasang.
3. Pastikan JDK 17 dan Android SDK Build-Tools 35 atau lebih baru tersedia. Di Android Studio, lihat **SDK Manager → SDK Tools → Android SDK Build-Tools**. Skrip mencari SDK melalui `ANDROID_HOME` atau `%LOCALAPPDATA%\Android\Sdk`.
4. Buka folder hasil ekstraksi di File Explorer. Ketik `powershell` di bilah alamat lalu tekan Enter. Jalankan perintah di bawah. Bila `Get-Command` tidak menemukan Java atau keytool, siapkan JDK di PATH terlebih dahulu.

```powershell
Get-Command java, keytool
.\TandaTangani.ps1
```

5. **Untuk pemasangan pertama tanpa kunci lama**, periksa lokasi kunci yang ditampilkan. Ketik `BUAT` jika memang akan membuat kunci baru. Jawab pertanyaan keytool dan isi kata sandi hanya di komputer sendiri. Kunci JKS memakai RSA 2048, alias `upload` dan masa berlaku 10.000 hari. Identitas sertifikat bisa dilihat penerima APK. Isikan hanya identitas yang boleh dipublikasikan.
6. Simpan `%USERPROFILE%\KunciKasirUMKM\upload-keystore.jks` dan cadangkan di tempat aman. Simpan kata sandi secara terpisah. Jangan unggah keystore atau kata sandi ke GitHub, chat, maupun folder distribusi. Untuk pembaruan, gunakan kunci lama yang sama. Jika lokasi atau alias berbeda, gunakan parameter `-KeyStore` dan `-Alias` pada skrip.
7. Tunggu pesan bahwa tanda tangan sudah diverifikasi. Pindahkan **Kasir-UMKM.apk** ke HP uji. Sertakan salinan `LICENSE` saat membagikan aplikasi. Simpan catatan versi dan sidik jari sertifikat. SHA-256 APK berubah setelah ditandatangani.

**Jika PowerShell menolak skrip**, pertahankan pengaturan keamanan komputer. Anda bisa memakai alat bawaan JDK dan Android secara langsung. Jalankan perintah berikut dari folder hasil ekstraksi satu per satu. Berhenti bila hasil pemeriksaan tidak sesuai.

```powershell
Get-FileHash .\Kasir-UMKM-unsigned.apk -Algorithm SHA256
Get-Content .\SHA256SUMS
Get-Content .\permissions.txt
```

Cocokkan kedua hash dengan hash APK di bagian bukti. Perintah berikut khusus untuk pembuatan kunci pertama. Lewati bila sudah punya kunci.

```powershell
$keyDir = Join-Path $env:USERPROFILE 'KunciKasirUMKM'
New-Item -ItemType Directory -Force -Path $keyDir
keytool -genkeypair -v -storetype JKS -keystore "$keyDir\upload-keystore.jks" -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Untuk penandatanganan manual, sesuaikan lokasi folder Build-Tools dengan versi SDK yang terpasang. Periksa bahwa file keluaran belum ada. Jangan lanjutkan bila sebuah perintah gagal.

```powershell
$bt = "$env:LOCALAPPDATA\Android\Sdk\build-tools\35.0.0"
$ks = "$env:USERPROFILE\KunciKasirUMKM\upload-keystore.jks"
& "$bt\zipalign.exe" -c -P 16 4 .\Kasir-UMKM-unsigned.apk
& "$bt\apksigner.bat" sign --ks $ks --ks-key-alias upload --out .\Kasir-UMKM.apk .\Kasir-UMKM-unsigned.apk
& "$bt\apksigner.bat" verify --verbose --print-certs .\Kasir-UMKM.apk
& "$bt\aapt.exe" dump permissions .\Kasir-UMKM.apk
```

Pastikan verifikasi tanda tangan berhasil dan daftar izin tetap tanpa `android.permission.INTERNET` maupun `android.permission.ACCESS_NETWORK_STATE`.

## Cek di HP sebelum menerima pembayaran

Gunakan HP uji Android 8 atau lebih baru tanpa Open POS terpasang. Paket memakai ID asli `com.brandbuilder.openpos`. Instalasi dengan tanda tangan berbeda dapat ditolak. **Jangan hapus aplikasi berisi data usaha** untuk mengatasi benturan tersebut.

| Uji | Hasil yang perlu dilihat |
| --- | --- |
| Pertama dibuka | Aktifkan mode pesawat dan matikan Wi-Fi. Buka Kasir UMKM. Pilih **Atur toko saya** dan pakai nama toko uji. |
| Mata uang | Pilih **Indonesia**. Periksa IDR, simbol Rp, zona waktu, dan pajak sebelum menyimpan. Bahasa aplikasi dan negara toko adalah pengaturan terpisah. |
| Penjualan | Untuk uji hitung ini, matikan pajak, diskon dan tip. Masukkan harga `15000` tanpa pemisah ribuan. Jual dua barang dan masukkan tunai `50000`. Harus muncul total Rp30.000 dan kembalian Rp20.000. |
| Setelah buka ulang | Tutup dan buka aplikasi saat tetap offline. Pastikan hanya ada satu pesanan dan nilainya sama di laporan. |
| Pesanan tersimpan | Mulai pesanan baru, pilih Simpan dan beri nama. Tutup aplikasi. Buka kembali, ketuk dua kali pada pesanan dan pastikan isinya hanya masuk sekali ke keranjang. |
| Printer | Hidupkan kembali Bluetooth. Buka **Pengaturan → Printer termal**. Pilih 58 mm atau 80 mm sesuai kertas. Untuk Bluetooth Klasik, pasangkan dari pengaturan HP lalu pilih **Daftar**. Untuk BLE pilih **Pindai**. Pilih printer lalu **Cetak halaman uji**. |
| Struk | Cetak transaksi uji. Cek nama usaha, jumlah, total, uang tunai dan kembalian. Pastikan angka di tepi kanan tidak terpotong. |
| Tutup kas dan cadangan | Aktifkan **Tutup kas** di menu **Fitur**. Cocokkan kas, buat cadangan, salin ke luar HP, dan uji pemulihan hanya di instalasi uji tanpa data penting. |

Dalam bahasa Indonesia, tampilan IDR memakai titik untuk ribuan dan koma untuk pecahan, misalnya `Rp 30.000,00`. Nota memakai format tanggal `21/12/2026` dan jam 24 jam. Pilihan Indonesia dalam [data bawaan](../assets/locales/country_defaults.json) memuat contoh PPN 11%. Periksa dan sesuaikan pengaturan toko sebelum dipakai. Nilai bawaan itu hanya isi aplikasi.

## Bukti pekerjaan 21 Desember 2026

**SHA-256 Kasir-UMKM-unsigned.apk sebelum penandatanganan**

```text
51000cca3f5a6acd9d3380bf513717ecad6518f67f1560bcc2dcdd5cf563b7a8
```

Nilai ini cocok dengan log pembuatan serta isi unduhan [artefak GitHub Actions](https://github.com/cuan74468-ux/openPOS/actions/runs/50737671677/artifacts/17410949624). Artefak dijadwalkan kedaluwarsa pada 28 Desember 2026 pukul 12.52 WIB. Hash di atas khusus untuk APK yang diekstrak. Hash ZIP dan APK setelah ditandatangani akan berbeda.

Pemeriksaan `aapt dump badging`, `aapt dump permissions` dan `zipalign -c -P 16 4` pada APK hasil unduhan menunjukkan nama **Kasir UMKM**, versi 1.3.0+14, minimum Android 8 dan target API 36. ABI yang disertakan adalah arm64-v8a, armeabi-v7a dan x86_64. APK tidak meminta `INTERNET` maupun `ACCESS_NETWORK_STATE`. Izin Bluetooth, kamera dan USB tetap ada. Izin lokasi dibatasi hingga API 30 serta penyimpanan eksternal hingga API 32. Daftar lengkap ada di `permissions.txt`.

Lisensi dalam APK dan paket unduhan sama dengan `LICENSE` di proyek asal. Pemeriksaan `apksigner verify --verbose` mengonfirmasi APK belum bertanda tangan. Saat ini APK hanya bisa digunakan sebagai masukan untuk penandatanganan di komputer pemilik.

Basis [220a382](https://github.com/onepiece92/openPOS/commit/220a38246d7d379be589b0ea51f0b6a32cb3acf5) → [lokalisasi awal](https://github.com/cuan74468-ux/openPOS/commit/dd74930526669d0e3b216d3e08554aac082a3ae6) → [kode APK yang diuji](https://github.com/cuan74468-ux/openPOS/commit/264861e0056bd9d7cb5558f0bd4b686adae12da3). [Daftar perubahan kode](https://github.com/cuan74468-ux/openPOS/compare/220a38246d7d379be589b0ea51f0b6a32cb3acf5...264861e0056bd9d7cb5558f0bd4b686adae12da3).

| Tahap dan status | Berkas, tindakan dan bukti | Batas pemeriksaan |
| --- | --- | --- |
| T1 · Selesai | Fork publik [cuan74468-ux/openPOS](https://github.com/cuan74468-ux/openPOS/tree/l10n-id). `git ls-remote` memeriksa kedua cabang. `git show 220a382:LICENSE \| cmp - LICENSE` cocok. | Perubahan ada di `l10n-id`. Cabang `main` tetap di kode asal. |
| T2 · Selesai | [pubspec.yaml](../pubspec.yaml), [pubspec.lock](../pubspec.lock), [l10n.yaml](../l10n.yaml), [lib/l10n](../lib/l10n), [app.dart](../lib/app.dart), [app_root.dart](../lib/app_root.dart). `flutter pub get --enforce-lockfile` dan `flutter gen-l10n` berhasil. Empat jalur MaterialApp memakai delegasi en/id. | Flutter 3.44.2 mensyaratkan intl 0.20.2, sehingga versi 0.19.0 disesuaikan. APK memilih id. Tanpa opsi bahasa, aplikasi mengikuti bahasa perangkat saat dibuka dan memakai Inggris sebagai cadangan. |
| T3 · Sebagian | `git diff --stat 220a382 264861e -- lib` dan pemeriksaan katalog. Dari 277 berkas Dart awal, penelusuran teks berfokus pada sumber aplikasi dan mengecualikan berkas hasil generator. Perubahan mencakup 117 berkas Dart dan dua ARB. Ada **1.211 pesan** di tiap bahasa, **1.495 pemakaian** melalui posStrings di 113 berkas. Semua kunci terpakai. | 1.207 teks berbeda. Empat sama, termasuk Printer dan Reset. Beberapa istilah dalam fitur yang ditahan (misalnya Units dan Main unit), data contoh, nama mata uang, label asli saat mengedit nama pesanan otomatis, ringkasan teknis dan layanan cloud opsional masih berbahasa Inggris. |
| T4 · Selesai di kode | [AndroidManifest.xml](../android/app/src/main/AndroidManifest.xml) dan [Info.plist](../ios/Runner/Info.plist). Pemeriksaan XML dan plist menghasilkan Kasir UMKM. `aapt dump badging` memeriksa APK. | Belum dibuat build iOS atau diuji pada perangkat. |
| T5 · Build selesai, tanda tangan lokal diperlukan | [Workflow](../.github/workflows/kasir-offline.yml), [Gradle](../android/app/build.gradle.kts), [skrip Windows](../tool/TandaTangani.ps1). [Log APK](https://github.com/cuan74468-ux/openPOS/actions/runs/50737671677/job/156565480876). `assembleOfflineRelease`, `aapt`, `zipalign` dan perbandingan LICENSE berhasil. | Tidak ada keystore rilis di GitHub. Paket belum bisa dipasang sampai ditandatangani. |
| T6 · Tes otomatis selesai | [Tes Indonesia](../test/l10n/pos_locale_test.dart), [tes startup](../test/db_open_guard_test.dart), [tes teks](../test/features/help/wording_130_test.dart). `flutter analyze` bersih. [Tes lengkap](https://github.com/cuan74468-ux/openPOS/actions/runs/50737671677/job/156565481161) lulus dengan satu tes dilewati. Lihat juga [tes formulir](../test/l10n/compact_forms_test.dart), [tes layar kosong](../test/features/empty_screens_test.dart) dan [tes cadangan](../test/features/settings/auto_backup_row_test.dart). | Pemeriksaan Flutter menggunakan SQLite dalam memori dan data cetak 58/80 mm. HP dan printer fisik belum diuji. |
| T7 · Selesai | [README](../README.md), [LICENSE](../LICENSE), [registrasi lisensi](../lib/core/utils/bundled_fonts.dart). `git diff --check` dan pemeriksaan tautan, kredit, dan lisensi. | Simpan kredit Open POS saat membagikan paket. |
| T8 · Draf selesai | [landing/index.html](../landing/index.html). Pemeriksaan peramban pada lebar 320, 360, 540 dan 1.348 piksel. Empat layanan, tujuan dua tombol WhatsApp serta portofolio sudah dicek. | Klik tautan berkas, pilih **Download raw file**, kemudian buka HTML di browser. Belum dipublikasikan sebagai situs. Tidak ada pesan yang dikirim. |

Fitur yang ditahan tetap berada di luar pengembangan. Logika loyalitas, satuan sekunder, persediaan, peringatan stok dan retur tetap seperti sumber asal. Beberapa teks pada ringkasan, bantuan, serta laporan bersama menyebut fitur tersebut. Penamaan kolom CSV, kode metode bayar, tabel dan perhitungan transaksi dipertahankan.

Hasil lokal dan GitHub Actions dengan Flutter 3.44.2 sama, yaitu **2.291 lulus, 1 dilewati, 0 gagal**. Log tes lengkap tidak lagi memuat tiga peringatan ketukan pada bilah pesanan tersimpan. Tidak ada kesalahan tata letak yang dilaporkan Flutter dalam log tersebut. Empat kelompok tes dengan total 46 kasus dijalankan ulang dengan bahasa Indonesia. Jumlahnya sudah termasuk dalam pengujian utama dengan bahasa bawaan.

- 11 tes lokalisasi mencakup katalog, tanggal, validasi CSV, penyiapan toko, produk, pajak, cadangan serta pembayaran hingga struk. Simulasi memakai basis data dalam memori. Nilai 30.000 dan kembalian 20.000 tersimpan dengan kode pembayaran `cash` dan ditampilkan sebagai `Tunai` di struk.
- 13 tes layar kecil memakai lebar 320 piksel dan ukuran teks 200%. Pengecualian yang sebelumnya membuang kesalahan tata letak di pengujian pengeluaran, pajak, meja, dan cadangan dihapus. Formulir panjang sekarang dapat digulir. Formulir pajak dan cadangan juga diuji pada 360 piksel.
- Lima tes memeriksa ketukan ganda saat membuka pesanan, daftar yang produknya sudah tidak tersedia, perubahan nama tanpa kehilangan informasi meja, penyimpanan sekali ketuk dan tampilan pada lebar 320 piksel dengan teks 200%. Lihat [pengujian buka pesanan](../test/features/cart/held_ticket_resume_tap_test.dart) dan [pengujian nama pesanan](../test/features/cart/ticket_name_clear_test.dart).
- 17 tes tambahan di lingkungan kerja memeriksa pemulihan basis data, setelan dan foto, ekspor lalu impor CSV, serta penyelesaian pesanan tertahan setelah pembayaran terputus. Semuanya memakai data uji terisolasi.

Paket uji pendamping berisi tiga gambar dari simulasi Flutter pada lebar 360 piksel logis. Gambar menggunakan tema aplikasi, font bawaan proyek dan Roboto untuk teks tombol standar. Uji ini tidak melibatkan keyboard atau perangkat Android fisik.

Contoh PDF struk menggunakan fungsi [buildReceiptRollPdf](../lib/features/printing/domain/receipt_roll_pdf.dart) dari transaksi uji tunai. Hasil 58 mm dan 80 mm masing-masing satu halaman, dengan area cetak 384 dan 576 titik. Pengujian perintah ESC/POS memeriksa jumlah, kembalian, dan metode pembayaran. Cetakan kertas dan koneksi Bluetooth tetap perlu diuji di perangkat.

Perintah `assembleOfflineRelease` menghasilkan APK. Alur `packageOfflineReleaseBundle` milik proyek asal menghasilkan bundle. Pembuatan APK untuk cabang ini menggunakan parameter `localSigningLater` agar kunci privat tetap di komputer pemilik. Skrip PowerShell memeriksa checksum, izin, dan keselarasan APK sebelum pembuatan kunci. Bagian ini diuji dengan PowerShell di Linux dan Build-Tools 35, termasuk penolakan berkas rusak serta pencegahan penimpaan APK. Pembuatan kunci dan tahap penandatanganan Windows masih perlu dijalankan pemilik.

Satu pengujian dari proyek asal dilewati karena [masalah D5](known-issues.md). Saat satu transaksi mencampur pajak yang sudah masuk harga dan pajak tambahan, pembagian nilai sebelum pajak per produk di laporan produk terlaris dapat keliru. Total transaksi tidak terpengaruh menurut catatan proyek asal.

## Perintah untuk mengulang pengujian

Gunakan Flutter 3.44.2 pada kode yang diuji. Perintah Gradle berjalan di Bash dengan JDK 17 dan Android SDK. Spesifikasi lengkap dan pemeriksaan keluaran ada di workflow.

```bash
flutter pub get --enforce-lockfile
flutter gen-l10n
flutter analyze --no-pub
flutter test --no-pub
flutter test --no-pub --dart-define=OPENPOS_LANGUAGE=id test/l10n
flutter test --no-pub --dart-define=OPENPOS_LANGUAGE=id test/features/cart/held_ticket_resume_tap_test.dart test/features/cart/ticket_name_clear_test.dart --name 'held ticket bar fits|a second tap while|a ticket with every product gone|rename from the held tickets sheet|one tap holds with the default label'
flutter test --no-pub --dart-define=OPENPOS_LANGUAGE=id test/features/empty_screens_test.dart --plain-name 'a small phone at twice the text size'
flutter test --no-pub --dart-define=OPENPOS_LANGUAGE=id test/features/backup/{snapshot_service,csv_round_trip,snapshot_photos}_test.dart test/features/cart/held_ticket_paid_once_test.dart --name 'round-trip|restore reproduces|valid restore over live|VACUUM INTO on|killed after the sale|a sale that fails|a ticket being paid|saving the ticket again|exports use CRLF|parseCsvText reads'
bash tool/check_offline_manifest.sh
cd android
lang=$(printf 'OPENPOS_LANGUAGE=id' | base64)
cloud=$(printf 'OPENPOS_CLOUD=false' | base64)
./gradlew :app:assembleOfflineRelease -PlocalSigningLater=true "-Pdart-defines=$lang,$cloud"
```
