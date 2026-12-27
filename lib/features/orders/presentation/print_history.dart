import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pos_app/core/providers/database_provider.dart';

Future<void> showPrintHistory(BuildContext context, int orderId) async {
  final events = await ProviderScope.containerOf(context, listen: false)
      .read(databaseProvider)
      .approvalsDao
      .printsForOrder(orderId);
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
            const ListTile(title: Text('Riwayat cetak struk')),
            if (events.isEmpty)
              const ListTile(title: Text('Belum ada percobaan cetak.')),
            for (final e in events)
              ListTile(
                  leading: Icon(
                      e.result == 'ok' ? Icons.print : Icons.error_outline),
                  title: Text(
                      '${e.kind == 'copy' ? 'Salinan' : 'Struk'} · ${e.result == 'ok' ? 'Berhasil dikirim' : 'Gagal'}'),
                  subtitle: Text(DateFormat('dd/MM/yyyy HH:mm:ss')
                      .format(e.attemptedAt.toLocal()))),
          ])));
}
