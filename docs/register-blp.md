# Register BLP kanonik

Diperbarui 29 Desember 2026 untuk [1.8.7+26](rilis-1.8.7.md). Skema 30 dipertahankan. Bukti pengujian perangkat fisik tetap terpisah dari CI.

| BLP | Pekerjaan | Status di main | Bukti |
| --- | --- | --- | --- |
| BLP-01 | Identitas Bayo Kasir | Selesai di kode | PR #31, `applicationId` tetap `id.linggauai.kasirumkm` |
| BLP-02 | Tampilan dan struk offline | Sebagian | PR #31, uji printer 58 mm dan pemulihan belum ada bukti perangkat |
| BLP-03 | Rupiah dan lokal | Selesai di kode | PR #2 |
| BLP-04 | Jam perangkat dan area sentuh kasir | Selesai di kode | PR #1, #2 |
| BLP-05 | Pilihan bahasa Indonesia | Selesai di kode | PR #2; CI `l10n-id` |
| BLP-06 | Baseline dan legal | Sebagian | Atribusi MIT dipertahankan; tautan/ajakan pihak lain dihapus dari UI (cut 1.8.0); belum ada bukti gerbang legal |
| BLP-07 | Transaksi dan stok | Sebagian | Implementasi awal; belum ada bukti pilot |
| BLP-08 | Printer dan struk | Sebagian | Struk ada; printer belum diuji lintas perangkat |
| BLP-09 | Stabilisasi kasir | Sebagian | CI hijau; defect lapangan belum diverifikasi |
| BLP-10 | Data dan pemulihan | Sebagian | Ekspor ZIP dan backup ada di kode; belum ada bukti restore perangkat |
| BLP-11 | Varian dan modifier/toping | Editor dan pemilih | Edit produk, katalog dan kode barang. Varian wajib satu pilihan per kelompok, toping opsional. |
| BLP-12 | Catatan per item | Selesai di kode, ikut 1.6+ | PR #13; skema 20, catatan keranjang + nota |
| BLP-13 | Mode layanan | Selesai di kode, ikut 1.6+ | PR #14: skema 21, `orders.service_mode` (dine-in/bungkus/delivery) |
| BLP-14 | Split payment | Koreksi pembalikan | Uji split_close_test dan split_local_test mencakup kas, QRIS, retur, pembatalan, dan konfirmasi. |
| BLP-15 | Laporan operasional | Selesai di kode, ikut 1.6+ | PR #15: laporan per mode layanan dan persetujuan void/refund; perbaikan D5 (skema 25, `order_items.inclusive_tax`) |
| BLP-16 | Keamanan staf dan persetujuan | Selesai di kode, ikut 1.6+ | PR #15: skema 23 `settings` + `staff` (PIN ber-salt, peran), skema 24 `approvals`; ambang default 100000 di tabel settings, bisa diubah pemilik; setiap void/refund wajib alasan + penyetuju + audit log |
| BLP-17 | Ekspor akuntansi | Koreksi CSV | Jurnal delapan kolom, alokasi per metode serta retur, diuji melalui accounting_journal_export_test. |
| BLP-18 | Produksi dan resep | Editor dan pencatatan | Takaran, biaya bahan, produksi, susut, dan pemulihan stok. Uji recipe_stock_test. |
| BLP-19 | Build, signing, rilis | 1.8.7+26 | [PR #34](https://github.com/cuan74468-ux/openPOS/pull/34), [uji Android 13](https://github.com/cuan74468-ux/openPOS/actions/runs/52551229745) dan [catatan rilis](rilis-1.8.7.md). |
| BLP-20 | Pilot lapangan | Belum mulai | Tidak ada bukti uji |
| BLP-21 | Handover dan layanan | Sebagian | Rp149.000 sekali bayar termasuk Pusat Bantuan lewat WhatsApp, perbaikan dan pembaruan berkala. Beli nonaktif hingga verifikasi Mayar dan uji Rp1.000. |
| BLP-22 | Dokumentasi kanonik | Sebagian | Dokumen ini; bukti uji dan register Drive belum terisi |
| BLP-23 | Voucher | Pengaturan dan validasi | Pembuatan voucher dan status aktif di Pengaturan, cek ulang batas pakai saat menyimpan penjualan. |
| BLP-24 | Barcode | Selesai di kode, ikut 1.8.0 | PR #16: skema 30 `products.barcode`; cari produk dari kode atau SKU di kasir; cetak label Code128 PDF; tanpa kamera (R12) |
| BLP-25 | Antrean / KDS | Ditunda | R15: KDS di-pause, fitur yang butuh sinkronisasi antarperangkat ditunda; skema berakhir di 30 |
| BLP-26 | Pembaruan aplikasi | 1.8.5+24 | [Cek versi opsional, persetujuan dan cadangan](pembaruan-aplikasi.md). Pemasangan dari 1.8.4 masih manual. |
| BLP-27 | Impor dan ekspor produk | 1.8.7+26 | Excel, CSV, pratinjau, cadangan lokal, perubahan harga terpisah. [Uji regresi](../test/l10n/bulk_products_test.dart). |

## Keputusan yang didelegasikan

- **PR #10:** di-merge ke `main` setelah CI hijau; penomoran mengikuti register ini.
- **Application Id:** tetap `id.linggauai.kasirumkm` agar pembaruan pengguna tidak terputus; rename ke `id.linggauai.baksolenpos` memerlukan uji migrasi tersendiri.
- **Publikasi (R17, 25 Des 2026):** diskopkan satu rilis `v1.8.0` (1.8.0+19, skema 30), satu tag, satu Release dengan aset `BAKSO-LEN-POS.apk`, GitHub Pages aktif, build gratis GitHub Releases tetap ada. Tombol beli landing nonaktif sampai uji Rp1.000 lulus.
- **Distribusi 1.8.2 (27 Desember 2026)** sesuai GO Ferry untuk pembaruan dan uji lapangan. Tautan pembaruan terpisah dari pembelian. Penjualan tetap ditahan hingga uji OPPO fisik, printer Bluetooth 58 mm, pemulihan antar-HP, verifikasi Mayar dan pilot warung 30 hari selesai.
- **Distribusi 1.8.3 (28 Desember 2026)** mencakup Fitur usaha, keranjang ponsel dan perlindungan transaksi. Pemulihan riwayat pesanan memakai ZIP. Penjualan masih ditahan.
- **Distribusi 1.8.4 (28 Desember 2026)** menampilkan identitas toko pada struk. Logo opsional, lokal dan dapat dihapus. Penjualan masih ditahan.
- **Distribusi 1.8.5 (29 Desember 2026)** mencakup izin internet untuk pembaruan dan izin meminta pemasangan Android, sesuai persetujuan Ferry. Data toko tetap lokal. Penjualan masih ditahan.
- **Distribusi 1.8.6 (29 Desember 2026)** mengubah nama dan ikon produk menjadi Bayo Kasir sesuai GO Ferry. Nama dan logo struk milik toko. Salinan APK untuk 1.8.5 harus identik dengan berkas utama. Penjualan tetap ditahan.
- **Distribusi 1.8.7 (29 Desember 2026)** menambah impor produk massal dan memperjelas halaman publik untuk UMKM. Harga Rp149.000 sekali bayar. Penjualan dan pembayaran tetap ditahan sampai uji perangkat, pemulihan, pilot dan verifikasi pembayaran selesai.
- **Copy landing (R18, R19):** bahasa warung tanpa jargon teknis di teks utama; istilah teknis hanya di catatan kecil paling bawah; tanpa overclaim dan tanpa mengklaim fitur yang ditunda atau varian/modifier.
- **Drive:** folder `02 Register pekerjaan` dan `04 Bukti pengujian` masih kosong; register ini menjadi draf sumber sebelum diunggah atau diisi manual.
