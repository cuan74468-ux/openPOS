# Desain fitur: Penambah / topping (BAKSO LEN POS)

Status: data layer (skema 18), pemilih kasir (skema 19: snapshot
`order_items.modifier_snapshot`), dan catatan per item (skema 20:
`order_items.item_note`). Struk dan riwayat membaca snapshot nama opsi dan
catatan yang tersimpan.

## Tujuan
Warung bakso menjual satu produk dengan tambahan berbayar: "Telur +3.000",
"Bakso tambahan +5.000", "Tanpa sayur -1.000". Sekarang kasir harus menaikkan
harga secara manual atau membuat produk baru untuk setiap kombinasi.

## Beda dari varian (skema 17)
| | Varian | Penambah |
|---|---|---|
| Wajib dipilih | ya, satu opsi per grup | tidak |
| Boleh tanpa pilihan | tidak | ya |
| Jumlah opsi terpilih | satu per grup | bebas |
| Memecah stok | tidak | tidak |

Keduanya memakai pola skema yang sama: grup milik satu produk, opsi milik grup,
`priceDelta` per opsi.

## Skema (versi 18, 19, dan 20)
- Skema 19 menambah `order_items.modifier_snapshot` (JSON nama/harga opsi) agar struk dan riwayat tetap benar walau opsi diubah atau dihapus.
- Skema 20 menambah `order_items.item_note` untuk catatan per item; catatan juga menjadi bagian identitas baris keranjang.
- `product_modifier_groups` — `id`, `product_id` → `products.id`, `name`,
  `is_active` (default 1). Index `idx_modifier_groups_product`.
- `product_modifier_options` — `id`, `group_id` → `product_modifier_groups.id`,
  `name`, `price_delta` (default 0), `is_active` (default 1).
  Index `idx_modifier_options_group`.

Migrasi: `if (from < 18)` membuat dua tabel dan dua index. `m.createTable`
tidak membuat index `@TableIndex`, jadi keduanya dipanggil eksplisit —
pelajaran dari v17.

## Aturan harga dan struk
- Harga efektif satu baris = harga dasar produk + Σ `price_delta` opsi terpilih.
  Dihitung sekali saat item masuk keranjang, lalu disimpan di
  `order_items.unit_price` seperti baris biasa.
- Nama baris = nama produk + nama opsi terpilih, digabung dengan ", " supaya
  struk dan dapur tetap terbaca tanpa kolom baru (sama seperti varian).
- Stok tetap per produk: satu porsi dengan telur memakai satu porsi stok.

## Kurung lingkup
- Tanpa kolom `min_select` / `max_select` di grup: satu grup penambah selalu
  bebas. Kalau warung butuh "pilih tepat 2", itu fitur tersendiri.
- Grup penambah terikat satu produk. Grup bersama antar-produk (satu "Topping"
  untuk semua menu) belum ada; bisa ditambah kemudian tanpa membongkar skema.
- `eraseAllData` (factory reset) menghapus opsi dulu, lalu grup, sebelum
  `products` — anak sebelum induk.
