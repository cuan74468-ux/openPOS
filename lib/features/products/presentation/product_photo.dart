import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:pos_app/features/backup/data/snapshot_providers.dart';
import 'package:pos_app/features/expenses/data/receipt_photos.dart';

import 'package:pos_app/core/providers/hive_provider.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/features/sample_shop/data/sample_shop_data.dart';

final productPhotoFolder = FutureProvider<Directory>((ref) => receiptsDir());

/// These four examples are only for Warung Musi, including older samples.
/// Never store asset paths in the database or attach food to a real shop.
String? trainingPhoto(String? shop, String sku, String title) {
  if (shop != 'ID') return null;
  for (final (i, item) in kWarungLatihan.products.take(4).indexed) {
    if (title == item.name && sku == 'ID-00${i + 1}') {
      return 'assets/latihan/$sku.webp';
    }
  }
  return null;
}

class ProductPhoto extends ConsumerWidget {
  const ProductPhoto(
      {super.key,
      this.name,
      this.sku = '',
      this.title = '',
      this.cacheWidth = 160});
  ProductPhoto.of(Product product, {super.key, this.cacheWidth = 160})
      : name = product.imagePath,
        sku = product.sku,
        title = product.name;
  final String? name;
  final String sku;
  final String title;
  final int cacheWidth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final fallback = ColoredBox(
        key: const ValueKey('product-photo-placeholder'),
        color: cs.surfaceContainerHighest,
        child: Center(
            child: Icon(Icons.inventory_2_outlined,
                size: 32, color: cs.onSurfaceVariant.withValues(alpha: .6))));
    Widget picture() {
      final file = name;
      if (file == null || file.isEmpty) {
        if (sku.isEmpty) return fallback;
        final asset = trainingPhoto(ref.watch(sampleShopProvider), sku, title);
        if (asset == null) return fallback;
        return Image.asset(asset,
            fit: BoxFit.cover,
            cacheWidth: cacheWidth,
            excludeFromSemantics: true,
            errorBuilder: (_, error, stack) => fallback);
      }
      if (!isProductPhotoName(file)) return fallback;
      final dir = ref.watch(productPhotoFolder).valueOrNull;
      if (dir == null) return fallback;
      final path = resolveReceiptPhoto(p.join(dir.path, file), dir);
      if (path == null) return fallback;
      return Image.file(File(path),
          fit: BoxFit.cover,
          cacheWidth: cacheWidth,
          excludeFromSemantics: true,
          errorBuilder: (_, error, stack) => fallback);
    }

    return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox.expand(child: picture()));
  }
}
