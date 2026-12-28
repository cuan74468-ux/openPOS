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

// Keep the full editing value, including the cursor and composing region.
// Rewriting 1.250 into 1250 midway makes the next .000 look like cents.
final moneyEntry = indonesiaOnly
    ? TextInputFormatter.withFunction((previous, next) => next)
    : FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'));

double? readMoney(String raw) {
  final text = indonesiaOnly ? normaliseRupiah(raw) : raw.replaceAll(',', '.');
  if (text == null || (indonesiaOnly && RegExp(r'[.,]$').hasMatch(raw.trim()))) {
    return null;
  }
  final value = double.tryParse(text);
  return value != null && value.isFinite ? value : null;
}

String? moneyEntryError(String raw) =>
    indonesiaOnly && raw.trim().isNotEmpty && readMoney(raw) == null
        ? 'Periksa angka. Contoh 1250000 atau 1.250.000.'
        : null;
