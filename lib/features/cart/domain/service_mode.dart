import 'package:pos_app/l10n/pos_locale.dart';

/// Service modes a sale may carry. Only a label on the order: stock, prices
/// and reports never change because of it.
const kServiceModes = ['dine-in', 'bungkus', 'delivery'];

/// The words shown for a service mode, or null when none was picked (older
/// sales and sales where the cashier left it alone print nothing).
String? serviceModeLabel(String? mode) {
  switch (mode) {
    case 'dine-in':
      return isIndonesian ? 'Makan di tempat' : 'Dine in';
    case 'bungkus':
      return isIndonesian ? 'Bungkus' : 'Takeaway';
    case 'delivery':
      return isIndonesian ? 'Delivery' : 'Delivery';
  }
  return null;
}

/// The stored value for a label, or null when the label is not one of ours.
String? serviceModeFromLabel(String label) {
  for (final m in kServiceModes) {
    if (serviceModeLabel(m) == label) return m;
  }
  return null;
}
