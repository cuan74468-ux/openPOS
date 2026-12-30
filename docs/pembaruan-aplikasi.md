# Pembaruan Bayo Kasir untuk Android

## Pemilik toko

**Dari 1.8.7 atau versi lebih lama** simpan cadangan ZIP di luar HP, lalu ambil APK resmi melalui akses yang diberikan penjual. Pasang sekali di atas aplikasi lama. Pilih **Perbarui**. Jika Android meminta mencopot aplikasi, batalkan dan hubungi bantuan. Pemeriksa lama menggunakan rilis GitHub yang sudah ditutup.

**Mulai kandidat 1.8.8** buka **Pengaturan → Pembaruan aplikasi → Periksa pembaruan**. Cek otomatis bisa dimatikan dan pilihan tersimpan di HP. Saat aktif, aplikasi memeriksa versi paling banyak sekali dalam 24 jam selama kasir di depan. Pemeriksaan manual dan konfirmasi pemasangan terpisah dari jadwal. Keranjang berisi pesanan menahan pemasangan.

1. Jika ada versi baru, selesaikan atau simpan pesanan. Gunakan akses produk pada bukti pembelian. Jika tombol portal tersedia, masuk memakai email pembelian. Jangan membayar lagi.
2. Simpan APK di folder Unduhan. Kembali ke Bayo Kasir lalu ketuk **Pilih APK**. Masukkan PIN pemilik jika sudah diatur. Beri izin pemasangan untuk Bayo Kasir jika diminta. Pilih APK melalui pemilih berkas Android. Hanya jalur di dalam aplikasi yang memberikan pemeriksaan dan cadangan otomatis ini.
3. Aplikasi memeriksa berkas dan membuat cadangan lokal. Jika gagal, pemasangan berhenti. Pilih **Perbarui** pada layar Android. Buka kembali kasir, periksa versi, toko, saldo, stok dan transaksi terakhir.

## Pemisahan akses

- Fitur kasir, database, dan pencadangan tetap lokal. Android varian updates memakai INTERNET dan REQUEST_INSTALL_PACKAGES. Varian offline tidak memiliki kedua izin ini.
- Satu GET HTTPS anonim ke GitHub Pages membaca version.json, maksimum 1 KiB. Penyedia melihat IP dan informasi teknis koneksi. Aplikasi tidak mengirim identitas pembeli, data toko, pesanan atau isi berkas. Tidak ada pengalihan atau tautan dari respons server.
- Penyedia penjualan bertanggung jawab atas pembayaran dan hak unduh. Gunakan produk digital dengan berkas privat dan portal yang memeriksa pembeli. Jangan menerbitkan APK di Pages, GitHub Releases publik, artefak publik atau Drive dengan akses umum. Pemegang salinan APK masih dapat membagikannya. Aplikasi tidak menerapkan aktivasi perangkat.
- Tanpa subdomain terverifikasi, gunakan petunjuk bukti pembelian. Hanya setelah memeriksa kepemilikan portal dan menguji akun pembeli, build dapat menyertakan BAYO_MAYAR_STORE berisi label toko publik. Aplikasi hanya membentuk alamat HTTPS portal Mayar. Kredensial, tautan email dan token tidak dimasukkan ke kode.

## Prosedur operator

1. Pertahankan paket, kunci dan skema data. Naikkan versi dan kode build di pubspec, konstanta, CI dan uji emulator. Jalankan analisis, tes kedua varian, cek izin, cadangan dan uji peningkatan dari versi stabil terakhir. Penandatanganan kandidat perlu persetujuan Ferry.
2. Sebelum penjualan, pastikan penyedia menerima berkas APK asli. Uji transaksi resmi terpisah setelah persetujuan. Transaksi gagal atau tertunda, akun lain dan sesi tanpa login harus ditolak. Uji juga tautan yang disalin, masa berlaku tautan, pengembalian dana, penggantian HP dan unduh ulang versi baru oleh pembeli lama tanpa tagihan kedua. Hentikan jika pemeriksaan akses gagal. Jangan menjanjikan WhatsApp sebelum pengiriman nyata teruji.
3. Setelah GO distribusi, unggah hanya APK terverifikasi ke produk privat. Unduh ulang sebagai pembeli. Cocokkan sertifikat, ID paket, nama versi, kode build, ukuran dan SHA-256. Pertahankan akses pembeli lama. Perbarui metadata hanya untuk APK tersebut. Jalankan `python3 tool/cek_kanal.py <lokasi-apk>`. Gunakan `available: true` hanya untuk versi yang siap diterima pelanggan. Tinjau perubahan melalui PR. Penerbitan penawaran aktif perlu menjalankan Landing Bayo Kasir dari main dengan masukan approved_sha256 yang sama. Jangan gunakan tautan unduh dalam metadata.
4. Untuk menghentikan penawaran, nonaktifkan akses ke berkas bermasalah di penyedia dan ubah available menjadi false melalui PR. Penerbitan penarikan berjalan otomatis dari main. Periksa respons publik dan waktu cache sebelum menyatakan penarikan selesai. Salinan yang sudah diterima tidak ikut terhapus. Jangan menurunkan versi di HP atau menghapus data kasir.
