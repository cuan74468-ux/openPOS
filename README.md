# Bayo Kasir

<img src="assets/images/app_icon_144.png" alt="Logo Bayo Kasir" width="84">

Aplikasi kasir Android untuk UMKM Indonesia, dikembangkan oleh **Linggau AI Studio** di Lubuklinggau. Mencatat penjualan, stok, bahan dan resep, laporan harian, sampai ekspor akuntansi — tanpa akun. Data toko tersimpan di perangkat. Akses internet pada varian pembaruan hanya untuk memeriksa metadata versi. Pembeli mengambil APK melalui akses produk. Harga memakai Rupiah, jam mengikuti perangkat, dan struk dapat dicetak ke printer thermal 58 mm ESC/POS melalui Bluetooth. Transaksi, stok, dan laporan memakai SQLite/Drift di perangkat; pengaturan lokal memakai Hive. QRIS dan transfer dicatat setelah kasir memeriksa dana masuk.

**Kandidat kode 1.8.8+27 (skema basis data 30).** Halaman resmi: [Bayo Kasir · Linggau AI Studio](https://cuan74468-ux.github.io/openPOS/). Rilis memakai paket `id.linggauai.kasirumkm` dan minimum Android 8.0 (minSdk 26). Printer thermal 58 mm, mati paksa saat transaksi berjalan, dan pemulihan antarperangkat belum diuji pada perangkat fisik, jadi uji dahulu di perangkat warung sebelum dipakai untuk penjualan nyata.

Identitas publik memakai [konfigurasi merek](assets/brand/identity.json). Lihat [cara menyiapkan logo dan menjaga pembaruan dari 1.8.5](docs/merek.md).

## Status & Distribusi

- **Untuk siapa:** warung, kedai bakso, dan UMKM yang butuh kasir luring sederhana. Tanpa akun, tanpa iklan, dan transaksi tetap bisa berjalan tanpa internet.
- **Fungsi kasir** mode layanan (dine-in/bungkus/delivery), split payment, catatan per item, voucher, bahan & resep (stok bahan terpotong per porsi), produksi & susut, barcode produk + cetak label Code128 (tanpa pemindai kamera), tombol Uang Pas di pembayaran tunai, persetujuan PIN pemilik untuk void/refund di atas Rp 100.000, laporan, ekspor akuntansi CSV, backup ZIP.
- **Yang sudah diperiksa CI:** label aplikasi, ID paket, versi, izin per varian (offline tanpa jaringan, updates dengan INTERNET dan REQUEST_INSTALL_PACKAGES), keselarasan 16 KB, berkas `LICENSE` di dalam APK, serta build offline tanpa kode cloud. Kunci penandatanganan tidak pernah masuk repo; APK rilis ditandatangani lewat GitHub Actions dengan secrets pemilik (`rilis-bertanda-tangan.yml`).
- **Belum diuji pada perangkat fisik:** printer thermal 58 mm ESC/POS melalui Bluetooth, mati paksa saat transaksi, pemulihan data antarperangkat, dan pemasangan di berbagai merek HP serta tablet.
- **Asal kode:** fork [Open POS](https://github.com/onepiece92/openPOS) (MIT) yang dimodifikasi dan dilokalkan oleh Linggau AI Studio. Tidak ada pernyataan afiliasi atau dukungan resmi dari proyek asal. Tautan/ajakan ke pihak lain sudah dihapus dari UI; teks lisensi MIT dan pemberitahuan hak cipta tetap ada.

## Impor produk di HP

Buka **Katalog → Produk → ⋮ → Impor produk massal** untuk mengunduh templat atau memilih berkas Excel atau CSV. Batas per berkas 2.000 produk dan 4 MB. Untuk mengubah harga saja, gunakan **Ubah harga massal** bersama daftar harga yang diekspor dari toko yang sama. [Petunjuk dan perlindungan data](docs/rilis-1.8.7.md).

## Distribusi

Halaman publik hanya menampilkan informasi produk dan akses ke Pusat Bantuan. Penjualan belum dibuka. Templat katalog tersedia dari menu impor di aplikasi. Untuk bantuan, gunakan [Pusat Bantuan Bayo Kasir](https://cuan74468-ux.github.io/openPOS/#bantuan).

Pengguna yang sudah memasang aplikasi sebaiknya menyimpan cadangan ZIP di luar HP. Jangan mencopot aplikasi lama atau menghapus data. Pemeriksaan versi pada 1.8.5 hingga 1.8.7 memerlukan akses ke rilis publik GitHub. Jalur publik sudah ditutup. Pindah ke pemeriksa versi baru dengan sekali memasang APK resmi di atas versi lama. Lihat [panduan pembaruan dan distribusi privat](docs/pembaruan-aplikasi.md). Kasir dan data lokal tetap berfungsi.

Di **Pengaturan → Profil toko**, isi nama usaha dan pilih logo bila ada. Logo muncul pada struk layar, PDF dan hasil cetak. Teks memakai nama toko saja. Cetak ulang memakai profil terbaru.

Ketuk **Keranjang** untuk mengubah jumlah dan catatan per produk sambil melihat total. Di menu samping, pilih **Fitur usaha**. **Pintasan** membuka alat toko dan **Atur fitur** mengatur apa yang dipakai toko.

Simpan cadangan ZIP di Pengaturan dan pasang pembaruan tanpa mencopot aplikasi lama. Arsip artefak GitHub Actions berisi APK dan laporan pemeriksaan, sehingga tidak bisa langsung dipasang.

Paket Bayo Kasir seharga **Rp149.000 sekali bayar** mencakup bantuan penggunaan melalui [Pusat Bantuan di WhatsApp](https://wa.me/6283160697880) serta perbaikan dan pembaruan aplikasi secara berkala. Tidak ada langganan bulanan. Pembelian masih nonaktif sambil menunggu verifikasi Mayar dan uji pembayaran Rp1.000.

## Dokumen dan tautan

- [Menyiapkan aplikasi, memeriksa transaksi dan memulihkan data](docs/operasional.md)
- [Build dan penandatanganan](docs/build-android.md)
- Catatan rilis: [1.8.1](docs/rilis-1.8.1.md) · [1.8](docs/rilis-1.8.md) · [1.7](docs/rilis-1.7.md) · [1.6](docs/rilis-1.6.md) · [1.5 (arsip)](docs/rilis-1.5.md)
- [Masalah yang diketahui](docs/known-issues.md) · [Register BLP](docs/register-blp.md)
- [Halaman resmi](https://cuan74468-ux.github.io/openPOS/) · [Portofolio studio](https://cuan74468-ux.github.io/) · [WhatsApp](https://wa.me/6283160697880)

Acuan pemilik adalah BLP-MP-001 v1.0. Masterplan, register BLP dan bukti perangkat dikelola di Drive proyek. Catatan lama berada di `docs/arsip`. Untuk riwayat fitur upstream, lihat [dokumentasi Open POS pada revisi asal](https://github.com/onepiece92/openPOS/blob/220a38246d7d379be589b0ea51f0b6a32cb3acf5/README.md).

## Lisensi dan asal kode

Fork dari [Open POS](https://github.com/onepiece92/openPOS). Copyright (c) 2026 Open POS contributors.

Pertahankan [teks MIT dan pemberitahuan hak cipta](LICENSE) bersama seluruh salinan dan bagian substansial. Lisensi tersedia melalui Bantuan. Sertakan pula pemberitahuan pustaka dan font. Logo berasal dari pemilik produk. Tidak ada pernyataan afiliasi atau dukungan resmi dari proyek asal.
