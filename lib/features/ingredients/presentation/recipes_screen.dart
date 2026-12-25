import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

/// Raw materials and product recipes (BLP-18a, /recipes).
///
/// The screen follows the anti-typing rule (R13): an ingredient is picked
/// from the list of ingredients already saved, never typed again; the only
/// typing is the name of a brand-new ingredient. Quantities are a stepper.
class RecipesScreen extends ConsumerStatefulWidget {
  const RecipesScreen({super.key});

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
      appBar: AppBar(title: Text(posStrings.recipes)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _IngredientsCard(db: db, onChanged: () => setState(() {})),
          const SizedBox(height: 20),
          Text(posStrings.recipe, style: tt.titleMedium),
          const SizedBox(height: 8),
          Builder(
            builder: (ctx) {
              final products =
                  ref.watch(productsStreamProvider).valueOrNull ?? const <Product>[];
              if (products.isEmpty) {
                return Text(posStrings.noProductsYet, style: tt.bodySmall);
              }
              return Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final p in products)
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
            _RecipeCard(productId: _productId!, onChanged: () => setState(() {})),
          ],
          const SizedBox(height: 24),
          Text(posStrings.ingredientsHint, style: TextStyle(color: cs.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _IngredientsCard extends StatelessWidget {
  const _IngredientsCard({required this.db, required this.onChanged});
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
            Row(
              children: [
                Expanded(
                    child: Text(posStrings.ingredients, style: tt.titleMedium)),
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
                        title: Text(i.name),
                        subtitle: Text(
                            '${i.stockQuantity.toStringAsFixed(0)} ${i.unit}'),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> _addIngredient(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final stockCtrl = TextEditingController(text: '0');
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
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                    labelText: posStrings.stock,
                    border: const OutlineInputBorder()),
              ),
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
    if (name.isEmpty) return;
    await db.ingredientsDao.insertIngredient(IngredientsCompanion.insert(
      name: name,
      unit: Value(unit),
      stockQuantity: Value(double.tryParse(stockCtrl.text.trim()) ?? 0),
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
                for (final l in lines)
                  Text('${l.ingredientId}: ${l.quantity.toStringAsFixed(0)}',
                      style: tt.bodySmall),
                const SizedBox(height: 8),
                // Ingredient chips pick from what is already saved (R13).
                FutureBuilder<List<Ingredient>>(
                  future: _dbOf(context).ingredientsDao.activeIngredients(),
                  builder: (ctx, s2) {
                    final ingredients = s2.data ?? const <Ingredient>[];
                    return Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final i in ingredients)
                          ActionChip(
                            key: ValueKey('recipe-add-${i.id}'),
                            label: Text(i.name),
                            onPressed: () => _addLine(context, i),
                          ),
                      ],
                    );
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

  Future<void> _addLine(BuildContext context, Ingredient i) async {
    final db = _dbOf(context);
    final current = await db.ingredientsDao.recipeFor(productId);
    final exists = current.where((r) => r.ingredientId == i.id).isNotEmpty;
    if (exists) return;
    await db.ingredientsDao.setRecipe(productId, [
      ...current.map((r) => RecipeItemsCompanion.insert(
            productId: productId,
            ingredientId: r.ingredientId,
            quantity: r.quantity,
          )),
      RecipeItemsCompanion.insert(
          productId: productId, ingredientId: i.id, quantity: 1),
    ]);
    onChanged();
  }
}
