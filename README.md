# BAKSO LEN POS

<img src="assets/images/app_icon_144.png" alt="Logo BAKSO LEN POS" width="84">

Kasir Android untuk warung dan UMKM Indonesia, dikembangkan oleh **Linggau AI Studio** di Lubuklinggau. Mencatat penjualan, stok, bahan dan resep, laporan harian, sampai ekspor akuntansi — tanpa akun dan tanpa izin internet; data toko tersimpan di perangkat. Harga memakai Rupiah, jam mengikuti perangkat, dan struk dapat dicetak ke printer thermal 58 mm ESC/POS melalui Bluetooth. Transaksi, stok, dan laporan memakai SQLite/Drift di perangkat; pengaturan lokal memakai Hive. QRIS dan transfer dicatat setelah kasir memeriksa dana masuk.

**Versi terbaru: 1.8.0+19 (skema basis data 30).** Halaman resmi: [BAKSO LEN POS · Linggau AI Studio](https://cuan74468-ux.github.io/openPOS/). Rilis memakai paket `id.linggauai.kasirumkm` dan minimum Android 8.0 (minSdk 26). Build gratis ada di [GitHub Releases](https://github.com/cuan74468-ux/openPOS/releases/latest). Printer thermal 58 mm, mati paksa saat transaksi berjalan, dan pemulihan antarperangkat belum diuji pada perangkat fisik, jadi uji dahulu di perangkat warung sebelum dipakai untuk penjualan nyata.

## Status & Distribusi

- **Untuk siapa:** warung, kedai bakso, dan UMKM yang butuh kasir luring sederhana. Tanpa akun, tanpa iklan, dan tanpa izin jaringan.
- **Isi 1.8.0:** mode layanan (dine-in/bungkus/delivery), split payment, catatan per item, voucher, bahan & resep (stok bahan terpotong per porsi), produksi & susut, barcode produk + cetak label Code128 (tanpa pemindai kamera), tombol Uang Pas di pembayaran tunai, persetujuan PIN pemilik untuk void/refund di atas Rp 100.000, laporan, ekspor akuntansi CSV, backup ZIP.
- **Yang sudah diperiksa CI:** label aplikasi, ID paket, versi, izin (hanya Bluetooth; tanpa INTERNET/ACCESS_NETWORK_STATE), keselarasan 16 KB, berkas `LICENSE` di dalam APK, serta build offline tanpa kode cloud. Kunci penandatanganan tidak pernah masuk repo; APK rilis ditandatangani lewat GitHub Actions dengan secrets pemilik (`rilis-bertanda-tangan.yml`).
- **Belum diuji pada perangkat fisik:** printer thermal 58 mm ESC/POS melalui Bluetooth, mati paksa saat transaksi, pemulihan data antarperangkat, dan pemasangan di berbagai merek HP serta tablet.
- **Asal kode:** fork [Open POS](https://github.com/onepiece92/openPOS) (MIT) yang dimodifikasi dan dilokalkan oleh Linggau AI Studio. Tidak ada pernyataan afiliasi atau dukungan resmi dari proyek asal. Tautan/ajakan ke pihak lain sudah dihapus dari UI; teks lisensi MIT dan pemberitahuan hak cipta tetap ada.

## Harga (keputusan pemilik, Bagian 18)

| Paket | Harga | Keterangan |
| --- | --- | --- |
| Gratis | Rp 0 | Build GitHub Releases — selalu publik dan ditautkan dari landing |
| Early-bird | Rp 29.000 | 30 hari pertama |
| Normal | Rp 49.000 | setelah masa early-bird |
| Pemilik 2 outlet | Rp 79.000 | bonus template struk + bantuan migrasi data |

Sekali bayar, bukan langganan. Tombol beli di landing masih **nonaktif** ("Pembelian segera dibuka") sampai uji pembayaran Rp1.000 lulus.

## Dokumen dan tautan

- [Menyiapkan aplikasi, memeriksa transaksi dan memulihkan data](docs/operasional.md)
- [Build dan penandatanganan](docs/build-android.md)
- Catatan rilis: [1.8](docs/rilis-1.8.md) · [1.7](docs/rilis-1.7.md) · [1.6](docs/rilis-1.6.md) · [1.5 (arsip)](docs/rilis-1.5.md)
- [Masalah yang diketahui](docs/known-issues.md) · [Register BLP](docs/register-blp.md)
- [Halaman resmi dan unduhan](https://cuan74468-ux.github.io/openPOS/) · [Portofolio studio](https://cuan74468-ux.github.io/) · [WhatsApp](https://wa.me/6283160697880)

Acuan pemilik adalah BLP-MP-001 v1.0. Masterplan, register BLP dan bukti perangkat dikelola di Drive proyek. Catatan lama berada di `docs/arsip`. Untuk riwayat fitur upstream, lihat [dokumentasi Open POS pada revisi asal](https://github.com/onepiece92/openPOS/blob/220a38246d7d379be589b0ea51f0b6a32cb3acf5/README.md).

## Lisensi dan asal kode

Fork dari [Open POS](https://github.com/onepiece92/openPOS). Copyright (c) 2026 Open POS contributors.

Pertahankan [teks MIT dan pemberitahuan hak cipta](LICENSE) bersama seluruh salinan dan bagian substansial. Lisensi tersedia melalui Bantuan. Sertakan pula pemberitahuan pustaka dan font. Logo berasal dari pemilik produk. Tidak ada pernyataan afiliasi atau dukungan resmi dari proyek asal.
