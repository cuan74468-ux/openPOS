# Desain fitur: Catatan per item (BAKSO LEN POS)

Status: skema 20 (`order_items.item_note`) dan UI keranjang/struk.

## Tujuan
Juru masak perlu membaca permintaan pelanggan pada baris pesanan, mis.
"tanpa mie", "kuah terpisah" atau "pedas". Catatan tidak mengubah harga,
stok, pajak, atau hitungan baris lain.

## Aturan
- Catatan disimpan per baris keranjang dan per `order_items.item_note` sebagai
  snapshot; perubahan opsi di kemudian hari tidak mengubah riwayat.
- Baris dengan catatan berbeda tetap terpisah karena catatan ikut menjadi
  identitas baris (bersama produk, unit, dan modifier).
- Catatan tampil pada struk layar, PDF, ESC/POS, teks bagikan, dan detail
  pesanan. Batas UI 80 karakter; nilai disimpan setelah trim.
- Migrasi v19 → v20 hanya `addColumn` dengan default '' pada baris lama;
  pre-v12 tetap memakai jalur recreate `order_items`.
