import 'package:pos_app/shared/widgets/app_dialog.dart';
import 'package:flutter/material.dart';
import 'package:pos_app/core/utils/rupiah_input.dart';

/// Accept decimals from Indonesian keyboards. No exponents or grouping
/// separators in quantities, so 0,125 stays 0.125.
double? shopNumber(String value) {
  final s = value.trim().replaceAll(',', '.');
  if (!RegExp(r'^[0-9]+(\.[0-9]+)?$').hasMatch(s)) return null;
  final n = double.tryParse(s);
  return n != null && n.isFinite && n <= 999999999999 ? n : null;
}

String shopQty(num n) =>
    n.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',');

Future<List<String>?> shopInput(BuildContext context, String title,
    List<({String label, String? initial})> fields,
    {String? Function(List<String>)? validate,
    String action = 'Simpan',
    Set<int> rupiah = const {}}) {
  final values = fields.map((f) => f.initial ?? '').toList();
  String? error;
  return showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, refresh) => AppDialog(
                  title: Text(title),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final (i, field) in fields.indexed)
                      Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: TextFormField(
                              autofocus: i == 0,
                              initialValue: values[i],
                              keyboardType: field.initial == null
                                  ? TextInputType.text
                                  : const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: InputDecoration(
                                  labelText: field.label,
                                  border: const OutlineInputBorder()),
                              onChanged: (s) => values[i] = s.trim())),
                    if (error != null)
                      Text(error!,
                          style: TextStyle(
                              color: Theme.of(ctx).colorScheme.error)),
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Batal')),
                    FilledButton(
                        onPressed: () {
                          for (final (i, field) in fields.indexed) {
                            if (rupiah.contains(i)) {
                              values[i] = normaliseRupiah(values[i]) ?? '';
                            }
                            if (values[i].isEmpty ||
                                field.initial != null &&
                                    shopNumber(values[i]) == null) {
                              refresh(() => error =
                                  'Periksa ${field.label.toLowerCase()}.');
                              return;
                            }
                          }
                          final why = validate?.call(values);
                          if (why != null) {
                            refresh(() => error = why);
                            return;
                          }
                          Navigator.pop(ctx, values);
                        },
                        child: Text(action)),
                  ])));
}
