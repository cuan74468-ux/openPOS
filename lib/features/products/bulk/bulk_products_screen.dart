import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/features/backup/data/snapshot_providers.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/products/bulk/catalog_import.dart';
import 'package:pos_app/features/products/bulk/product_sheet.dart';
import 'package:pos_app/features/staff/presentation/owner_pin_dialog.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

Future<void> openBulkProducts(BuildContext context,
    {bool prices = false, bool exportFirst = false}) async {
  await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) =>
          BulkProductsScreen(prices: prices, exportFirst: exportFirst)));
}

Future<List<List<String>>?> _pick() async {
  final files = await FilePicker.platform
      .pickFiles(type: FileType.custom, allowedExtensions: ['csv', 'xlsx']);
  if (files == null) return null;
  final file = files.files.single;
  final ext = file.extension?.toLowerCase();
  if (file.path == null || !['csv', 'xlsx'].contains(ext)) {
    throw const SheetError('Pilih berkas .xlsx atau .csv di HP.');
  }
  final data = File(file.path!);
  if (await data.length() > maxSheetBytes) {
    throw const SheetError(
        'Ukuran melebihi 4 MB. Pisahkan data menjadi beberapa berkas.');
  }
  return compute(_decode, (await data.readAsBytes(), ext == 'xlsx'));
}

List<List<String>> _decode((Uint8List, bool) input) =>
    readProductSheet(input.$1, excel: input.$2);
Uint8List _encode((List<List<String>>, bool) input) =>
    productFile(input.$1, excel: input.$2);

final pickProductTableProvider =
    Provider<Future<List<List<String>>?> Function()>((ref) => _pick);
final catalogBackupProvider = Provider<Future<void> Function()>(
    (ref) => ref.read(snapshotCoordinatorProvider).beforeImport);

class BulkProductsScreen extends ConsumerStatefulWidget {
  const BulkProductsScreen(
      {super.key, this.prices = false, this.exportFirst = false});
  final bool prices, exportFirst;
  @override
  ConsumerState<BulkProductsScreen> createState() => _BulkProductsScreenState();
}

class _BulkProductsScreenState extends ConsumerState<BulkProductsScreen> {
  late bool prices = widget.prices;
  bool busy = false, replace = false, done = false;
  String message = '', stage = '';
  CatalogPlan? preview;
  List<List<String>>? source;
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.exportFirst) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ref.read(featureOnProvider(Feature.csvImportExport))) {
          _export(false);
        }
      });
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void _reset() {
    source = null;
    preview = null;
    done = false;
    replace = false;
    message = '';
  }

  Future<void> _run(String label, Future<void> Function() work) async {
    if (busy) return;
    setState(() {
      busy = true;
      stage = label;
      message = '';
    });
    try {
      await work();
    } on SheetError catch (e) {
      message = e.message;
    } catch (_) {
      message =
          'Proses gagal. Periksa berkas, izin penyimpanan dan ruang kosong di HP.';
    } finally {
      if (mounted) {
        setState(() => busy = false);
        if (scroll.hasClients) scroll.jumpTo(0);
      }
    }
  }

  Future<bool> _authorize() =>
      authorizeSettings(context, ref.read(databaseProvider),
          initialSetup: true);

  Future<void> _export(bool template) async {
    if (busy) return;
    final excel = await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        builder: (ctx) => SafeArea(
                child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
              ListTile(
                  title: const Text('Excel (.xlsx)'),
                  subtitle: const Text('Disarankan untuk kode berawalan nol'),
                  onTap: () => Navigator.pop(ctx, true)),
              ListTile(
                  title: const Text('CSV (.csv)'),
                  subtitle: const Text('UTF-8 dengan pemisah koma'),
                  onTap: () => Navigator.pop(ctx, false)),
            ]))));
    if (!mounted || excel == null) return;
    await _run('Menyiapkan berkas…', () async {
      if (!template && (!await _authorize() || !mounted)) return;
      final rows = template
          ? [prices ? priceHeaders : sheetHeaders]
          : await exportCatalog(ref.read(databaseProvider), prices: prices);
      if (!template && rows.length == 1) {
        throw const SheetError(
            'Belum ada produk. Pilih Unduh templat untuk mulai.');
      }
      final bytes = await compute(_encode, (rows, excel));
      if (!mounted) return;
      final name =
          '${template ? 'Templat' : 'Ekspor'}-${prices ? 'Harga' : 'Produk'}-Bayo-Kasir.${excel ? 'xlsx' : 'csv'}';
      final file = await FilePicker.platform.saveFile(
          dialogTitle: 'Simpan ke perangkat', fileName: name, bytes: bytes);
      if (file != null) {
        message =
            'Berkas disimpan. ${template ? 'Isi satu produk per baris.' : 'Simpan data toko di tempat pribadi.'}';
      }
    });
  }

  Future<void> _choose() => _run('Memeriksa berkas…', () async {
        _reset();
        if (!await _authorize() || !mounted) return;
        final rows = await ref.read(pickProductTableProvider)();
        if (!mounted || rows == null) return;
        preview = await CatalogPlan.review(ref.read(databaseProvider), rows,
            prices: prices);
        source = rows;
      });

  Future<void> _save() => _run('Menunggu persetujuan…', () async {
        final plan = preview!;
        if (!plan.ready || done) return;
        if (ref.read(cartProvider).isNotEmpty) {
          throw const SheetError(
              'Selesaikan atau simpan pesanan di keranjang sebelum mengimpor.');
        }
        final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AppDialog(
                    title: const Text('Simpan perubahan?'),
                    content: Text(
                        '${plan.added} produk baru dan ${plan.updated} perubahan. ${prices ? 'Hanya harga jual yang diubah.' : replace ? 'Stok lama yang diisi akan diganti.' : 'Stok produk lama tetap.'}\n\nBayo Kasir akan membuat dan memeriksa cadangan di HP terlebih dahulu.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Batal')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Ya, simpan')),
                    ]));
        if (!mounted || ok != true || !await _authorize() || !mounted) return;
        setState(() => stage = 'Mencadangkan dan menyimpan…');
        final backup = ref.read(catalogBackupProvider);
        await plan.save(ref.read(databaseProvider), backup: backup);
        done = true;
      });

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(featureOnProvider(Feature.csvImportExport));
    final plan = preview;
    final theme = Theme.of(context);
    final count = plan == null ? 0 : plan.added + plan.updated;
    final heading = prices ? 'Ubah harga massal' : 'Impor produk massal';
    Widget button(String text, VoidCallback action) => OutlinedButton(
        onPressed: action, child: Text(text, textAlign: TextAlign.center));
    Widget primary(String text, VoidCallback action) => FilledButton(
        onPressed: action, child: Text(text, textAlign: TextAlign.center));
    Widget title(String text) => Text(text,
        style:
            theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold));
    return PopScope(
        canPop: !busy,
        child: Scaffold(
            appBar: AppBar(
                title: const Text('Produk massal',
                    maxLines: 1, overflow: TextOverflow.ellipsis)),
            body: SafeArea(
                child: busy
                    ? Center(
                        child: SingleChildScrollView(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (stage != 'Menunggu persetujuan…')
                                    const CircularProgressIndicator(),
                                  const SizedBox(height: 18),
                                  Text(stage, textAlign: TextAlign.center)
                                ])))
                    : CustomScrollView(controller: scroll, slivers: [
                        SliverPadding(
                            padding: const EdgeInsets.all(18),
                            sliver: SliverList.list(children: [
                              if (message.isNotEmpty)
                                Semantics(
                                    liveRegion: true,
                                    child: Card(
                                        child: Padding(
                                            padding: const EdgeInsets.all(14),
                                            child: Text(message)))),
                              if (done && plan != null) ...[
                                const Icon(Icons.check_circle_outline,
                                    size: 52),
                                title('Impor selesai'),
                                Text(
                                    '${plan.added} ditambahkan · ${plan.updated} diperbarui · ${plan.unchanged} tetap'),
                                const Text(
                                    'Cadangan sebelum impor tersimpan di Pengaturan → Cadangkan dan pulihkan → Cadangan di perangkat.'),
                                primary(
                                    'Kembali', () => Navigator.pop(context)),
                              ] else if (!enabled) ...[
                                title('Kelola produk lewat Excel atau CSV'),
                                const Text(
                                    'Aktifkan Impor dan ekspor CSV di Fitur usaha. Katalog tidak akan berubah saat fitur dinyalakan.'),
                                const SizedBox(height: 12),
                                primary(
                                    'Aktifkan fitur',
                                    () => _run('Mengaktifkan…', () async {
                                          if (await _authorize() && mounted) {
                                            await ref
                                                .read(settingsProvider.notifier)
                                                .setFeature(
                                                    Feature.csvImportExport,
                                                    true);
                                          }
                                        })),
                              ] else if (plan == null) ...[
                                title(heading),
                                const SizedBox(height: 8),
                                Text(prices
                                    ? 'Gunakan SKU dari ekspor toko ini. Hanya harga jual produk yang sudah ada akan diperbarui.'
                                    : 'SKU baru menambah produk. SKU yang sama memperbarui produk lama. Kosongkan kolom opsional untuk mempertahankan isinya.'),
                                const SizedBox(height: 16),
                                primary('Pilih Excel atau CSV', _choose),
                                const SizedBox(height: 8),
                                button('Unduh templat', () => _export(true)),
                                button(
                                    prices
                                        ? 'Ekspor daftar harga'
                                        : 'Ekspor produk',
                                    () => _export(false)),
                                button(
                                    prices
                                        ? 'Impor produk massal'
                                        : 'Ubah harga massal',
                                    () => setState(() {
                                          _reset();
                                          prices = !prices;
                                        })),
                                const SizedBox(height: 16),
                                title('Sebelum memilih berkas'),
                                const Text(
                                    'Gunakan satu lembar XLSX atau CSV UTF-8, maksimal 2.000 produk dan 4 MB. Masukkan SKU sebagai teks. Tulis 15000 untuk Rp15.000, tanpa titik atau rumus.'),
                                if (!prices) ...[
                                  const SizedBox(height: 12),
                                  const Text(
                                      'Produk baru perlu SKU, nama dan harga jual. Stok kosong berarti tanpa batas. Isi 0 untuk menandai habis. Atur foto, resep dan varian dari detail produk.'),
                                ],
                                const SizedBox(height: 12),
                                const Text(
                                    'Berkas diperiksa di HP. Simpan cadangan ZIP di luar HP sebelum melakukan perubahan besar.'),
                              ] else ...[
                                title('Pratinjau · $heading'),
                                const SizedBox(height: 6),
                                if (plan.errors.isNotEmpty)
                                  Text(
                                      '${plan.errors.length} baris bermasalah. Tidak ada data yang disimpan. Perbaiki berkas, lalu pilih ulang.',
                                      style: TextStyle(
                                          color: theme.colorScheme.error))
                                else
                                  Text(
                                      '${plan.added} baru · ${plan.updated} berubah · ${plan.unchanged} tetap'),
                                if (!prices &&
                                    plan.changes
                                        .any((c) => c.previous != null) &&
                                    plan.errors.isEmpty)
                                  SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: replace,
                                      title:
                                          const Text('Ganti stok produk lama'),
                                      subtitle: const Text(
                                          'Kolom kosong tetap diabaikan. Angka 0 menandai habis.'),
                                      onChanged: (v) =>
                                          _run('Memeriksa stok…', () async {
                                            final next =
                                                await CatalogPlan.review(
                                                    ref.read(databaseProvider),
                                                    source!,
                                                    prices: false,
                                                    replaceStock: v);
                                            preview = next;
                                            replace = v;
                                          })),
                                if (plan.ready)
                                  primary('Simpan $count produk', _save)
                                else if (plan.errors.isEmpty)
                                  const Text(
                                      'Semua data sudah sesuai. Tidak perlu disimpan.'),
                                button('Pilih berkas lain', _choose),
                                TextButton(
                                    onPressed: () => setState(_reset),
                                    child: const Text('Batal')),
                              ]
                            ])),
                        if (enabled && !done && plan != null)
                          SliverList.builder(
                              itemCount: plan.errors.isNotEmpty
                                  ? plan.errors.length
                                  : plan.changes.length,
                              itemBuilder: (_, i) {
                                if (plan.errors.isNotEmpty) {
                                  return ListTile(title: Text(plan.errors[i]));
                                }
                                final row = plan.changes[i];
                                return ListTile(
                                    title: Text('${row.row} · ${row.name}'),
                                    subtitle: Text(
                                        '${row.sku} · ${row.previous == null ? "Baru" : row.changed ? "Perubahan" : "Tetap"}\n${row.details.join(" · ")}'));
                              }),
                      ]))));
  }
}
