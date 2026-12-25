import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/features/cart/domain/quick_cash.dart';

/// R14: the one-tap cash buttons. Only notes that cover the sale are
/// offered, smallest first, at most five.
void main() {
  test('a 12 000 sale offers the notes that cover it, smallest first', () {
    expect(quickCashAmounts(12000), [20000, 50000, 100000]);
  });

  test('a 50 000 sale offers 50 000 and 100 000', () {
    expect(quickCashAmounts(50000), [50000, 100000]);
  });

  test('a note equal to the total is offered', () {
    expect(quickCashAmounts(20000).first, 20000);
  });

  test('at most five buttons', () {
    expect(quickCashAmounts(500), [1000, 2000, 5000, 10000, 20000]);
    expect(quickCashAmounts(1000), [1000, 2000, 5000, 10000, 20000]);
    expect(quickCashAmounts(1000).length, 5);
  });

  test('a total above the largest note falls back to round thousands', () {
    final out = quickCashAmounts(250000);
    expect(out.length, 5);
    expect(out.first, 250000);
    expect(out.every((a) => a >= 250000), isTrue);
  });

  test('nothing due offers no buttons', () {
    expect(quickCashAmounts(0), isEmpty);
    expect(quickCashAmounts(-5), isEmpty);
  });
}
