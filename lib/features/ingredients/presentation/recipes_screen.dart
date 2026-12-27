import 'package:go_router/go_router.dart';
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/features/staff/presentation/owner_pin_dialog.dart';
import 'package:pos_app/core/utils/rupiah_input.dart';
import 'package:pos_app/core/services/audit_service.dart';
import 'package:pos_app/features/production/domain/production_service.dart';
import 'package:pos_app/shared/widgets/shop_input.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

/// One subscription for the catalogue, not a query for every product.
final recipeIdsProvider = StreamProvider.autoDispose<Set<int>>((ref) {
  final db = ref.watch(databaseProvider);
  final items = db.recipeItems;
  return (db.selectOnly(items, distinct: true)..addColumns([items.productId]))
      .watch()
      .map((rows) => {for (final row in rows) row.read(items.productId)!});
});

Future<void> openStockPage(BuildContext context, WidgetRef ref,
    {String route = '/recipes', Widget? page}) async {
  final off = !ref.read(featureFlagsProvider).stockTracking;
  if (off) {
    final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AppDialog(
                title: const Text('Aktifkan pencatatan stok?'),
                content: const Text(
                    'Penjualan akan mengurangi stok yang tercatat. Cek jumlah stok sebelum mulai berjualan.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Batal')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Aktifkan')),
                ]));
    if (yes != true || !context.mounted) return;
  }
  if ((off || route != '/inventory') &&
      !await authorizeSettings(context, ref.read(databaseProvider),
          initialSetup: true)) {
    return;
  }
  if (!context.mounted) return;
  if (off) {
    await ref
        .read(settingsProvider.notifier)
        .setFeature(Feature.stockTracking, true);
    if (!context.mounted) return;
  }
  if (page == null) {
    await context.push(route);
  } else {
    await Navigator.push(
        context, MaterialPageRoute<void>(builder: (_) => page));
  }
}

/// Raw materials and product recipes (BLP-18a, /recipes).
///
/// Select saved ingredients, then enter the amount per serving.
class RecipesScreen extends ConsumerStatefulWidget {
  const RecipesScreen({super.key, this.wasteOnly = false});
  final bool wasteOnly;

  @override
  ConsumerState<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends ConsumerState<RecipesScreen> {
  int? _productId;

  @override
  Widget build(BuildContext context) {
    final db = ref.read(databaseProvider);
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.wasteOnly ? 'Catat susut' : posStrings.recipes)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (indonesiaOnly)
            Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(widget.wasteOnly
                    ? 'Pilih bahan yang rusak atau terbuang.'
                    : 'Atur takaran per porsi. Ketuk ⋮ pada bahan untuk mencatat susut.')),
          _IngredientsCard(
              wasteOnly: widget.wasteOnly,
              db: db,
              onChanged: () {
                if (mounted) setState(() {});
              }),
          if (!widget.wasteOnly) ...[
            const SizedBox(height: 20),
            Text(posStrings.recipe, style: tt.titleMedium),
            const SizedBox(height: 8),
            Builder(
              builder: (ctx) {
                final products =
                    ref.watch(productsStreamProvider).valueOrNull ??
                        const <Product>[];
                if (products.isEmpty) {
                  return Text(posStrings.noProductsYet, style: tt.bodySmall);
                }
                return Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final p in products.where((p) => !p.isComposite))
                      ChoiceChip(
                        key: ValueKey('recipe-product-${p.id}'),
                        label: Text(p.name),
                        selected: _productId == p.id,
                        onSelected: (_) => setState(() => _productId = p.id),
                      ),
                  ],
                );
              },
            ),
            if (_productId != null) ...[
              const SizedBox(height: 16),
              _RecipeCard(
                  productId: _productId!,
                  onChanged: () {
                    if (mounted) setState(() {});
                  }),
            ],
            const SizedBox(height: 24),
            Text(posStrings.ingredientsHint,
                style: TextStyle(color: cs.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}

class _IngredientsCard extends StatelessWidget {
  const _IngredientsCard(
      {required this.db, required this.onChanged, required this.wasteOnly});
  final bool wasteOnly;
  final AppDatabase db;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return FutureBuilder<List<Ingredient>>(
      future: db.ingredientsDao.activeIngredients(),
      builder: (ctx, snap) {
        final list = snap.data ?? const <Ingredient>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text(posStrings.ingredients, style: tt.titleMedium),
                // The one place a name is typed: a brand-new ingredient.
                FilledButton.icon(
                  key: const ValueKey('ingredient-add'),
                  onPressed: () => _addIngredient(context),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(posStrings.addIngredient),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (list.isEmpty)
              Text(posStrings.noIngredientsYet, style: tt.bodySmall)
            else
              Card(
                child: Column(
                  children: [
                    for (final i in list)
                      ListTile(
                        dense: true,
                        onTap: wasteOnly
                            ? () => _adjust(context, i, 'waste')
                            : null,
                        title: Text(i.name),
                        subtitle: Text(
                            '${shopQty(i.stockQuantity)} ${i.unit} · Rp ${shopQty(i.costPerUnit)}/${i.unit}'),
                        trailing: PopupMenuButton<String>(
                            tooltip: 'Kelola ${i.name}',
                            onSelected: (value) => _adjust(context, i, value),
                            itemBuilder: (_) => const [
                                  PopupMenuItem(
                                      value: 'buy', child: Text('Tambah stok')),
                                  PopupMenuItem(
                                      value: 'cost',
                                      child: Text('Ubah biaya per satuan')),
                                  PopupMenuItem(
                                      value: 'waste',
                                      child: Text('Catat susut')),
                                ]),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _adjust(
      BuildContext context, Ingredient i, String action) async {
    final waste = action == 'waste';
    final cost = action == 'cost';
    final input = await shopInput(
        context,
        i.name,
        [
          (
            label: cost
                ? 'Biaya per ${i.unit} (Rp)'
                : waste
                    ? 'Susut (${i.unit})'
                    : 'Stok masuk (${i.unit})',
            initial: cost ? shopQty(i.costPerUnit) : ''
          ),
          if (waste) (label: 'Alasan susut', initial: null),
        ],
        rupiah: cost ? const {0} : const {}, validate: (v) {
      final qty = shopNumber(v.first)!;
      if (!cost && qty <= 0) return 'Jumlah harus lebih dari nol.';
      if (waste && qty > i.stockQuantity) return 'Stok tidak cukup.';
      return null;
    });
    if (input == null || !context.mounted) return;
    final qty = shopNumber(input.first)!;
    if (waste) {
      await ProductionService(db, AuditService(db)).wasteIngredient(
          ingredientId: i.id, quantity: qty, reason: input.last);
    } else {
      await db.transaction(() async {
        if (cost) {
          await (db.update(db.ingredients)..where((t) => t.id.equals(i.id)))
              .write(IngredientsCompanion(costPerUnit: Value(qty)));
        } else {
          await db.ingredientsDao.returnIngredient(i.id, qty);
        }
        await AuditService(db).log(
            entityType: 'ingredient',
            entityId: i.id,
            action: action,
            newValue: {cost ? 'cost' : 'added': qty});
      });
    }
    onChanged();
  }

  Future<void> _addIngredient(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final stockCtrl = TextEditingController(text: '0');
    final costCtrl = TextEditingController(text: '0');
    var unit = posStrings.unitPcs;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AppDialog(
          title: Text(posStrings.addIngredient),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                key: const ValueKey('ingredient-name-field'),
                controller: nameCtrl,
                decoration: InputDecoration(
                    labelText: posStrings.name,
                    border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final u in [posStrings.unitPcs, 'gram', 'ml'])
                    ChoiceChip(
                      label: Text(u),
                      selected: unit == u,
                      onSelected: (_) => setLocal(() => unit = u),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: stockCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                    labelText: posStrings.stock,
                    border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                  controller: costCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                      labelText: 'Biaya per $unit (Rp)',
                      border: const OutlineInputBorder())),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(posStrings.cancel)),
            FilledButton(
              key: const ValueKey('ingredient-save'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(posStrings.save),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final name = nameCtrl.text.trim();
    if (!context.mounted) return;
    final stock = shopNumber(stockCtrl.text);
    final cost = shopNumber(normaliseRupiah(costCtrl.text) ?? '');
    if (name.isEmpty || stock == null || cost == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Periksa nama, stok, dan biaya bahan.')));
      return;
    }
    await db.ingredientsDao.insertIngredient(IngredientsCompanion.insert(
      name: name,
      unit: Value(unit),
      stockQuantity: Value(stock),
      costPerUnit: Value(cost),
    ));
    onChanged();
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.productId, required this.onChanged});
  final int productId;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return FutureBuilder<List<RecipeItem>>(
      future: _dbOf(context).ingredientsDao.recipeFor(productId),
      builder: (ctx, snap) {
        final lines = snap.data ?? const <RecipeItem>[];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (lines.isEmpty)
                  Text(posStrings.recipeEmpty, style: tt.bodySmall),
                FutureBuilder<List<Ingredient>>(
                  future: _dbOf(context).ingredientsDao.activeIngredients(),
                  builder: (ctx, s2) {
                    final ingredients = s2.data ?? const <Ingredient>[];
                    final byId = {for (final i in ingredients) i.id: i};
                    final cost = lines.fold<double>(
                        0,
                        (a, l) =>
                            a +
                            l.quantity *
                                (byId[l.ingredientId]?.costPerUnit ?? 0));
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final l in lines)
                            ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(byId[l.ingredientId]?.name ??
                                    'Bahan ${l.ingredientId}'),
                                subtitle: Text(
                                    '${shopQty(l.quantity)} ${byId[l.ingredientId]?.unit ?? ""} per porsi'),
                                onTap: byId[l.ingredientId] == null
                                    ? null
                                    : () => _edit(context,
                                        byId[l.ingredientId]!, l.quantity),
                                trailing: IconButton(
                                    tooltip: 'Hapus bahan dari resep',
                                    icon: const Icon(Icons.close),
                                    onPressed: () =>
                                        _write(context, l.ingredientId, null))),
                          Wrap(spacing: 8, children: [
                            for (final i in ingredients.where((i) =>
                                !lines.any((l) => l.ingredientId == i.id)))
                              ActionChip(
                                  key: ValueKey('recipe-add-${i.id}'),
                                  label: Text('+ ${i.name}'),
                                  onPressed: () => _edit(context, i, null)),
                          ]),
                          if (lines.isNotEmpty) ...[
                            Text(
                                'Biaya bahan per porsi Rp ${cost.toStringAsFixed(2).replaceAll(".", ",")}'),
                            FilledButton(
                                onPressed: () => recordProduction(context,
                                    _dbOf(context), productId, onChanged),
                                child: const Text('Catat produksi')),
                          ],
                        ]);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  AppDatabase _dbOf(BuildContext context) =>
      ProviderScope.containerOf(context, listen: false).read(databaseProvider);

  Future<void> _edit(
      BuildContext context, Ingredient i, double? previous) async {
    final input = await shopInput(
        context,
        i.name,
        [
          (
            label: '${i.unit} per porsi',
            initial: previous == null ? '' : shopQty(previous)
          )
        ],
        validate: (v) =>
            shopNumber(v.first)! > 0 ? null : 'Jumlah harus lebih dari nol.');
    if (input == null || !context.mounted) return;
    await _write(context, i.id, shopNumber(input.first));
  }

  Future<void> _write(
      BuildContext context, int ingredient, double? quantity) async {
    final db = _dbOf(context);
    await db.transaction(() async {
      final current = await db.ingredientsDao.recipeFor(productId);
      await db.ingredientsDao.setRecipe(productId, [
        for (final r in current)
          if (r.ingredientId != ingredient)
            RecipeItemsCompanion.insert(
                productId: productId,
                ingredientId: r.ingredientId,
                quantity: r.quantity),
        if (quantity != null)
          RecipeItemsCompanion.insert(
              productId: productId,
              ingredientId: ingredient,
              quantity: quantity),
      ]);
    });
    onChanged();
  }
}

Future<void> recordProduction(BuildContext context, AppDatabase db,
    int productId, VoidCallback onChanged) async {
  final input = await shopInput(
      context, 'Catat produksi', [(label: 'Jumlah porsi', initial: '1')],
      action: 'Gunakan bahan',
      validate: (v) => (int.tryParse(v.first) ?? 0) > 0
          ? null
          : 'Masukkan porsi utuh di atas nol.');
  if (input == null || !context.mounted) return;
  try {
    await ProductionService(db, AuditService(db))
        .produce(productId: productId, portions: shopNumber(input.first)!);
    onChanged();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Stok bertambah ${input.first} porsi.')));
    }
  } on StateError catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}
