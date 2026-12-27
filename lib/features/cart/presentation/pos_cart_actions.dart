import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/core/database/app_database.dart' show Product;
import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/presentation/widgets/modifier_picker_sheet.dart';
import 'package:pos_app/features/cart/domain/pos_catalog_provider.dart';
import 'package:pos_app/features/cart/domain/stock_cap.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/cart/presentation/widgets/unit_picker_sheet.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';
import 'package:pos_app/shared/widgets/app_sheet.dart';

/// What a product tile's taps do on the sell screen.
///
/// Built inside the tap handler, so every decision reads the cart as it is
/// at that moment — tiles hold no per-build snapshot of the cart and need
/// not be rebuilt just to keep their callbacks current.
///
/// The cart notifier enforces the stock cap on every path; the checks here
/// exist to tell the cashier why the tap did nothing.
class PosCartActions {
  PosCartActions.of(BuildContext context)
      : _container = ProviderScope.containerOf(context, listen: false),
        _messenger = ScaffoldMessenger.of(context);

  final ProviderContainer _container;
  final ScaffoldMessengerState _messenger;

  CartNotifier get _cart => _container.read(cartProvider.notifier);

  /// Main units of [p] already in the cart, across all of its lines.
  int _committed(Product p) =>
      committedMainUnits(_container.read(cartProvider), p.id);

  /// Cap cart qty at stock for tracked products. Unlimited (qty=0) passes;
  /// [desiredMainUnits] counts every line of the product (pcs + boxes).
  bool _allowQty(Product p, int desiredMainUnits) {
    if (!_container.read(featureOnProvider(Feature.stockTracking))) return true;
    final cap = stockCapFor(p);
    if (cap == null || desiredMainUnits <= cap) return true;
    _messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(cap == 0
            ? posStrings.localIsOutOfStock((p.name).toString())
            : posStrings.localOnlyInStockFor(
                (cap).toString(), (p.name).toString())),
        duration: const Duration(seconds: 2),
      ));
    return false;
  }

  /// Adds one main unit of [p].
  void add(Product p) {
    if (!_allowQty(p, _committed(p) + 1)) return;
    _cart.addProduct(p);
  }

  /// Adds [p] with the selected topping/modifier choices. The effective price
  /// is the base price plus each chosen delta; stock remains one product unit
  /// per item (a topping never splits stock).
  void addWithModifiers(Product p, List<CartModifier> modifiers) {
    if (!_allowQty(p, _committed(p) + 1)) return;
    _cart.addProduct(p, modifiers: modifiers);
  }

  /// Shows the modifier sheet for [p] and adds the chosen options. Products
  /// without active groups use the normal one-tap path.
  Future<bool> pickModifiers(
      BuildContext context, Product p, List<ModifierGroupChoice> groups) async {
    if (groups.isEmpty) {
      if (!_allowQty(p, _committed(p) + 1)) return false;
      _cart.addProduct(p);
      return true;
    }
    final picked = await showAppSheet<List<CartModifier>>(
      context: context,
      draggable: true,
      initialSize: 0.72,
      builder: (_) => ModifierPickerSheet(
        product: p,
        groups: groups,
        fmt: _container.read(currencyFormatterProvider),
      ),
    );
    if (picked == null || !context.mounted) return false;
    if (!_allowQty(p, _committed(p) + 1)) return false;
    _cart.addProduct(p, modifiers: picked);
    return true;
  }

  /// Moves [p]'s main-unit line by [delta] (the tile stepper: +1 / -1).
  /// Reaching zero removes the line. Only a raise is checked against stock:
  /// a line already above it (stock sold since, a resumed ticket) can always
  /// be lowered.
  void step(Product p, int delta) {
    final lines = _container
        .read(cartProvider)
        .where((i) => i.productId == p.id && !i.isSecondaryUnit);
    if (lines.isEmpty) return;
    final target = lines.last;
    if (delta > 0 && !_allowQty(p, _committed(p) + delta)) return;
    _cart.setQuantity(p.id, target.quantity + delta,
        unitLabel: target.unitLabel,
        modifiers: target.modifiers,
        itemNote: target.itemNote);
  }

  /// Long-press on a product with a second unit: ask which unit, then add.
  Future<void> pickUnit(BuildContext context, Product p) async {
    final groups =
        await loadModifierChoices(_container.read(databaseProvider), p.id);
    if (!context.mounted) return;
    if (groups.isNotEmpty) {
      await pickModifiers(context, p, groups);
      return;
    }
    final unit = await showAppSheet<String>(
      context: context,
      builder: (_) => UnitPickerSheet(
        product: p,
        fmt: _container.read(currencyFormatterProvider),
      ),
    );
    if (unit == null) return;
    if (unit.isEmpty) {
      add(p);
      return;
    }
    if (!_allowQty(p, _committed(p) + p.conversionRate.round())) return;
    _cart.addProductInSecondaryUnit(p);
  }
}
