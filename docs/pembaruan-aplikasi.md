# Pembaruan aplikasi Android

Mulai varian pembaruan 1.8.5 (24), kasir tetap bekerja tanpa koneksi. Pengguna versi lama menyimpan cadangan ZIP terlebih dulu dan memasang pembaruan ini satu kali secara manual di atas aplikasi lama.

## Untuk pemilik toko

- Buka **Pengaturan → Pembaruan aplikasi**. Sakelar **Cek otomatis** aktif secara bawaan dan tersimpan di HP. Jika dimatikan, gunakan **Periksa pembaruan**. Tidak ada pemberitahuan sistem ketika aplikasi tertutup.
- Saat ada versi baru, ikon pembaruan bertanda titik tampil di bagian atas Kasir ketika keranjang kosong. Selesaikan atau simpan pesanan sebelum memperbarui. Sebaiknya lakukan di luar jam ramai.
- Periksa ukuran unduhan. Ketuk **Perbarui sekarang**. Bila PIN pemilik sudah diatur, gunakan PIN pemilik. Jika Android meminta izin pemasangan dari sumber ini, buka setelan, beri izin untuk POS, lalu kembali dan lanjutkan. Anda bisa mencabutnya lewat setelan Android setelah selesai.
- POS memeriksa berkas, menyimpan ZIP lokal yang baru dan memeriksa isinya. Jika ada kendala, pemasangan dihentikan. Periksa koneksi atau ruang penyimpanan. Tidak perlu menghapus data atau mencopot aplikasi.
- Pilih **Perbarui** di pemasang Android. Buka kembali aplikasi, periksa versi, nama toko, stok, saldo dan penjualan terakhir. Cadangan sebelum pembaruan ada di daftar cadangan lokal. Simpan juga salinan terpisah jika HP rusak atau hilang.

## Privasi dan sumber

Pemeriksaan versi mengirim permintaan HTTPS tanpa akun ke API GitHub untuk rilis stabil terbaru repositori ini. GitHub dan layanan unduhannya menerima alamat IP dan informasi teknis koneksi. Permintaan tidak memuat nama toko, data transaksi, kredensial atau cadangan. Cek otomatis dibatasi sekali dalam 24 jam saat kasir dibuka, kembali aktif atau masih berjalan di depan. Pemeriksaan manual dan konfirmasi unduhan dapat dilakukan di luar jadwal. Unduhan dimulai atas tindakan pengguna.

Varian Android `updates` mengaktifkan `BLP_UPDATES=true` dengan `OPENPOS_LANGUAGE=id` dan `OPENPOS_CLOUD=false`. Android memberi izin INTERNET untuk keseluruhan aplikasi. Kode pembaruan membatasi tujuan ke rilis resmi. REQUEST_INSTALL_PACKAGES memungkinkan permintaan pemasangan melalui Android. Varian `offline` tetap tanpa kedua izin tersebut. Data toko tidak disinkronkan.

## Setiap rilis selanjutnya

1. Naikkan nama versi numerik dan kode build di pubspec dan konstanta aplikasi. Pertahankan paket serta sertifikat dan perbarui pemeriksaan APK serta acuan rilis sebelumnya. Jangan menimpa tag lama.
2. Jalankan analisis, pengujian pembaruan, kasir, cadangan dan pemeriksaan varian. Jalankan uji pembaruan dari APK stabil terakhir. Verifikasi perilaku kegagalan unduhan, data rusak, pembatalan, izin dan pesanan aktif. Uji perangkat fisik tetap dicatat terpisah.
3. Hanya setelah persetujuan pemilik untuk versi tersebut, gunakan alur penandatanganan resmi. Periksa ukuran, SHA-256, paket, versi, sertifikat dan isi APK. Publikasikan sebagai rilis stabil terbaru dengan tag `vX.Y.Z`, aset utama `Bayo-Kasir.apk` dan salinan identik `BAKSO-LEN-POS.apk` untuk 1.8.5. Periksa SHA-256 kedua unduhan. Jangan memberi nama APK pada ZIP artefak.
4. Unduh ulang dan cocokkan dengan kandidat yang diuji. Periksa dari versi sebelumnya, perbarui laman publik, dan verifikasi kembali tautan. Rilis berikutnya dikenali dari metadata GitHub tanpa perlu mengubah URL di HP. Draf, prarilis, laman HTML, dan versi yang lebih lama tidak ditawarkan.
