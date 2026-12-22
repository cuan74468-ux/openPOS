# BAKSO LEN POS

<img src="assets/images/app_icon_144.png" alt="Logo BAKSO LEN POS" width="84">

Kasir Android untuk UMKM Indonesia, dikembangkan oleh **Linggau AI Studio** di Lubuklinggau. Mencatat penjualan, stok, dan laporan harian tanpa akun, tanpa langganan, dan tanpa izin internet; data toko tersimpan di perangkat. Harga memakai Rupiah, jam mengikuti perangkat, dan struk dapat dicetak ke printer thermal 58 mm ESC/POS melalui Bluetooth. Transaksi, stok dan laporan memakai SQLite/Drift di perangkat, sedangkan pengaturan lokal memakai Hive. QRIS dan transfer dicatat setelah kasir memeriksa dana masuk.

**Unduh versi terbaru di halaman resmi: [BAKSO LEN POS · Linggau AI Studio](https://cuan74468-ux.github.io/openPOS/).** Rilis 1.5.0+16 memakai paket `id.linggauai.kasirumkm` dan minimum Android 8.0; unduhan resmi hanya berisi satu berkas APK bertanda tangan. Printer thermal 58 mm, mati paksa saat transaksi berjalan, dan pemulihan antarperangkat belum diuji pada perangkat fisik, jadi uji dahulu di perangkat warung sebelum dipakai untuk penjualan nyata.

## Status & Distribusi

- **Untuk siapa:** warung, kedai, dan UMKM yang butuh kasir luring sederhana. Tanpa akun, tanpa langganan, tanpa iklan, dan tanpa izin jaringan.
- **Versi terbaru:** 1.5.0+16 — paket `id.linggauai.kasirumkm`, minimum Android 8.0, berkas APK diunduh dari [halaman resmi Linggau AI Studio](https://cuan74468-ux.github.io/openPOS/).
- **Yang sudah diperiksa:** CI memeriksa label aplikasi, ID paket, versi, izin (hanya Bluetooth; tanpa INTERNET/ACCESS_NETWORK_STATE), keselarasan 16 KB, dan berkas `LICENSE` di dalam APK. Kunci penandatanganan tidak pernah masuk CI; penandatanganan dilakukan lokal oleh pemilik perangkat.
- **Belum diuji pada perangkat fisik:** printer thermal 58 mm ESC/POS melalui Bluetooth, mati paksa saat transaksi, pemulihan data antarkaryawan, dan pemasangan pada berbagai merek HP serta tablet.
- **Asal kode:** fork [Open POS](https://github.com/onepiece92/openPOS) (MIT) yang dimodifikasi dan dilokalkan oleh Linggau AI Studio. Tidak ada pernyataan afiliasi atau dukungan resmi dari proyek asal.

## Dokumen dan tautan

- [Menyiapkan aplikasi, memeriksa transaksi dan memulihkan data](docs/operasional.md)
- [Build dan penandatanganan lokal](docs/build-android.md)
- [Perubahan versi dan kompatibilitas](docs/rilis-1.5.md)
- [Halaman resmi dan unduhan](https://cuan74468-ux.github.io/openPOS/) · [Portofolio studio](https://cuan74468-ux.github.io/) · [WhatsApp](https://wa.me/6283160697880)

Acuan pemilik adalah BLP-MP-001 v1.0. Masterplan, register BLP-01–22 dan bukti perangkat dikelola di Drive proyek. Catatan lama berada di `docs/arsip`. Untuk riwayat fitur upstream, lihat [dokumentasi Open POS pada revisi asal](https://github.com/onepiece92/openPOS/blob/220a38246d7d379be589b0ea51f0b6a32cb3acf5/README.md).

## Lisensi dan asal kode

Fork dari [Open POS](https://github.com/onepiece92/openPOS). Copyright (c) 2026 Open POS contributors.

Pertahankan [teks MIT dan pemberitahuan hak cipta](LICENSE) bersama seluruh salinan dan bagian substansial. Lisensi tersedia melalui Bantuan. Sertakan pula pemberitahuan pustaka dan font. Logo berasal dari pemilik produk. Tidak ada pernyataan afiliasi atau dukungan resmi dari proyek asal.
