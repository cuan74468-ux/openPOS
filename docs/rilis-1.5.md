# Catatan kandidat internal 1.5.0+16

Per 22 Desember 2026. Belum ada izin publikasi.

| Versi | Identitas Android | Keputusan |
|---|---|---|
| Kasir UMKM 1.3.0+14 | com.brandbuilder.openpos | Paket terdahulu. Data berada di ruang aplikasi yang berbeda. |
| Kasir UMKM 1.4.0+15 | id.linggauai.kasirumkm | Acuan 4c083ae. APK tanpa tanda tangan terverifikasi dari CI 50805991395. |
| BAKSO LEN POS 1.5.0+16 | id.linggauai.kasirumkm | Tetap memakai ID versi 1.4. Pembaruan memerlukan sertifikat yang sesuai. |

ID usulan `id.linggauai.baksolenpos` membuat instalasi terpisah lagi dan memerlukan persetujuan serta uji pemindahan data. Biarkan namespace Android dan kelas aktivitas lama. Jangan mencopot versi 1.3. Uji ekspor ZIP sumber dan pemulihan pada perangkat kosong lebih dulu. Belum ada bukti migrasi silang di perangkat fisik.

- Logo asli dipakai untuk peluncur, layar pembuka dan identitas antarmuka. Warna aksi #E50914, teks gelap #151515, teks tombol #FFFFFF. Warna teks aksen menyesuaikan latar.
- Kaki struk grafis memuat simbol monokrom. Nama toko dan nilai pesanan berasal dari data toko.
- Draf halaman layanan hanya memuat konsultasi dan portofolio. APK tidak diterbitkan.
- Skema basis data 16, dependensi terkunci dan lisensi MIT dipertahankan.

Sebelum digunakan, periksa penandatanganan lokal, pembaruan di HP dan tablet, printer 58 mm, mati paksa, pemulihan antargawai dan rekonsiliasi pilot. Kembali ke kode 4c083ae hanya pada lingkungan uji dengan salinan data yang kompatibel. Jangan menurunkan versi pada data aktif.
