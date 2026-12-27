import 'package:flutter/material.dart';
import 'package:pos_app/core/database/app_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/features/vouchers/domain/voucher_service.dart';
import 'package:pos_app/features/vouchers/domain/vouchers_provider.dart';
import 'package:pos_app/shared/widgets/shop_input.dart';

class VouchersScreen extends ConsumerWidget {
  const VouchersScreen({super.key});
  Future<void> _add(
      BuildContext context, VoucherService svc, bool percent) async {
    final kind = percent ? 'percent' : 'amount';
    final fields = await shopInput(
        context,
        'Voucher baru',
        [
          (label: 'Kode voucher', initial: null),
          (label: percent ? 'Potongan (%)' : 'Potongan (Rp)', initial: ''),
          (label: 'Minimal belanja (Rp)', initial: '0'),
          (label: 'Batas pakai (0 tanpa batas)', initial: '0'),
          (label: 'Masa aktif (hari, 0 tanpa batas)', initial: '0'),
        ],
        rupiah: {if (!percent) 1, 2},
        validate: (v) => int.tryParse(v[3]) == null ||
                int.tryParse(v[4]) == null ||
                int.parse(v[4]) > 36500
            ? 'Isi batas pakai dan hari dengan bilangan bulat.'
            : voucherSpecProblem(
                code: v[0], kind: kind, value: shopNumber(v[1])!));
    if (fields == null || !context.mounted) return;
    final days = int.parse(fields[4]);
    final now = DateTime.now();
    try {
      if (await svc.byCode(fields.first) != null) throw ArgumentError();
      await svc.add(
          code: fields.first,
          kind: kind,
          value: shopNumber(fields[1])!,
          minSpend: shopNumber(fields[2])!,
          maxUses: int.parse(fields[3]),
          validUntil: days == 0
              ? null
              : DateTime(now.year, now.month, now.day + days)
                  .subtract(const Duration(seconds: 1)));
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Gagal menyimpan. Periksa kode voucher agar tidak sama.')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final svc = VoucherService(ref.read(databaseProvider));
    final uses = ref.watch(voucherUsesProvider).valueOrNull;
    return Scaffold(
        appBar: AppBar(title: const Text('Voucher belanja')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Text(
              'Buat potongan belanja agar bisa dipilih saat pembayaran.'),
          if (ref.watch(vouchersProvider).valueOrNull?.isEmpty == true)
            const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Belum ada voucher')),
          FilledButton(
              onPressed: () => _add(context, svc, false),
              child: const Text('Tambah potongan rupiah')),
          OutlinedButton(
              onPressed: () => _add(context, svc, true),
              child: const Text('Tambah potongan persen')),
          for (final v
              in ref.watch(vouchersProvider).valueOrNull ?? const <Voucher>[])
            SwitchListTile(
                title: Text(
                    '${v.code} · ${v.kind == "percent" ? "${shopQty(v.value)}%" : "Rp ${shopQty(v.value)}"}'),
                subtitle: Text(
                    'Min. Rp ${shopQty(v.minSpend)} · ${uses?[v.id] ?? 0} kali dipakai${v.maxUses > 0 ? " dari ${v.maxUses}" : ""}'
                    '${v.validUntil == null ? "" : " · hingga ${v.validUntil.toString().split(" ").first}"}'),
                value: v.isActive,
                onChanged: (on) => svc.setActive(v.id, on)),
        ]));
  }
}
