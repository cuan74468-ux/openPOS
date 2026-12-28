import 'package:flutter/material.dart';
import 'package:pos_app/l10n/pos_locale.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pos_app/features/onboarding/domain/business_type.dart';
import 'package:pos_app/features/onboarding/domain/country_default.dart';
import 'package:pos_app/features/onboarding/presentation/onboarding_notifier.dart';
import 'package:pos_app/features/shifts/shift_settings.dart';

/// Setup for Indonesian stores. Training is offered only on an empty device.
class TokoIndonesia extends ConsumerStatefulWidget {
  const TokoIndonesia({super.key, this.latihan});
  final VoidCallback? latihan;

  @override
  ConsumerState<TokoIndonesia> createState() => _TokoIndonesiaState();
}

class _TokoIndonesiaState extends ConsumerState<TokoIndonesia> {
  final _name = TextEditingController();
  BusinessType _type = BusinessType.foodTruck;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_busy) return;
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Isi nama usaha yang akan dicetak di struk.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final setup = ref.read(onboardingNotifierProvider.notifier)
      ..setBusinessName(_name.text)
      ..setBusinessType(_type)
      ..setCountry(tokoIndonesia);
    try {
      await setup.finish();
      if (mounted) context.go(kCloseDayRoute);
    } catch (_) {
      if (!mounted) return;
      setup.setSaving(false);
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text(
            'Pengaturan belum tersimpan. Periksa ruang penyimpanan lalu coba lagi.'),
      ));
    }
  }

  Future<void> _chooseType() async {
    final choice = await showModalBottomSheet<BusinessType>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
          child: ListView(shrinkWrap: true, children: [
        for (final type in BusinessType.values)
          ListTile(
            key: ValueKey('business-${type.name}'),
            title: Text(type.label),
            selected: type == _type,
            trailing: type == _type ? const Icon(Icons.check_rounded) : null,
            onTap: () => Navigator.pop(ctx, type),
          ),
      ])),
    );
    if (mounted && choice != null) setState(() => _type = choice);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Scaffold(
        body: SafeArea(
            child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  Image.asset('assets/images/app_icon_144.png',
                      width: 52, height: 52, excludeFromSemantics: true),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(kasirName,
                            style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w900,
                                letterSpacing: -0.6)),
                        Text('Linggau AI Studio',
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(color: cs.onSurfaceVariant)),
                      ])),
                ]),
                const SizedBox(height: 20),
                Text('Siapkan usaha Anda',
                    style: theme.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Nama usaha akan tampil di struk dan laporan.'),
                const SizedBox(height: 18),
                TextField(
                  key: const ValueKey('nama-usaha'),
                  controller: _name,
                  enabled: !_busy,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: InputDecoration(
                      labelText: 'Nama usaha',
                      hintText: 'Contoh: Pempek Musi',
                      errorText: _error,
                      errorMaxLines: 4,
                      border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 18),
                InkWell(
                  key: const ValueKey('jenis-usaha'),
                  onTap: _busy ? null : _chooseType,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                        labelText: 'Jenis usaha',
                        suffixIcon: Icon(Icons.expand_more),
                        border: OutlineInputBorder()),
                    child: Text(_type.label),
                  ),
                ),
                const SizedBox(height: 18),
                Text('Indonesia  •  Rupiah  •  $jamPerangkat',
                    style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                Text(
                    'Pajak dan tip belum aktif. Pengaturan bisa diubah di Fitur usaha → Atur fitur.',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(height: 18),
                FilledButton(
                  key: const ValueKey('mulai-usaha'),
                  onPressed: _busy ? null : _start,
                  child: Text(_busy ? 'Menyimpan…' : 'Lanjut ke kas awal',
                      textAlign: TextAlign.center),
                ),
                if (widget.latihan != null) ...[
                  const SizedBox(height: 8),
                  TextButton(
                      onPressed: _busy ? null : widget.latihan,
                      key: const ValueKey('setup-sample'),
                      child: const Text('Coba toko latihan',
                          textAlign: TextAlign.center)),
                ],
              ],
            )),
      ),
    )));
  }
}
