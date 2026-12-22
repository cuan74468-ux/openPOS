# Catatan rilis — Kasir UMKM 1.3.0+14 (tag `v1.3.0-14-id`)

**Kasir UMKM adalah Open POS versi Bahasa Indonesia untuk warung, kedai, dan lapak UMKM.**
Berjalan penuh tanpa internet: tanpa akun, tanpa langganan, tanpa iklan, dan tanpa izin `INTERNET`.
Kode sumber asli: [onepiece92/openPOS](https://github.com/onepiece92/openPOS) (lisensi MIT).

## Isi rilis ini

- **Antarmuka Bahasa Indonesia** untuk alur kasir, penyiapan toko, produk, pembayaran, struk, dan laporan (1.211 pesan terjemahan pada 113 berkas aplikasi).
- **Format Indonesia**: Rupiah dengan titik ribuan dan koma pecahan (`Rp 30.000,00`), tanggal `21/12/2026` dan jam 24 jam pada struk, riwayat, cadangan, serta laporan.
- **Perbaikan layar kecil**: formulir panjang bisa digulir, tata letak diuji pada lebar 320–360 piksel dan ukuran teks 200%.
- **Pesanan tersimpan**: buka kembali pesanan dengan ketukan ganda tanpa isi ganda ke keranjang; ubah nama pesanan tanpa kehilangan info meja.
- **Printer termal**: 58 mm dan 80 mm (ESC/POS), Bluetooth Klasik maupun BLE, termasuk halaman uji cetak.
- **Ekspor dan cadangan**: impor/ekspor CSV, cadangan basis data lokal, dan tutup kas.
- **Varian offline**: build tanpa izin `INTERNET` dan `ACCESS_NETWORK_STATE`, sehingga aplikasi tidak bisa mengirim data ke mana pun.

## Detil teknis

| Butir | Nilai |
| --- | --- |
| Versi | `1.3.0+14` |
| ID paket | `com.brandbuilder.openpos` |
| Minimum Android | 8 (API 26) |
| Target API | 36 |
| ABI | arm64-v8a, armeabi-v7a, x86_64 |
| Ukuran APK | sekitar 41 MB |
| Izin internet | tidak ada |
| Lisensi | MIT — Copyright (c) 2026 Open POS contributors |

## Cara memasang di HP Android

1. **Unduh APK** dari aset rilis ini (`Kasir-UMKM.apk`). Simpan di HP.
2. **Izinkan pemasangan dari sumber tidak dikenal**, karena berkas ini tidak berasal dari Play Store. Di Android: Setelan → Aplikasi → akses khusus → Pasang aplikasi tidak dikenal, aktifkan untuk browser atau pengelola berkas yang dipakai.
3. **Buka aplikasi**, pilih **Atur toko saya**, tentukan mata uang Indonesia, lalu coba satu transaksi uji dengan mode pesawat aktif untuk memastikan semuanya berjalan tanpa internet.

Perangkat uji disarankan: Android 8 ke atas tanpa Open POS terpasang. Paket ini memakai ID aplikasi yang sama dengan versi Play Store, jadi tanda tangan berbeda akan ditolak saat memasang. Jangan menghapus aplikasi berisi data usaha hanya untuk mengatasi benturan tersebut.

## Verifikasi berkas

- SHA-256 `Kasir-UMKM.apk` tercantum pada aset `Kasir-UMKM.apk.sha256` di halaman rilis ini.
- Sidik jari sertifikat penandatangan ada pada aset `tanda-tangan.txt`.
- `LICENSE` disertakan di dalam APK dan di aset rilis.

## Atribusi dan lisensi

Rilis ini adalah terjemahan Bahasa Indonesia dari Open POS dan bukan rilis resmi proyek Open POS.
Nama produk, kredit, dan pemberitahuan hak cipta asli dipertahankan sesuai lisensi MIT.
Sertakan salinan `LICENSE` beserta pemberitahuan hak cipta saat membagikan aplikasi ini.

- Kode sumber asli: https://github.com/onepiece92/openPOS
- Lisensi MIT: https://github.com/onepiece92/openPOS/blob/main/LICENSE
- Kode sumber versi Indonesia: https://github.com/cuan74468-ux/openPOS/tree/l10n-id

## Bantuan dan jasa penyiapan

Linggau AI Studio membantu penyiapan aplikasi, pemilihan printer termal, penghubungan printer yang sudah dimiliki, dan pelatihan kasir.
WhatsApp 0831 6069 7880 · https://github.com/cuan74468-ux/openPOS
