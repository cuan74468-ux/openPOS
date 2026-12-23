import 'dart:convert';

import 'package:pos_app/core/utils/money.dart';

/// One cart line. A product sold in its main unit and the same product sold
/// in its secondary unit (e.g. pcs vs dozen) are *separate* lines — they have
/// different prices and different stock math. Lines with different modifier
/// choices are separate too: identity is (productId, unitLabel, modifiers).
class CartItem {
  CartItem({
    required this.productId,
    required this.name,
    required this.unitPrice,
    required this.quantity,
    required this.isTaxable,
    this.lineDiscount = 0.0,
    this.unitLabel = '',
    this.unitsPerQty = 1.0,
    this.modifiers = const [],
    this.modifierSnapshot = '',
    this.itemNote = '',
  });

  final int productId;
  final String name;

  /// Price per [unitLabel] unit (already × conversion for secondary units).
  final double unitPrice;
  final int quantity;
  final bool isTaxable;
  final double lineDiscount; // flat amount off the whole line

  /// '' = the product's main unit; otherwise the secondary unit's name
  /// (e.g. 'dozen') as it was when the line was added.
  final String unitLabel;

  /// How many main units one [quantity] step represents (1.0 for the main
  /// unit, the product's conversionRate for the secondary unit).
  final double unitsPerQty;

  /// Chosen topping/modifier options captured on this line.
  final List<CartModifier> modifiers;

  /// JSON snapshot written with the order line; empty when no modifiers.
  final String modifierSnapshot;

  /// Catatan dapur/kasir untuk baris ini; kosong bila tidak ada.
  final String itemNote;

  bool get isSecondaryUnit => unitLabel.isNotEmpty;

  /// Name shown on cart, receipt and history. Product name plus picked options.
  String get displayName {
    final base = modifiers.isEmpty
        ? name
        : [name, ...modifiers.map((m) => m.name)].join(', ');
    return itemNote.isEmpty ? base : '$base · $itemNote';
  }

  /// Stock impact of this line, in the product's main unit.
  /// Rounded because stock is tracked as whole main units.
  int get mainUnitQty => (quantity * unitsPerQty).round();

  /// True when [other] belongs to the same line: same product, same unit,
  /// and the same ordered modifier choices. Two bowls with different toppings
  /// stay separate so qty, discounts and snapshots never silently merge.
  bool sameLine(int productId, String unitLabel,
          {List<CartModifier> modifiers = const [], String note = ''}) =>
      this.productId == productId &&
      this.unitLabel == unitLabel &&
      _sameModifiers(this.modifiers, modifiers) &&
      itemNote == note;

  bool isSameCartLine(CartItem other) => sameLine(other.productId,
      other.unitLabel, modifiers: other.modifiers, note: other.itemNote);

  /// The line before its discount: unit price × quantity.
  double get grossAmount => roundMoney(unitPrice * quantity);

  double get lineSubtotal => roundMoney((unitPrice * quantity) - lineDiscount);

  /// This line with [discount] as its flat discount, held between nothing
  /// and the whole line ([grossAmount]) so the line can never go negative.
  CartItem withDiscount(double discount) => copyWith(
      lineDiscount: roundMoney(discount.clamp(0.0, grossAmount).toDouble()));

  /// This line at [quantity], with its discount re-capped: a discount that
  /// fitted 4 units may be more than 1 unit is worth.
  CartItem withQuantity(int quantity) =>
      copyWith(quantity: quantity).withDiscount(lineDiscount);

  CartItem copyWith({int? quantity, double? lineDiscount, String? itemNote}) =>
      CartItem(
        productId: productId,
        name: name,
        unitPrice: unitPrice,
        quantity: quantity ?? this.quantity,
        isTaxable: isTaxable,
        lineDiscount: lineDiscount ?? this.lineDiscount,
        unitLabel: unitLabel,
        unitsPerQty: unitsPerQty,
        modifiers: modifiers,
        modifierSnapshot: modifierSnapshot,
        itemNote: itemNote ?? this.itemNote,
      );
}

/// One chosen modifier option captured on a cart/order line.
class CartModifier {
  const CartModifier({
    required this.id,
    required this.name,
    required this.priceDelta,
    this.groupName = '',
  });

  final int id;
  final String name;
  final double priceDelta;
  final String groupName;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'priceDelta': priceDelta,
        if (groupName.isNotEmpty) 'groupName': groupName,
      };

  factory CartModifier.fromJson(Map<String, dynamic> json) => CartModifier(
        id: (json['id'] as num?)?.toInt() ?? 0,
        name: json['name'] as String,
        priceDelta: (json['priceDelta'] as num?)?.toDouble() ?? 0,
        groupName: json['groupName'] as String? ?? '',
      );
}

String encodeCartModifiers(List<CartModifier> mods) => mods.isEmpty
    ? ''
    : jsonEncode(mods.map((m) => m.toJson()).toList(growable: false));

List<CartModifier> decodeCartModifiers(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  return (jsonDecode(raw) as List)
      .map((e) => CartModifier.fromJson(e as Map<String, dynamic>))
      .toList(growable: false);
}

bool _sameModifiers(List<CartModifier> a, List<CartModifier> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].id != b[i].id ||
        a[i].name != b[i].name ||
        a[i].priceDelta != b[i].priceDelta) {
      return false;
    }
  }
  return true;
}
