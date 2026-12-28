import 'package:pos_app/features/cart/presentation/widgets/modifier_picker_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pos_app/core/database/app_database.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/features/cart/presentation/pos_cart_actions.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

/// Scans a product code into the cart (BLP-24).
///
/// A handheld barcode scanner types the code and presses Enter, so the field
/// takes the keyboard focus at once: scan, and the product goes into the
/// cart. Both SKU and barcode must identify a single sellable product.
Future<void> showBarcodeScanDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _BarcodeScanDialog(),
  );
}

class _BarcodeScanDialog extends ConsumerStatefulWidget {
  const _BarcodeScanDialog();

  @override
  ConsumerState<_BarcodeScanDialog> createState() => _BarcodeScanDialogState();
}

class _BarcodeScanDialogState extends ConsumerState<_BarcodeScanDialog> {
  final _ctrl = TextEditingController();
  String? _error;
  String? _lastAdded;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _scan(String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) return;
    final db = ref.read(databaseProvider);
    final matches = await db.productsDao.scanMatches(trimmed);
    final Product? product = matches.length == 1 ? matches.single : null;
    if (!mounted) return;
    if (product == null) {
      setState(() {
        _error = indonesiaOnly && matches.length > 1
            ? 'Kode dipakai beberapa produk. Perbaiki SKU atau barcode di Katalog.'
            : posStrings.barcodeNotFound(trimmed);
        _lastAdded = null;
      });
      _ctrl
        ..clear()
        ..selection = const TextSelection.collapsed(offset: 0);
      return;
    }
    // Uses the same add path as a tap on the tile: stock cap, modifiers and
    // the cart's own rules all still apply.
    final groups = await loadModifierChoices(db, product.id);
    if (!mounted) return;
    final added = await PosCartActions.of(context)
        .pickModifiers(context, product, groups);
    if (!mounted || !added) return;
    setState(() {
      _error = null;
      _lastAdded = product.name;
    });
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return AppDialog(
      title: Text(posStrings.scanBarcode),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const ValueKey('barcode-scan-field'),
            controller: _ctrl,
            autofocus: true,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: posStrings.scanBarcodeHint,
              border: const OutlineInputBorder(),
              errorText: _error,
            ),
            onSubmitted: _scan,
          ),
          if (_lastAdded != null) ...[
            const SizedBox(height: 10),
            Text(posStrings.barcodeAdded(_lastAdded!), style: tt.bodySmall),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(posStrings.close),
        ),
      ],
    );
  }
}
