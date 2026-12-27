# BAKSO LEN POS 1.8.2+21

**Untuk pembaruan dan uji lapangan.** Unduh **BAKSO-LEN-POS.apk** di bagian Assets. Simpan cadangan lewat Pengaturan terlebih dahulu. Buka berkas di HP yang sama dan pilih **Perbarui** tanpa mencopot aplikasi lama. Jika Android meminta aplikasi lama dihapus, batalkan dan periksa berkas yang diunduh. Sesudah pembaruan, cek nama usaha, produk, transaksi terakhir dan saldo kas.

## Yang berubah

- **Katalog** menampilkan minimal dua kolom. Pilih Tampilan di samping pencarian untuk beralih ke daftar mendatar. Pilihan tersimpan setelah aplikasi ditutup.
- **Usaha kuliner baru** langsung mendapat pencatatan stok, bahan dan resep, satuan serta harga pokok dan laba. Toko lama tetap memakai pengaturan sebelumnya. Jika stok mati, ada pengingat satu kali. Periksa jumlah stok sebelum mengaktifkannya.
- **Pengaturan → Fitur usaha** menampilkan status dan pintasan untuk varian dan toping, foto produk, voucher, riwayat cetak, produksi dan susut. Persetujuan pemilik tetap berlaku. Pilih produk beresep untuk produksi dan bahan untuk mencatat susut.
- **Foto produk** berasal dari galeri di HP. Jika tidak ada foto atau berkasnya hilang, kartu menampilkan ikon. Empat gambar contoh buatan AI hanya digunakan untuk produk latihan.

## Hasil pengujian

Katalog dua kolom diperiksa pada 360 dan 412 dp dengan skala teks 100% dan 200%. Pemasangan di atas 1.8.1 tanpa mencopot aplikasi, pengaturan toko lama dan pembuatan toko baru lulus di emulator Android 13. [Hasil pengujian dan build](https://github.com/cuan74468-ux/openPOS/actions/runs/52122914134).

Uji lapangan tetap diperlukan di HP fisik, termasuk cetak Bluetooth 58 mm dan pemulihan cadangan antar-HP. Penjualan belum dibuka.

## Integritas APK

- Berkas `BAKSO-LEN-POS.apk` berukuran **93.231.257 byte** (93231257 byte).
- SHA-256 APK `b8698c877108957054dd366fd064be88f00bbf1cbb185647a76a765f370ce793`
- SHA-256 sertifikat `ceca1412427ea566b9837c03e60f7314a8a41b211f795636ea14b39f0db70aa4` sama dengan versi 1.8.0 dan 1.8.1.
- Paket `id.linggauai.kasirumkm`, versi 1.8.2, kode 21, minimal Android 8, skema data 30. Tanpa izin INTERNET dan ACCESS_NETWORK_STATE.
