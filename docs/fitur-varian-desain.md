# Desain fitur: Varian produk (BAKSO LEN POS)

Status: DRAF DESAIN — tahap pertama fitur varian. Implementasi UI, migrasi,
dan generated code menyusul di PR berikutnya pada branch yang sama.

## Tujuan
Warung bisa menjual satu produk dengan pilihan varian, mis. bakso urat
"Kecil / Besar" atau es teh "Poci / Gelas", dengan beda harga per varian.
Referensi perilaku: POS referensi web (umkm-juara-pos) — dipadatkan agar
cocok untuk offline-first Drift, bukan salinan tabel Supabase.

## Skema (2 tabel baru, schemaVersion 16 → 17)

### `product_variant_groups`
| Kolom | Tipe | Catatan |
| --- | --- | --- |
| id | int PK auto | |
| productId | int FK products.id | hapus produk → ikut terhapus (cascade via FK) |
| name | text | "Ukuran", "Level Pedas" |
| isActive | bool, default true | sembunyikan tanpa hapus |

### `product_variant_options`
| Kolom | Tipe | Catatan |
| --- | --- | --- |
| id | int PK auto | |
| groupId | int FK product_variant_groups.id | |
| name | text | "Kecil", "Besar" |
| priceDelta | real, default 0.0 | boleh negatif; ditambahkan ke harga dasar |
| isActive | bool, default true | |

## Perilaku di kasir
1. Produk tanpa grup varian aktif → perilaku lama, tidak berubah.
2. Produk dengan grup varian → pemilihan varian wajib (satu opsi per grup)
   sebelum masuk keranjang.
3. Harga efektif = `products.price` + Σ `priceDelta` opsi terpilih.
4. Snapshot: nama grup+opsi dicatat di order item (prinsip yang sama dengan
   `product_name` snapshot) supaya struk, laporan, dan HPP tetap benar
   walau varian lama diubah/dihapus. Detail kolom ditentukan saat PR UI.
5. Stok tetap per produk (varian tidak memecah stok) — sederhana dulu.

## Rencana implementasi (PR lanjutan)
1. Daftarkan kedua tabel di `app_database.dart`, bump `currentSchemaVersion`
   ke 17, tambah step migrasi `if (from < 17)`.
2. Generate `app_database.g.dart` via build_runner di cloud CI/workspace
   (generated file ikut di-commit; CI tidak menjalankan build_runner).
3. UI kasir: pemilih varian + harga efektif; snapshot ke `order_items`.
4. Tambah case versi 17 di `test/drift/migration_test.dart`.

## Di luar lingkup PR ini
- Modifier/toping: PR terpisah (langkah 2 plan).
- Stok per varian, varian berlapis (matrix), resep per varian: tidak dulu.

## Batasan
- Tidak menyentuh `LICENSE`/atribusi; tidak ada perubahan rilis/tag/Release.
- Build hanya lewat CI GitHub; tidak ada build lokal.
