import 'package:pos_app/features/staff/domain/staff_service.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:pos_app/l10n/pos_locale.dart';
import 'package:pos_app/shared/widgets/app_dialog.dart';

/// Asks for the owner's PIN (BLP-16b). Returns the typed PIN, or null when
/// the cashier cancelled. The caller checks it against the staff list; a
/// wrong PIN is simply refused there (the sale is not done).
Future<String?> showOwnerPinDialog(
  BuildContext context, {
  required String title,
  required String message,
}) {
  final ctrl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AppDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('owner-pin-field'),
            controller: ctrl,
            obscureText: true,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(8),
            ],
            decoration: const InputDecoration(
              labelText: 'PIN pemilik',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(posStrings.cancel)),
        FilledButton(
          key: const ValueKey('owner-pin-ok'),
          onPressed: () => Navigator.pop(ctx, ctrl.text),
          child: Text(posStrings.save),
        ),
      ],
    ),
  );
}

/// Once set up, only an active owner may change protected settings.
Future<bool> authorizeSettings(BuildContext context, AppDatabase db,
    {bool initialSetup = false}) async {
  final staff = StaffService(db);
  final hasOwner = await staff.hasOwner();
  if (!context.mounted) return false;
  if (!hasOwner) {
    if (initialSetup) return true;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:
            Text('Tambahkan pemilik dan PIN lebih dulu di Fitur usaha → Staf & PIN.')));
    return false;
  }
  final pin = await showOwnerPinDialog(context,
      title: 'Persetujuan pemilik',
      message: 'Masukkan PIN pemilik untuk mengubah pengaturan.');
  if (pin == null || !context.mounted) return false;
  if (await staff.isOwnerPin(pin)) return context.mounted;
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('PIN pemilik tidak sesuai.')));
  }
  return false;
}
