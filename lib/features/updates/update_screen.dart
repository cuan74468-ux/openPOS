import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_app/core/app_version.dart';
import 'package:pos_app/core/providers/database_provider.dart';
import 'package:pos_app/features/backup/data/snapshot_providers.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/staff/presentation/owner_pin_dialog.dart';
import 'package:pos_app/features/updates/update_controller.dart';

void openUpdates(BuildContext context) {
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const UpdateScreen()));
}

/// Passive in-app notice. Never take focus from the till or cover payment.
class UpdateNotice extends ConsumerStatefulWidget {
  const UpdateNotice({super.key});
  @override
  ConsumerState<UpdateNotice> createState() => _UpdateNoticeState();
}

class _UpdateNoticeState extends ConsumerState<UpdateNotice>
    with WidgetsBindingObserver {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    _timer = Timer.periodic(const Duration(hours: 1), (_) => _check());
  }

  void _check() {
    if (mounted &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      unawaited(ref.read(updateProvider).check());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final version = ref
        .watch(updateProvider.select((u) => u.automatic ? u.available : null));
    if (version == null ||
        ref.watch(cartProvider.select((c) => c.isNotEmpty))) {
      return const SizedBox.shrink();
    }
    return IconButton(
      tooltip: 'Pembaruan $version tersedia',
      icon: const Badge(child: Icon(Icons.system_update_rounded)),
      onPressed: () => openUpdates(context),
    );
  }
}

class UpdateTile extends ConsumerWidget {
  const UpdateTile({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(updateProvider.select((u) => u.available));
    return ListTile(
      leading: const Icon(Icons.system_update_rounded),
      title: const Text('Pembaruan aplikasi'),
      subtitle: Text(
          version == null ? 'Versi $kAppVersion' : 'Versi $version tersedia'),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => openUpdates(context),
    );
  }
}

class UpdateScreen extends ConsumerStatefulWidget {
  const UpdateScreen({super.key});
  @override
  ConsumerState<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends ConsumerState<UpdateScreen>
    with WidgetsBindingObserver {
  bool _authorizing = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final u = ref.read(updateProvider);
      await u.init();
      if (mounted && u.automatic && u.available != null && u.release == null) {
        await u.check(manual: true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(ref.read(updateProvider).refreshPermission());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _safe() =>
      mounted &&
      ModalRoute.of(context)?.isCurrent == true &&
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
      ref.read(cartProvider).isEmpty;

  Future<void> _install() async {
    if (_authorizing || !_safe()) return;
    final controller = ref.read(updateProvider);
    final offer = controller.release;
    if (controller.busy || offer == null) return;
    setState(() => _authorizing = true);
    try {
      if (!await authorizeSettings(context, ref.read(databaseProvider),
              initialSetup: true) ||
          !_safe()) {
        return;
      }
      await controller.install(
          canContinue: _safe,
          backup: () => ref.read(snapshotCoordinatorProvider).beforeUpdate(),
          cache: updateCache);
    } finally {
      if (mounted) setState(() => _authorizing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = ref.watch(updateProvider);
    final occupied = ref.watch(cartProvider.select((c) => c.isNotEmpty));
    final text = Theme.of(context).textTheme;
    final offer = u.release;
    final phase = u.phase;
    final label = switch (phase) {
      UpdatePhase.checking => 'Memeriksa versi…',
      UpdatePhase.downloading => 'Mengunduh ${(u.progress * 100).floor()}%',
      UpdatePhase.verifying => 'Memeriksa berkas dan tanda tangan…',
      UpdatePhase.backup => 'Mencadangkan dan memeriksa data toko…',
      UpdatePhase.installing => 'Membuka pemasang Android…',
      UpdatePhase.idle => '',
    };
    final locked = u.busy || _authorizing;
    return PopScope(
        canPop: !locked || phase == UpdatePhase.checking && !_authorizing,
        child: Scaffold(
          appBar:
              AppBar(title: const FittedBox(child: Text('Pembaruan aplikasi'))),
          body: SafeArea(
              child: ListView(padding: const EdgeInsets.all(16), children: [
            Text('Versi terpasang $kAppVersion', style: text.titleMedium),
            const SizedBox(height: 16),
            if (u.available != null)
              Text('Versi ${u.available} tersedia', style: text.titleLarge),
            if (offer != null) ...[
              const SizedBox(height: 8),
              Text(
                  'Unduhan ${(offer.bytes / 1000000).toStringAsFixed(1).replaceAll('.', ',')} MB. Gunakan Wi-Fi bila perlu.'),
              const SizedBox(height: 8),
              const Text(
                  'Data toko akan dicadangkan di HP sebelum pemasangan. Pilih Perbarui saat Android meminta persetujuan.'),
              if (occupied)
                const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text(
                        'Selesaikan atau simpan pesanan di keranjang lebih dulu.',
                        style: TextStyle(fontWeight: FontWeight.bold))),
            ],
            if (u.busy) ...[
              const SizedBox(height: 16),
              Text(label, semanticsLabel: label),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                  value: phase == UpdatePhase.downloading ? u.progress : null),
              if (phase == UpdatePhase.downloading)
                TextButton(
                    onPressed: u.cancelDownload,
                    child: const Text('Batalkan unduhan')),
            ] else ...[
              if (u.message != null)
                Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child:
                        Semantics(liveRegion: true, child: Text(u.message!))),
              const SizedBox(height: 16),
              if (offer != null) ...[
                FilledButton(
                    onPressed: occupied || locked
                        ? null
                        : u.needsPermission
                            ? u.permission
                            : _install,
                    child: Text(
                        u.needsPermission
                            ? 'Buka izin pemasangan'
                            : 'Perbarui sekarang',
                        textAlign: TextAlign.center)),
                OutlinedButton(
                    onPressed: locked ? null : () => Navigator.pop(context),
                    child: const Text('Nanti saja')),
              ],
              if (offer == null)
                FilledButton(
                    onPressed: locked ? null : () => u.check(manual: true),
                    child: const Text('Periksa pembaruan',
                        textAlign: TextAlign.center))
              else
                TextButton(
                    onPressed: locked ? null : () => u.check(manual: true),
                    child: const Text('Periksa lagi')),
            ],
            const SizedBox(height: 16),
            const Divider(),
            SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Cek otomatis'),
                subtitle: const Text(
                    'Sekali sehari saat kasir dibuka atau aktif kembali. Pemberitahuan muncul di dalam aplikasi.'),
                value: u.automatic,
                onChanged: u.ready && !locked ? u.setAutomatic : null),
            const SizedBox(height: 10),
            Text(
                'Kasir tetap berfungsi tanpa internet. Pemeriksaan versi dan unduhan memakai GitHub resmi. Data toko tidak ikut dikirim.',
                style: text.bodyMedium),
          ])),
        ));
  }
}
