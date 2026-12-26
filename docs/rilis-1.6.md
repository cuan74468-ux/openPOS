# BAKSO LEN POS 1.6.0 — catatan rilis

Dirilis lewat PR #14 (merge 24 Desember 2026). Basis data naik dari skema 20 ke 22.

## Yang baru

- **Mode layanan pesanan** — setiap pesanan bisa ditandai *Dine-in*, *Bungkus*, atau *Delivery* (`orders.service_mode`, skema 21). Laporan bisa memisahkan hasil per mode layanan.
- **Split payment** — satu transaksi bisa dibayar dengan lebih dari satu metode (mis. tunai sebagian + QRIS sebagian). Baris pembayaran disimpan di tabel `order_payments` (skema 22), dan laporan kas per metode membaca tabel itu.
- **Katalog produk dua kolom** di layar HP supaya lebih banyak produk terlihat tanpa menggulir.
- **Nama usaha tampil di header kasir**; merek BAKSO LEN POS hanya di sidebar. Kredit **Linggau AI Studio** di footer kasir.

## Catatan

- Catatan per item keranjang dan nota ikut tersedia (skema 20, PR #13).
- Dasar kode tetap proyek open source berlisensi MIT; teks lisensi dan pemberitahuan hak cipta dipertahankan di aplikasi dan APK.
- Belum ada uji perangkat fisik untuk printer thermal 58 mm dan pemulihan antarperangkat.
