# BAKSO LEN POS 1.7.0 — catatan rilis

Dirilis lewat PR #15. Basis data naik dari skema 22 ke 26.

## Yang baru

- **Persetujuan pemilik untuk void dan refund** — transaksi di atas **Rp 100.000** per transaksi wajib PIN pemilik (ambang dapat diubah di Pengaturan). Setiap void/refund wajib mencatat alasan, penyetuju, dan masuk audit log serta laporan. Transaksi di bawah ambang boleh dilakukan staf.
- **Staf dan peran** — `settings` dan `staff` (skema 23): PIN ber-salt, peran pemilik/staf.
- **Tabel persetujuan** (skema 24): `approvals`.
- **Laporan operasional** — ringkasan per mode layanan (dine-in/bungkus/delivery) dan daftar persetujuan void/refund.
- **Ekspor akuntansi CSV** — jurnal umum: debit per baris pembayaran, kredit penjualan dan pajak.
- **Perbaikan D5** — kolom `order_items.inclusive_tax` per baris (skema 25): pembagian pajak pada laporan produk terlaris tidak lagi salah ketika satu penjualan mencampur pajak sudah termasuk dan pajak ditambahkan.
- Skema 26 menutup batch 1.7.

## Catatan

- Semua data tetap tersimpan di perangkat; build offline tidak memuat izin INTERNET.
- Belum ada uji perangkat fisik untuk printer thermal 58 mm dan pemulihan antarperangkat.
