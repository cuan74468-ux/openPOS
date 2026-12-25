# Register BLP kanonik

Diperbarui 23 Desember 2026 setelah PR #10 di-merge. Penomoran mengikuti register masterplan; varian dan modifier adalah dua item BLP-11.

| BLP | Pekerjaan | Status di main | Bukti |
| --- | --- | --- | --- |
| BLP-01 | Identitas BAKSO LEN POS | Selesai di kode | PR #1; `applicationId` tetap `id.linggauai.kasirumkm` |
| BLP-02 | Tampilan dan struk offline | Sebagian | PR #1; uji printer 58 mm dan pemulihan belum ada bukti perangkat |
| BLP-03 | Rupiah dan lokal | Selesai di kode | PR #2 |
| BLP-04 | Jam perangkat dan area sentuh kasir | Selesai di kode | PR #1, #2 |
| BLP-05 | Pilihan bahasa Indonesia | Selesai di kode | PR #2; CI `l10n-id` |
| BLP-06 | Baseline dan legal | Sebagian | Atribusi MIT; belum ada bukti gerbang legal |
| BLP-07 | Transaksi dan stok | Sebagian | Implementasi awal; belum ada bukti pilot |
| BLP-08 | Printer dan struk | Sebagian | Struk ada; printer belum diuji lintas perangkat |
| BLP-09 | Stabilisasi kasir | Sebagian | CI hijau; defect lapangan belum diverifikasi |
| BLP-10 | Data dan pemulihan | Belum mulai | Ekspor ZIP ada di kode; belum ada bukti restore perangkat |
| BLP-11 | Varian dan modifier/toping | Selesai di kode, belum dirilis | PR #8, PR #10, PR #12; snapshot skema 19 |
| BLP-12 | Catatan per item | Selesai di kode, belum dirilis | PR #13; skema 20, catatan keranjang + nota |
| BLP-13 | Mode layanan | Selesai di kode, belum dirilis | PR batch 1.6: skema 21, `orders.service_mode` (dine-in/bungkus/delivery) |
| BLP-14 | Split payment | Selesai di kode, belum dirilis | PR batch 1.6: skema 22, `order_payments`, laporan kas per metode baca tabel pembayaran |
| BLP-15 | Laporan operasional | Selesai di kode, belum dirilis | PR batch 1.7: laporan per mode layanan dan persetujuan void/refund; perbaikan D5 (skema 25, `order_items.inclusive_tax`) |
| BLP-16 | Keamanan staf dan persetujuan | Selesai di kode, belum dirilis | PR batch 1.7: skema 23 `settings` + `staff` (PIN ber-salt, peran), skema 24 `approvals`; ambang default 100000 di tabel settings, bisa diubah pemilik; setiap void/refund wajib alasan + penyetuju + audit log |
| BLP-17 | Ekspor akuntansi | Selesai di kode, belum dirilis | PR batch 1.7: ekspor jurnal umum CSV (debit per baris pembayaran, kredit penjualan + pajak) |
| BLP-18 | Produksi dan resep | Selesai di kode, belum dirilis | PR batch 1.8: skema 27 `ingredients` + `recipe_items`, skema 28 `production_entries`; bahan dipotong per porsi saat jual, produksi memakai resep, waste wajib alasan |
| BLP-23 | Voucher | Selesai di kode, belum dirilis | PR batch 1.8: skema 29 `vouchers` + `voucher_redemptions`; pengurangan diskon, batas pakai, masa berlaku, pemilih satu ketukan di pembayaran |
| BLP-24 | Barcode | Selesai di kode, belum dirilis | PR batch 1.8: skema 30 `products.barcode`; cari produk dari kode atau SKU di kasir; cetak label Code128 PDF; tanpa kamera (R12) |
| BLP-25 | Antrean / KDS | Ditunda | R15 (v2.7/3.1): KDS di-pause, fitur butuh sinkronisasi antar perangkat ditunda; skema K3 berakhir di 30 |
| BLP-19 | Build, signing, rilis | Tertahan | Belum ada release/tag; kunci tidak pernah dibuka |
| BLP-20 | Pilot lapangan | Belum mulai | Tidak ada bukti uji |
| BLP-21 | Handover dan layanan | Belum mulai | Harga dan paket belum ditetapkan |
| BLP-22 | Dokumentasi canonical | Sebagian | Dokumen ini; bukti uji dan register Drive belum terisi |

## Keputusan yang didelegasikan

- **PR #10:** di-merge ke `main` setelah CI hijau; penomoran mengikuti register ini.
- **Application Id:** tetap `id.linggauai.kasirumkm` agar pembaruan pengguna tidak terputus; rename ke `id.linggauai.baksolenpos` memerlukan uji migrasi tersendiri.
- **Publikasi:** ditahan. Landing, Pages, release, tag, dan tautan unduhan belum dipublikasikan sampai APK terbukti tersedia; tautan unduhan 404 tidak boleh dijanjikan.
- **Drive:** folder `02 Register pekerjaan` dan `04 Bukti pengujian` masih kosong; register ini menjadi draf sumber sebelum diunggah atau diisi manual.
