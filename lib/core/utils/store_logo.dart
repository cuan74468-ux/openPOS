import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// A bounded, self-contained copy. No gallery path, EXIF or original photo
/// is needed to reprint or restore the shop on another phone.
class StoreLogo {
  StoreLogo._(this.png, this.thermalPng);

  final Uint8List png;
  final Uint8List thermalPng;
  static const maxFileBytes = 4 * 1024 * 1024;
  static const _width = 384;
  static const _height = 192;

  static StoreLogo? restore(Object? stored) {
    if (stored is! Uint8List || stored.isEmpty || stored.length > 320 * 1024) {
      return null;
    }
    try {
      return _prepare(stored, restoring: true);
    } catch (_) {
      // A damaged logo must never stop the till opening or printing.
      return null;
    }
  }

  static StoreLogo prepare(Uint8List bytes) =>
      _prepare(bytes, restoring: false);

  static StoreLogo _prepare(Uint8List bytes, {required bool restoring}) {
    if (bytes.isEmpty || bytes.length > maxFileBytes) {
      throw const FormatException();
    }
    final img.Decoder decoder;
    if (restoring || img.PngDecoder().isValidFile(bytes)) {
      decoder = img.PngDecoder();
    } else if (img.JpegDecoder().isValidFile(bytes)) {
      decoder = img.JpegDecoder();
    } else if (img.WebPDecoder().isValidFile(bytes)) {
      decoder = img.WebPDecoder();
    } else {
      throw const FormatException();
    }
    final info = decoder.startDecode(bytes);
    if (info == null ||
        info.numFrames > 1 ||
        info.width < 1 ||
        info.height < 1 ||
        info.width > (restoring ? _width : 2048) ||
        info.height > (restoring ? _height : 2048)) {
      throw const FormatException();
    }
    final decoded = decoder.decodeFrame(0);
    if (decoded == null) throw const FormatException();
    final src = img.bakeOrientation(decoded);
    final scale =
        math.min(1.0, math.min(_width / src.width, _height / src.height));
    final resized = scale == 1
        ? src
        : img.copyResize(src,
            width: math.max(1, (src.width * scale).round()),
            height: math.max(1, (src.height * scale).round()),
            interpolation: img.Interpolation.average);
    final color = img.Image(width: resized.width, height: resized.height);
    final thermal =
        img.Image(width: resized.width, height: resized.height, numChannels: 1);
    var hasInk = false;
    for (final p in resized) {
      // Flatten transparent pixels onto white paper before converting to ink.
      int channel(num c) => (255 * (1 - (1 - c) * p.aNormalized)).round();
      final r = channel(p.rNormalized),
          g = channel(p.gNormalized),
          b = channel(p.bNormalized);
      color.setPixelRgb(p.x, p.y, r, g, b);
      final dark = 299 * r + 587 * g + 114 * b < 224000;
      hasInk |= dark;
      thermal.setPixelR(p.x, p.y, dark ? 0 : 255);
    }
    if (!hasInk) throw const FormatException();
    return StoreLogo._(img.encodePng(color).asUnmodifiableView(),
        img.encodePng(thermal).asUnmodifiableView());
  }
}
