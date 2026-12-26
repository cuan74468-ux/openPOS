// Mengambil titik-titik tangkapan layar ASLI BAKSO LEN POS 1.8.0 untuk
// halaman landing. Dijalankan .github/workflows/tangkapan-layar.yml di
// emulator Android: aplikasi mencetak "SHOT <nama>" lalu berhenti sebentar,
// dan skrip workflow mengambil gambar layar dengan `adb exec-out screencap`.
//
// Alur: toko latihan Indonesia (Warung Musi • Latihan) -> tiga pesanan ->
// kasir, keranjang, pembayaran (Uang Pas), struk, laporan.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pos_app/features/sample_shop/presentation/setup_choice.dart';
import 'package:pos_app/main.dart' as app;

import 'support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  /// Tanda untuk skrip: gambar layar diambil sekarang, lalu tahan layar
  /// beberapa detik supaya tidak berpindah sebelum gambar tersimpan.
  Future<void> hold(WidgetTester t, String name) async {
    debugPrint('SHOT $name');
    await settle(t, 7000);
  }

  testWidgets('tangkapan layar asli warung latihan', (t) async {
    app.main();
    await settle(t, 1200);

    // ── Toko latihan Indonesia ─────────────────────────────────────────
    await tap(t, key('setup-sample'));
    final buka = find.widgetWithText(FilledButton, kOpenSampleShop);
    await waitFor(t, buka);
    await tap(t, buka);
    await waitFor(t, key('guide-offer-no'),
        timeout: const Duration(seconds: 90));
    await tap(t, key('guide-offer-no'));
    await waitFor(t, find.text('Bakso urat'));
    await settle(t, 1500);

    // ── 01: layar kasir, keranjang berisi 3 pesanan ────────────────────
    await tap(t, find.text('Bakso urat'));
    await tap(t, find.text('Mi ayam'));
    await tap(t, find.text('Pempek lenjer'));
    await waitFor(t, find.text('Keranjang (3)'));
    await settle(t, 800);
    await hold(t, '01-kasir');

    // ── 02: keranjang + total ──────────────────────────────────────────
    await tap(t, find.text('Keranjang (3)'));
    await waitFor(t, find.textContaining('Bayar'));
    await settle(t, 800);
    await hold(t, '02-keranjang');

    // ── 03: pembayaran tunai, tombol Uang Pas ──────────────────────────
    await tap(t, find.textContaining('Bayar'));
    await waitFor(t, find.text('Uang Pas'));
    await settle(t, 800);
    // Uang dari pelanggan sudah terisi tepat total saat layar dibuka, jadi
    // tanpa ini 03 dan 03b akan sama persis. Kasir mengetik 50.000 dulu
    // (kembalian tampil), lalu Uang Pas mengembalikannya ke tepat total.
    // Uang dari pelanggan sudah terisi tepat total saat layar dibuka, jadi
    // tanpa ini 03 dan 03b akan sama persis. Satu ketukan chip Rp 50.000
    // (tanpa mengetik, jadi tanpa keyboard) menampilkan kembalian; lalu
    // Uang Pas mengembalikannya ke tepat total.
    await tap(t, key('cash-quick-50000'));
    await settle(t, 700);
    await hold(t, '03-pembayaran');

    await tap(t, key('cash-exact'));
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(t, 900);
    await hold(t, '03b-uang-pas');

    final terima = find.ancestor(
        of: find.textContaining('Terima'), matching: find.byType(FilledButton));
    await tap(t, terima);

    // ── 04: struk ──────────────────────────────────────────────────────
    await waitFor(t, find.text('Struk'),
        timeout: const Duration(seconds: 60));
    await settle(t, 1200);
    await hold(t, '04-struk');

    await tap(t, find.text('Transaksi baru'));
    await waitFor(t, find.text('Bakso urat'));

    // ── 05: laporan ────────────────────────────────────────────────────
    await goTo(t, '/reports');
    await waitFor(t, find.text('Laporan'));
    await settle(t, 1500);
    await hold(t, '05-laporan');
  });
}
