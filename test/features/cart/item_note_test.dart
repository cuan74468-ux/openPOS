import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/domain/held_order.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/products/domain/products_provider.dart';

import '../../_support/features.dart';

void main() {
  Product product({int id = 1, double price = 20000}) => Product(
        id: id,
        sku: 'BS-$id',
        name: 'Bakso Urat',
        price: price,
        purchasePrice: 0,
        unit: 'pcs',
        secondaryUnit: null,
        conversionRate: 1,
        stockQuantity: 100,
        isTaxable: false,
        isComposite: false,
        isHiddenInPos: false,
        isOutOfStock: false,
        isActive: true,
        barcode: '',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

  late ProviderContainer c;
  setUp(() {
    c = ProviderContainer(overrides: [
      allFeaturesOn,
      productsStreamProvider
          .overrideWith((ref) => Stream.value(const <Product>[])),
    ]);
  });
  tearDown(() => c.dispose());
  CartNotifier n() => c.read(cartProvider.notifier);
  List<CartItem> cart() => c.read(cartProvider);

  test('a note separates two otherwise identical lines and is shown', () {
    final p = product();
    n().addProduct(p);
    n().addProduct(p, itemNote: 'tanpa mie');

    expect(cart(), hasLength(2));
    expect(cart().map((i) => i.itemNote), ['', 'tanpa mie']);
    expect(cart().last.displayName, 'Bakso Urat · tanpa mie');
  });

  test('setItemNote trims and leaves the price and quantity untouched', () {
    final p = product();
    n().addProduct(p);
    n().setItemNote(p.id, '  kuah terpisah  ');

    expect(cart().single.itemNote, 'kuah terpisah');
    expect(cart().single.unitPrice, 20000);
    expect(cart().single.quantity, 1);
  });

  test('edit a note twice, then merge only with the matching line', () {
    final p = product();
    n().addProduct(p);
    n().addProduct(p, itemNote: 'pedas');
    n().setItemNote(p.id, 'sedang', previousNote: 'pedas');
    n().setItemNote(p.id, 'tanpa cabai', previousNote: 'sedang');
    expect(cart().map((i) => i.itemNote), ['', 'tanpa cabai']);
    n().setItemNote(p.id, '', previousNote: 'tanpa cabai');
    expect(cart().single.quantity, 2);
  });

  test('held ticket JSON keeps the note and old tickets read as blank', () {
    final ticket = HeldOrder(
      id: 'note-1',
      ticketNumber: '#0001',
      label: 'T',
      createdAt: DateTime(2026),
      items: [
        CartItem(
          productId: 1,
          name: 'Bakso Urat',
          unitPrice: 20000,
          quantity: 1,
          isTaxable: false,
          itemNote: 'tanpa mie',
        ),
      ],
    );
    final json = ticket.toJson();
    expect(HeldOrder.fromJson(json).items.single.itemNote, 'tanpa mie');

    final old = json;
    final items = (old['items'] as List).cast<Map<String, dynamic>>();
    items.single.remove('itemNote');
    expect(HeldOrder.fromJson(old).items.single.itemNote, '');
  });

  test('two lines of the same product with one note only affect that line', () {
    final p = product();
    n().addProduct(p);
    n().addProduct(p, itemNote: 'tanpa mie');

    n().setQuantity(p.id, 3, itemNote: 'tanpa mie');
    expect(cart().map((i) => i.quantity), [1, 3]);
    n().remove(p.id);
    expect(cart().single.itemNote, 'tanpa mie');
  });
}
