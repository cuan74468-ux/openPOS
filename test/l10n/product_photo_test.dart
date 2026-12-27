import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/features/products/presentation/product_photo.dart';

void main() {
  test('Foto latihan hanya untuk barang asli Warung Musi', () {
    expect(trainingPhoto(null, 'ID-001', 'Bakso urat'), isNull);
    expect(trainingPhoto('ID', 'ID-001', 'Produk lain'), isNull);
    expect(trainingPhoto('ID', 'ID-000', 'Mi ayam'), isNull);
    expect(trainingPhoto('ID', 'ID-001', 'Bakso urat'),
        'assets/latihan/ID-001.webp');
    expect(
        trainingPhoto('ID', 'ID-002', 'Mi ayam'), 'assets/latihan/ID-002.webp');
  });
  testWidgets('Foto lokal, kosong, berkas hilang dan nama tidak sah',
      (t) async {
    const name = 'product-12345678-1234-1234-1234-123456789012.jpg';
    final folder = (await t
        .runAsync(() => Directory.systemTemp.createTemp('blp-photo-')))!;
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/$name');
    final c = ProviderContainer(
        overrides: [productPhotoFolder.overrideWith((ref) async => folder)]);
    addTearDown(c.dispose);
    final fallback = find.byKey(const ValueKey('product-photo-placeholder'));
    Future<void> display(String? image) async {
      await t.pumpWidget(UncontrolledProviderScope(
          container: c,
          child: MaterialApp(
              home: Center(
                  child: SizedBox(
                      width: 160,
                      height: 120,
                      child: ProductPhoto(name: image))))));
      await t.pumpAndSettle();
      expect(t.getSize(find.byType(ProductPhoto)), const Size(160, 120));
      expect(t.takeException(), isNull);
    }

    await display(null);
    expect(fallback, findsOneWidget);
    await t.runAsync(() => File('assets/latihan/ID-001.webp').copy(file.path));
    await display(name);
    expect(find.byType(Image), findsOneWidget);
    for (int i = 0;
        i < 50 && t.widget<RawImage>(find.byType(RawImage)).image == null;
        i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump();
    }
    expect(t.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
    expect(fallback, findsNothing);
    await t.runAsync(() => file.delete());
    await display(name);
    expect(fallback, findsOneWidget);
    await display('../$name');
    expect(fallback, findsOneWidget);
  });
}
