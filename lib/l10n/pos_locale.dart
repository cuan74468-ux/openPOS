import 'dart:ui' show Locale, PlatformDispatcher;
import 'package:pos_app/l10n/app_localizations.dart';
export 'package:pos_app/l10n/app_localizations.dart' show AppLocalizations;

/// Freeze the language for the process so startup, widgets, background
/// receipt renderers and immutable guides always agree. Reopen to pick up
/// a device-language change. The Indonesian APK explicitly selects id.
final Locale posLocale = resolvePosLocale(
  const String.fromEnvironment('OPENPOS_LANGUAGE'),
  PlatformDispatcher.instance.locale,
);
Locale resolvePosLocale(String requested, Locale device) =>
    Locale((requested.isEmpty ? device.languageCode : requested) == 'id'
        ? 'id'
        : 'en');

final AppLocalizations posStrings = lookupAppLocalizations(posLocale);

/// Translate only the visible method, never its stored value or export field.
String paymentText(String code, {bool capitalize = false}) {
  if (posLocale.languageCode == 'id') {
    switch (code) {
      case 'cash':
        return posStrings.cash;
      case 'card':
        return posStrings.card;
      case 'split':
        return posStrings.split;
    }
  }
  return capitalize && code.isNotEmpty
      ? '${code[0].toUpperCase()}${code.substring(1)}'
      : code;
}
