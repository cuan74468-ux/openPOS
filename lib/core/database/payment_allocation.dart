import 'package:drift/drift.dart' show QueryRow;

import 'package:pos_app/core/utils/money.dart';

typedef PaidPart = ({String method, double amount});

/// Allocate a slice of the ORIGINAL tender, in payment entry order.
/// The till previews this breakdown before a refund. Refunds consume adjacent
/// ranges and a void consumes only the remainder. Work in cents so a final
/// reversal always cancels the original lines, including repeated methods.
Map<String, double> paymentSlice(
  Iterable<PaidPart> parts, {
  required double alreadyReturned,
  required double amount,
  double tip = 0,
}) {
  var skip = (roundMoney(alreadyReturned) * 100).round();
  var left = (roundMoney(amount) * 100).round();
  final result = <String, double>{};
  var first = true;
  for (final part in parts) {
    final normalized = part.method.trim().toLowerCase();
    final method = normalized.isEmpty ? 'cash' : normalized;
    final paid = (roundMoney(part.amount) * 100).round();
    final start = skip.clamp(0, paid);
    skip -= start;
    final used = left.clamp(0, paid - start);
    left -= used;
    final value = used / 100 + (first ? tip : 0);
    if (value > 0 || (first && amount == 0 && tip == 0)) {
      result[method] = roundMoney((result[method] ?? 0) + value);
    }
    first = false;
  }
  return result;
}

/// Rows must be ordered by event, then by the original payment id.
Iterable<List<QueryRow>> paymentEvents(List<QueryRow> rows) sync* {
  var start = 0;
  while (start < rows.length) {
    final id = rows[start].read<int>('event_id');
    var end = start + 1;
    while (end < rows.length && rows[end].read<int>('event_id') == id) {
      end++;
    }
    yield rows.sublist(start, end);
    start = end;
  }
}

Iterable<PaidPart> originalParts(List<QueryRow> event) => event.map((r) => (
      method: r.read<String>('pay_method'),
      amount: r.read<double>('pay_amount')
    ));

/// Indexed by event time, with all earlier refunds of that order counted
/// even if they happened before the reporting window.
String reversalQuery({required bool voided, required String filter}) {
  const allRefunds =
      'SELECT COALESCE(SUM(b.amount),0.0) FROM returns b WHERE b.order_id=o.id';
  final fields = voided
      ? '''
    o.id AS event_id, o.voided_at AS event_date,
    MAX(0.0,o.total-($allRefunds)) AS amount,
    MAX(0.0,o.tip_amount-(SELECT COALESCE(SUM(b.tip_amount),0.0)
      FROM returns b WHERE b.order_id=o.id)) AS tips,
    ($allRefunds) AS previous
  '''
      : '''
    r.id AS event_id, r.created_at AS event_date,
    r.amount AS amount, r.tip_amount AS tips,
    ($allRefunds AND b.id<r.id) AS previous
  ''';
  final source =
      voided ? 'orders o' : 'returns r JOIN orders o ON o.id=r.order_id';
  return '''
    SELECT $fields, o.id AS order_id, o.invoice_no, o.invoice_prefix,
      o.total, o.tax_total, o.payment_method,
      COALESCE(p.method,o.payment_method) AS pay_method,
      COALESCE(p.amount,o.total) AS pay_amount
    FROM $source LEFT JOIN order_payments p ON p.order_id=o.id
    WHERE $filter ORDER BY event_id, p.id
  ''';
}
