# BAKSO LEN POS 1.8.0

Kasir Android untuk warung dan UMKM dari **Linggau AI Studio**. Versi `1.8.0+19`, basis data skema 30, Android 8 ke atas. Semua data tersimpan di HP Anda; aplikasi bekerja tanpa internet.

## Yang baru di 1.8.0

- **Bahan dan resep** — catat bahan (mis. bakso, mie, kuah), isi resep per produk beserta biaya per porsi, dan stok bahan terpotong otomatis setiap porsi terjual. Void mengembalikan stok.
- **Produksi dan susut** — catat produksi memakai resep, dan catat bahan terbuang/susut dengan alasannya.
- **Voucher dan diskon** — potong persen atau nominal, dengan minimal belanja, batas pakai, dan masa berlaku. Dipilih satu ketukan di layar pembayaran.
- **Barcode produk** — isi kode barcode/SKU produk, cari produk dengan mengetik kodenya di kasir, dan cetak label barcode Code128 (PDF). Barcode diketik manual atau ditempel; belum ada pemindai kamera.
- **Tombol Uang Pas dan nominal cepat** — di layar terima uang tunai, satu ketukan mengisi uang pas atau nominal bulat (Rp50.000, Rp100.000, dst.) dan kembalian langsung terlihat.
- **Mode layanan dan split payment** (dari 1.6) serta **persetujuan pemilik untuk void/refund di atas Rp100.000**, laporan, dan ekspor akuntansi CSV (dari 1.7) ikut disertakan.
- **Tanpa akun, tanpa iklan, tanpa izin internet**; cadangan data ke berkas (backup) tersedia di menu.

## Unduhan

- **Gratis (build GitHub):** halaman GitHub Releases repo ini — berkas `BAKSO-LEN-POS.apk`.
- **Paket resmi berbayar** (kalau sudah dibuka): aplikasi yang sama, ditandatangani resmi, berikut pembaruan 1 tahun, panduan pemasangan, dan bantuan — sekali bayar, bukan langganan. Lihat halaman resmi.

## Catatan kejujuran

- Printer thermal 58 mm Bluetooth dan pemulihan data antarperangkat **belum diuji pada semua merek HP**; uji dahulu di perangkat warung Anda.
- Aplikasi ini baru. Dasarnya proyek open source berlisensi MIT; kredit dan pemberitahuan hak cipta dipertahankan di dalam aplikasi.
- Fitur yang ditunda (layar dapur/KDS, antrean lintas perangkat, login warung lintas perangkat, sinkronisasi, langganan berulang, banyak printer) tidak disertakan dan tidak diklaim.
