import 'dart:ui' show Locale, PlatformDispatcher;
import 'package:intl/intl.dart';
import 'package:pos_app/l10n/app_localizations.dart';
export 'package:pos_app/l10n/app_localizations.dart' show AppLocalizations;

/// Freeze the language for the process so startup, widgets, background
/// receipt renderers and immutable guides always agree. Reopen to pick up
/// a device-language change. The Indonesian APK explicitly selects id.
// The shipped product is always Indonesian. Keep the original catalog for
// upstream development and for regression testing the shared domain logic.
const indonesiaOnly = bool.fromEnvironment('dart.vm.product') ||
    String.fromEnvironment('OPENPOS_LANGUAGE') == 'id';
const _language =
    indonesiaOnly ? 'id' : String.fromEnvironment('OPENPOS_LANGUAGE');
const kasirName = indonesiaOnly ? 'Bayo Kasir' : 'Open POS';
const kasirPublisher = 'Linggau AI Studio';
const kasirLocales =
    indonesiaOnly ? [Locale('id')] : AppLocalizations.supportedLocales;
final Locale posLocale = resolvePosLocale(
  _language,
  _language.isEmpty ? PlatformDispatcher.instance.locale : const Locale('en'),
);
Locale resolvePosLocale(String requested, Locale device) =>
    Locale((requested.isEmpty ? device.languageCode : requested) == 'id'
        ? 'id'
        : 'en');

final AppLocalizations posStrings = lookupAppLocalizations(posLocale);

/// Display only. No database, CSV, backup keys or filenames use these patterns.
final bool isIndonesian = posLocale.languageCode == 'id';
final DateFormat receiptTime =
    DateFormat(isIndonesian ? 'dd/MM/yyyy HH:mm' : 'MM/dd/yyyy hh:mm a');
final DateFormat receiptTimeSeconds =
    DateFormat(isIndonesian ? 'dd/MM/yyyy HH:mm:ss' : 'MM/dd/yyyy hh:mm:ss a');
final DateFormat backupTime =
    isIndonesian ? DateFormat('dd/MM/yyyy HH:mm') : DateFormat.yMMMd().add_jm();
String printerTestTime(DateTime when) =>
    isIndonesian ? receiptTime.format(when) : when.toIso8601String();

/// Translate only the visible method, never its stored value or export field.
String paymentText(String code, {bool capitalize = false}) {
  if (posLocale.languageCode == 'id') {
    switch (code) {
      case 'cash':
        return posStrings.cash;
      case 'card':
        return posStrings.card;
      case 'qris':
        return 'QRIS';
      case 'transfer':
        return 'Transfer';
      case 'split':
        return posStrings.split;
    }
  }
  return capitalize && code.isNotEmpty
      ? '${code[0].toUpperCase()}${code.substring(1)}'
      : code;
}
