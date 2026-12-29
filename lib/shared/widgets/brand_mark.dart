import 'package:flutter/material.dart';
import 'package:pos_app/l10n/pos_locale.dart';

/// Product identity only. Receipts and the till title use the store profile.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * .22),
        child: Image.asset(
          'assets/images/app_icon_144.png',
          width: size,
          height: size,
          excludeFromSemantics: true,
        ),
      );
}

class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.width = 178});

  final double width;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset(
          'assets/images/wordmark.png',
          width: width,
          height: width * 360 / 795,
          semanticLabel: kasirName,
          fit: BoxFit.contain,
        ),
      );
}
