## BAKSO LEN POS 1.8.5 untuk Android

**Pembaruan berikutnya bisa dimulai dari dalam aplikasi.** Transaksi, stok dan laporan tetap berfungsi tanpa internet.

### Pengguna 1.8.4 dan sebelumnya

Simpan cadangan ZIP lewat Pengaturan, unduh `BAKSO-LEN-POS.apk` di HP yang sama dan pilih **Perbarui**. Jangan menghapus aplikasi lama. Cek nama toko, saldo, stok dan transaksi terakhir setelah memasang.

### Mulai 1.8.5

- Di **Pengaturan → Pembaruan aplikasi**, gunakan **Periksa pembaruan** atau matikan **Cek otomatis**. Secara bawaan, POS mengecek paling sering sekali sehari saat kasir aktif. Pemberitahuan ada di dalam aplikasi.
- Saat versi baru tersedia, simpan atau selesaikan pesanan dahulu. Pilih **Perbarui sekarang** untuk mengunduh. PIN pemilik berlaku jika sudah diatur.
- Android mungkin meminta izin pemasangan dari POS. Anda tetap menentukan apakah pembaruan dipasang. Sebelum membuka pemasang, POS memeriksa berkas, sertifikat dan paket, membuat ZIP lokal serta membaca ulang isinya. Jika gagal, pemasangan berhenti.
- Dua izin tambahan adalah INTERNET untuk pemeriksaan versi dan unduhan serta REQUEST_INSTALL_PACKAGES untuk meminta pemasangan. GitHub menerima alamat IP dan informasi teknis saat terhubung. Data toko dan cadangan tetap di perangkat.

### Berkas dan pengujian

- `BAKSO-LEN-POS.apk` · 94.640.861 byte · Android 8 ke atas
- `id.linggauai.kasirumkm` · versi 1.8.5 (24) · skema 30
- SHA-256 APK · `1bee0a3c537bfc44dee3023270bcdfc50c7f1bcfa9825dc4551beaff20926415`
- SHA-256 sertifikat · `ceca1412427ea566b9837c03e60f7314a8a41b211f795636ea14b39f0db70aa4`
- [Kode](https://github.com/cuan74468-ux/openPOS/commit/f4905c205dc49540eaf41d16ecad1d4203e4880e) · [Uji APK resmi dari 1.8.4](https://github.com/cuan74468-ux/openPOS/actions/runs/52408340417) · [Simulasi pembaruan dalam aplikasi dengan dua APK debug](https://github.com/cuan74468-ux/openPOS/actions/runs/52413427062)

Pengujian menggunakan emulator Android 13. Uji perangkat fisik dan printer masih diperlukan. Penjualan komersial belum dibuka.
