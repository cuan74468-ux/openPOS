import 'package:flutter/material.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/shared/widgets/shop_input.dart';

typedef _Option = ({String name, double priceDelta});
typedef _Group = ({String name, List<_Option> options});

class ProductOptions extends StatefulWidget {
  const ProductOptions({super.key, required this.db, required this.productId});
  final AppDatabase db;
  final int productId;

  @override
  State<ProductOptions> createState() => _ProductOptionsState();
}

class _ProductOptionsState extends State<ProductOptions> {
  final _variants = <_Group>[];
  final _extras = <_Group>[];
  bool _loading = true;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    final dao = widget.db.productsDao;
    for (final g in await dao.getVariantsForProduct(widget.productId)) {
      _variants.add((
        name: g.group.name,
        options: [
          for (final o in g.options) (name: o.name, priceDelta: o.priceDelta)
        ]
      ));
    }
    for (final g in await dao.getModifiersForProduct(widget.productId)) {
      _extras.add((
        name: g.group.name,
        options: [
          for (final o in g.options) (name: o.name, priceDelta: o.priceDelta)
        ]
      ));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _add(List<_Group> list) async {
    final v = await shopInput(
        context, 'Kelompok baru', [(label: 'Nama kelompok', initial: null)],
        validate: (v) =>
            list.any((g) => g.name.toLowerCase() == v.first.toLowerCase())
                ? 'Nama sudah ada.'
                : null);
    if (v != null && mounted) {
      setState(() => list.add((name: v.first, options: <_Option>[])));
    }
  }

  Future<void> _option(_Group g) async {
    final v = await shopInput(
        context,
        g.name,
        [
          (label: 'Nama pilihan', initial: null),
          (label: 'Tambahan harga (Rp)', initial: '0')
        ],
        rupiah: const {1},
        validate: (v) =>
            g.options.any((o) => o.name.toLowerCase() == v.first.toLowerCase())
                ? 'Nama sudah ada.'
                : null);
    if (v != null && mounted) {
      setState(() =>
          g.options.add((name: v.first, priceDelta: shopNumber(v.last)!)));
    }
  }

  Future<void> _save() async {
    if ([..._variants, ..._extras].any((g) => g.options.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Isi pilihan atau hapus kelompok kosong.')));
      return;
    }
    setState(() => _busy = true);
    try {
      final dao = widget.db.productsDao;
      await widget.db.transaction(() async {
        await dao.replaceVariants(widget.productId, _variants);
        await dao.replaceModifiers(widget.productId, _extras);
      });
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pilihan belum tersimpan. Coba lagi.')));
    }
  }

  List<Widget> _section(String title, List<_Group> groups, String label) => [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        for (final g in groups)
          Card(
              child: Column(children: [
            ListTile(
                title: Text(g.name),
                trailing: IconButton(
                    tooltip: 'Hapus kelompok',
                    onPressed: () => setState(() => groups.remove(g)),
                    icon: const Icon(Icons.delete_outline))),
            for (final o in g.options)
              ListTile(
                  title: Text(o.name),
                  subtitle: Text('Rp ${shopQty(o.priceDelta)}'),
                  trailing: IconButton(
                      tooltip: 'Hapus pilihan',
                      onPressed: () => setState(() => g.options.remove(o)),
                      icon: const Icon(Icons.close))),
            TextButton.icon(
                onPressed: () => _option(g),
                icon: const Icon(Icons.add),
                label: const Text('Tambah pilihan')),
          ])),
        OutlinedButton(onPressed: () => _add(groups), child: Text(label)),
        const SizedBox(height: 16),
      ];
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Varian dan toping')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : AbsorbPointer(
              absorbing: _busy,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                ..._section('Varian · wajib pilih satu per kelompok', _variants,
                    'Tambah kelompok varian'),
                ..._section('Toping · boleh pilih beberapa', _extras,
                    'Tambah kelompok toping'),
                FilledButton(
                    onPressed: _save, child: const Text('Simpan pilihan')),
              ])));
}
