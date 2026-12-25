/// The round rupiah notes offered as one-tap buttons on the cash screen
/// (R14). Notes below the total cannot pay it, so only notes that cover the
/// sale are offered, smallest first; at most [max] buttons so the row stays
/// one tap away on a phone.
///
/// A total that no note covers (say 250 000) falls back to the next round
/// thousands (300 000) so the cashier still has one-tap amounts.
List<int> quickCashAmounts(double due, {int max = 5}) {
  if (due <= 0) return const [];
  const notes = [1000, 2000, 5000, 10000, 20000, 50000, 100000];
  final covers = [for (final n in notes) if (n >= due) n];
  if (covers.isNotEmpty) return covers.take(max).toList();

  // Above the largest note: the next round thousand, then round notes above.
  final next = ((due / 1000).ceil() * 1000);
  final out = <int>[];
  var step = 1000;
  var value = next;
  while (out.length < max) {
    out.add(value);
    value += step;
    if (out.length == 2) step = 5000;
    if (out.length == 4) step = 50000;
  }
  return out;
}
