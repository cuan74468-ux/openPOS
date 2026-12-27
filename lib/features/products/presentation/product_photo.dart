import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:pos_app/features/backup/data/snapshot_providers.dart';
import 'package:pos_app/features/expenses/data/receipt_photos.dart';

final _folder = FutureProvider<Directory>((ref) => receiptsDir());

class ProductPhoto extends ConsumerWidget {
  const ProductPhoto({super.key, required this.name});
  final String name;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dir = ref.watch(_folder).valueOrNull;
    if (dir == null || !isProductPhotoName(name)) {
      return const SizedBox.shrink();
    }
    final path = resolveReceiptPhoto(p.join(dir.path, name), dir);
    if (path == null) return const SizedBox.shrink();
    return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(File(path),
            width: 38,
            height: 38,
            cacheWidth: 128,
            fit: BoxFit.cover,
            errorBuilder: (_, error, stack) => const SizedBox.shrink()));
  }
}
