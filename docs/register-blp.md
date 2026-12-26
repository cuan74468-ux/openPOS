# Register BLP kanonik

Diperbarui 25 Desember 2026 setelah PR #14–#16 di-merge ke `main` (PR #16 = `41c4ede`) dan cut rilis 1.8.0 disiapkan. Penomoran mengikuti register masterplan; varian dan modifier adalah dua item BLP-11.

| BLP | Pekerjaan | Status di main | Bukti |
| --- | --- | --- | --- |
| BLP-01 | Identitas BAKSO LEN POS | Selesai di kode | PR #1; `applicationId` tetap `id.linggauai.kasirumkm` |
| BLP-02 | Tampilan dan struk offline | Sebagian | PR #1; uji printer 58 mm dan pemulihan belum ada bukti perangkat |
| BLP-03 | Rupiah dan lokal | Selesai di kode | PR #2 |
| BLP-04 | Jam perangkat dan area sentuh kasir | Selesai di kode | PR #1, #2 |
| BLP-05 | Pilihan bahasa Indonesia | Selesai di kode | PR #2; CI `l10n-id` |
| BLP-06 | Baseline dan legal | Sebagian | Atribusi MIT dipertahankan; tautan/ajakan pihak lain dihapus dari UI (cut 1.8.0); belum ada bukti gerbang legal |
| BLP-07 | Transaksi dan stok | Sebagian | Implementasi awal; belum ada bukti pilot |
| BLP-08 | Printer dan struk | Sebagian | Struk ada; printer belum diuji lintas perangkat |
| BLP-09 | Stabilisasi kasir | Sebagian | CI hijau; defect lapangan belum diverifikasi |
| BLP-10 | Data dan pemulihan | Sebagian | Ekspor ZIP dan backup ada di kode; belum ada bukti restore perangkat |
| BLP-11 | Varian dan modifier/toping | Tidak dipakai di alur jual | PR #8, #10, #12; skema 12–14 membuang varian/modifier karena tak pernah sampai ke alur penjualan. Jangan diklaim di landing |
| BLP-12 | Catatan per item | Selesai di kode, ikut 1.6+ | PR #13; skema 20, catatan keranjang + nota |
| BLP-13 | Mode layanan | Selesai di kode, ikut 1.6+ | PR #14: skema 21, `orders.service_mode` (dine-in/bungkus/delivery) |
| BLP-14 | Split payment | Selesai di kode, ikut 1.6+ | PR #14: skema 22, `order_payments`, laporan kas per metode baca tabel pembayaran |
| BLP-15 | Laporan operasional | Selesai di kode, ikut 1.6+ | PR #15: laporan per mode layanan dan persetujuan void/refund; perbaikan D5 (skema 25, `order_items.inclusive_tax`) |
| BLP-16 | Keamanan staf dan persetujuan | Selesai di kode, ikut 1.6+ | PR #15: skema 23 `settings` + `staff` (PIN ber-salt, peran), skema 24 `approvals`; ambang default 100000 di tabel settings, bisa diubah pemilik; setiap void/refund wajib alasan + penyetuju + audit log |
| BLP-17 | Ekspor akuntansi | Selesai di kode, ikut 1.6+ | PR #15: ekspor jurnal umum CSV (debit per baris pembayaran, kredit penjualan + pajak) |
| BLP-18 | Produksi dan resep | Selesai di kode, ikut 1.8.0 | PR #16: skema 27 `ingredients` + `recipe_items`, skema 28 `production_entries`; bahan dipotong per porsi saat jual, produksi memakai resep, waste wajib alasan |
| BLP-19 | Build, signing, rilis | Cut 1.8.0 disiapkan | Branch `rilis/1.8.0`: bump `1.8.0+19`, catatan rilis 1.6–1.8, landing baru + `check_landing.cjs` diperkuat, workflow `rilis-bertanda-tangan.yml` (4 secrets pemilik), `tangkapan-layar.yml` + PNG asli. Tag `v1.8.0`, Release, dan Pages menyusul setelah CI hijau |
| BLP-20 | Pilot lapangan | Belum mulai | Tidak ada bukti uji |
| BLP-21 | Handover dan layanan | Sebagian | Harga ditetapkan R17: Gratis · Rp29.000 early-bird 30 hari · Rp49.000 · Rp79.000 Pemilik 2 outlet; tombol beli landing nonaktif sampai uji Rp1.000 lulus |
| BLP-22 | Dokumentasi kanonik | Sebagian | Dokumen ini; bukti uji dan register Drive belum terisi |
| BLP-23 | Voucher | Selesai di kode, ikut 1.8.0 | PR #16: skema 29 `vouchers` + `voucher_redemptions`; pengurangan diskon, batas pakai, masa berlaku, pemilih satu ketukan di pembayaran |
| BLP-24 | Barcode | Selesai di kode, ikut 1.8.0 | PR #16: skema 30 `products.barcode`; cari produk dari kode atau SKU di kasir; cetak label Code128 PDF; tanpa kamera (R12) |
| BLP-25 | Antrean / KDS | Ditunda | R15: KDS di-pause, fitur yang butuh sinkronisasi antarperangkat ditunda; skema berakhir di 30 |

## Keputusan yang didelegasikan

- **PR #10:** di-merge ke `main` setelah CI hijau; penomoran mengikuti register ini.
- **Application Id:** tetap `id.linggauai.kasirumkm` agar pembaruan pengguna tidak terputus; rename ke `id.linggauai.baksolenpos` memerlukan uji migrasi tersendiri.
- **Publikasi (R17, 25 Des 2026):** diskopkan satu rilis `v1.8.0` (1.8.0+19, skema 30), satu tag, satu Release dengan aset `BAKSO-LEN-POS.apk`, GitHub Pages aktif, build gratis GitHub Releases tetap ada. Tombol beli landing nonaktif sampai uji Rp1.000 lulus.
- **Copy landing (R18, R19):** bahasa warung tanpa jargon teknis di teks utama; istilah teknis hanya di catatan kecil paling bawah; tanpa overclaim dan tanpa mengklaim fitur yang ditunda atau varian/modifier.
- **Drive:** folder `02 Register pekerjaan` dan `04 Bukti pengujian` masih kosong; register ini menjadi draf sumber sebelum diunggah atau diisi manual.
