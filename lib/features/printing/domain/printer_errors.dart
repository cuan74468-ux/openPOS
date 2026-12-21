import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter/services.dart' show PlatformException;

final kRepairPrinterNote = posStrings.pairThisPrinterAgainOnThisDevice;

/// Turns a driver failure into something a shopkeeper can act on.
///
/// The platform channels hand back SDK error names and Java/Swift exception
/// text, which says nothing useful behind a counter. Anything unrecognised
/// falls through with its original text rather than being swallowed.
String friendlyPrinterError(Object error, {required String printerName}) {
  final raw = error is PlatformException
      ? '${error.code} ${error.message ?? ''}'
      : error.toString();

  // A saved address from another platform (e.g. a restored Android MAC on
  // iOS) is not a valid remoteId here.
  if (raw.contains('invalid remoteId')) return kRepairPrinterNote;
  final known = _match(raw);
  if (known != null) return '$printerName: $known';
  return '$printerName: ${error is PlatformException ? error.message ?? error.code : error}';
}

String? _match(String raw) {
  // Channel-level failures raised by our own bridges.
  if (raw.contains('bluetooth_off')) {
    return posStrings.bluetoothIsSwitchedOff;
  }
  if (raw.contains('permission_denied')) {
    return posStrings.bluetoothPermissionIsNotGranted;
  }
  if (raw.contains('bluetooth_unavailable')) {
    return posStrings.thisDeviceHasNoBluetooth;
  }

  // Star StarXpand SDK error types (same names on Android and iOS).
  if (raw.contains('NotFound')) {
    return posStrings.printerNotFoundCheckItIsSwitched;
  }
  if (raw.contains('InUse')) {
    return posStrings.printerIsBusyAnotherDeviceOrApp;
  }
  if (raw.contains('Communication') || raw.contains('IOException')) {
    return posStrings.lostConnectionToThePrinterMoveCloser;
  }
  if (raw.contains('Unprintable')) {
    return posStrings.printerCannotPrintCheckThePaperRoll;
  }
  if (raw.contains('DeviceHasError')) {
    return posStrings.printerReportsAnErrorCheckPaperCover;
  }
  if (raw.contains('Unsupported')) {
    return posStrings.thisPrinterModelIsNotSupportedBy;
  }

  // Classic-Bluetooth socket failures surface as plain IO text.
  if (raw.contains('read failed') ||
      raw.contains('socket might closed') ||
      raw.contains('Connection refused')) {
    return posStrings.couldNotOpenThePrinterConnectionSwitch;
  }
  return null;
}
