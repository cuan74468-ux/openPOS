# Identitas produk

Ubah nama dan penerbit di `assets/brand/identity.json`. Jalankan `python3 tool/merek.py` dari akar proyek, lalu tinjau perubahan dan jalankan `flutter gen-l10n`. Perintah `python3 tool/merek.py --check` memeriksa konsistensi tanpa menulis berkas. Gunakan nama yang tidak sama dengan nama penerbit atau teks umum di antarmuka. Periksa tampilan pada 360 dan 412 dp, termasuk skala teks 200%.

Untuk mengganti gambar, gunakan simbol persegi 1024 × 1024 dan logo mendatar 1344 × 756 di `assets/brand/`. Sesuaikan area aman dan margin sesuai gambar baru di `tool/ikon_merek.sh`. Jalankan `flutter pub get --enforce-lockfile`, lalu `bash tool/ikon_merek.sh` dengan ImageMagick 7. Periksa ikon normal, adaptif dan monokrom. Aset tidak dimuat dari jaringan.

Nama aplikasi terlihat di Android, penyiapan, menu, bantuan dan pengaturan. Nama di kepala kasir dan identitas struk tetap milik toko. Pemberitahuan hak cipta, lisensi komponen, ID paket, identitas penerbit sertifikat, data dan versi skema tetap dipertahankan.

## Pembaruan dari 1.8.5

Nama berkas untuk pembaruan adalah kontrak teknis, terpisah dari label produk. Klien 1.8.5 masih mencari `BAKSO-LEN-POS.apk` di rilis stabil terbaru. Siapkan satu APK bertanda tangan dengan nama `Bayo-Kasir.apk`. Untuk setiap rilis stabil selama 1.8.5 didukung, unggah juga salinan identik dengan nama lama. Cocokkan ukuran, isi dan SHA-256 kedua aset sebelum menerbitkan. Arahkan situs ke nama baru setelah unduhan publik diverifikasi.

Klien 1.8.6 memilih nama baru, menolak nama duplikat atau dua aset dengan ukuran atau SHA-256 berbeda, dan tetap mengenali metadata lawas hingga 1.8.5. Hanya paket, versi, sertifikat dan berkas resmi yang lolos pemeriksaan yang diteruskan ke Android dengan persetujuan pengguna. Untuk membatalkan kandidat, pertahankan rilis dan situs sebelumnya. Setelah publikasi, perbaikan memakai nomor versi yang lebih tinggi. Jangan hapus data toko atau menandatangani ulang dengan kunci lain.
