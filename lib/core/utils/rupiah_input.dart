import 'package:flutter/services.dart';
import 'package:pos_app/l10n/pos_locale.dart';

// Convert complete Indonesian money inputs to the existing decimal storage
// format before validation. Never silently truncate "15.000" to "15.00".
final _rupiahGroups = RegExp(r'^[1-9]\d{0,2}(?:\.\d{3})+(?:,\d{0,2})?$');
final _decimalInput = RegExp(r'^\d*[.,]?\d{0,2}$');
final _rupiahPrefix = RegExp(r'^Rp\s*', caseSensitive: false);
String? normaliseRupiah(String input) {
  final value = input.trim().replaceFirst(_rupiahPrefix, '');
  if (_rupiahGroups.hasMatch(value)) {
    return value.replaceAll('.', '').replaceFirst(',', '.');
  }
  if (!_decimalInput.hasMatch(value)) return null;
  return value.replaceFirst(',', '.');
}

final moneyEntry = indonesiaOnly
    ? TextInputFormatter.withFunction((previous, next) {
        final value = normaliseRupiah(next.text);
        if (value == null) return previous;
        if (value == next.text) return next;
        return TextEditingValue(
            text: value,
            selection: TextSelection.collapsed(offset: value.length));
      })
    : FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'));
