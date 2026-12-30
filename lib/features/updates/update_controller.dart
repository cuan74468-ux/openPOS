import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_app/core/app_version.dart';
import 'package:pos_app/features/updates/release.dart';

const updateChannel = MethodChannel('id.linggauai.kasirumkm/update');
final releaseSourceProvider = Provider<ReleaseSource>((ref) => VersionFeed());
final updateProvider = ChangeNotifierProvider<UpdateController>(
    (ref) => UpdateController(ref.watch(releaseSourceProvider)));

bool autoDue(int last, int now) =>
    last <= 0 ||
    last > now ||
    now - last >= const Duration(days: 1).inMilliseconds;

enum UpdatePhase { idle, checking, picking, verifying, backup, installing }

class UpdateController extends ChangeNotifier {
  UpdateController(this.source);
  final ReleaseSource source;
  Future<void>? _init;
  bool _closed = false;
  int _checked = 0;
  bool automatic = true;
  bool ready = false;
  bool _saving = false;
  bool needsPermission = false;
  String? available;
  PosRelease? release;
  String? message;
  UpdatePhase phase = UpdatePhase.idle;
  bool get busy => phase != UpdatePhase.idle || _saving;

  void _change(UpdatePhase next) {
    phase = next;
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    source.cancel();
    super.dispose();
  }

  Future<void> init() => _init ??= _load();

  bool _validNotice(String value) {
    try {
      return newerThan(value, kAppVersion);
    } on FormatException {
      return false;
    }
  }

  Future<void> _load() async {
    try {
      final p =
          await updateChannel.invokeMapMethod<String, dynamic>('prefs') ?? {};
      automatic = p['auto'] != false;
      _checked = p['checked'] as int? ?? 0;
      final saved = p['version'];
      if (saved is String && _validNotice(saved)) {
        available = saved;
      }
      ready = true;
    } catch (_) {
      _init = null;
      message = 'Pengaturan pembaruan belum bisa dibaca. Coba lagi.';
    }
    _change(UpdatePhase.idle);
  }

  Future<void> setAutomatic(bool value) async {
    if (_closed || !ready || busy) return;
    _saving = true;
    notifyListeners();
    try {
      await updateChannel.invokeMethod<void>('remember', {'auto': value});
      automatic = value;
      message = null;
    } catch (_) {
      message = 'Pengaturan belum tersimpan. Coba lagi.';
    }
    _saving = false;
    _change(UpdatePhase.idle);
  }

  Future<void> check({bool manual = false}) async {
    await init();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (_closed ||
        !ready ||
        busy ||
        (!manual && (!automatic || !autoDue(_checked, now)))) {
      return;
    }
    message = null;
    _change(UpdatePhase.checking);
    try {
      _checked = now;
      await updateChannel.invokeMethod<void>('remember', {'checked': now});
      if (_closed) return;
      final latest = await source.latest();
      if (_closed) return;
      final newer = latest.offeredTo(kAppVersion, int.parse(kAppBuildNumber));
      release = newer ? latest : null;
      available = release?.version;
      await updateChannel
          .invokeMethod<void>('remember', {'version': available ?? ''});
      message = newer
          ? null
          : latest.version == kAppVersion &&
                  latest.build == int.parse(kAppBuildNumber)
              ? 'Versi terpasang sudah yang terbaru.'
              : 'Belum ada pembaruan untuk versi ini.';
      needsPermission = false;
    } catch (_) {
      available = null;
      release = null;
      needsPermission = false;
      message =
          'Belum bisa memeriksa versi. Kasir tetap bisa dipakai. Coba lagi saat ada internet.';
    } finally {
      _change(UpdatePhase.idle);
    }
  }

  Future<void> permission() async {
    if (_closed || busy || !needsPermission || release == null) return;
    try {
      await updateChannel.invokeMethod<void>('permission');
    } catch (_) {
      message =
          'Buka pengaturan Android untuk mengizinkan pemasangan dari aplikasi ini.';
      _change(UpdatePhase.idle);
    }
  }

  Future<void> refreshPermission() async {
    if (!needsPermission || busy) return;
    try {
      if (await updateChannel.invokeMethod<bool>('allowed') == true) {
        needsPermission = false;
        message = 'Izin diterima. Ketuk Pilih APK untuk melanjutkan.';
        _change(UpdatePhase.idle);
      }
    } catch (_) {/* The user can return to Android settings. */}
  }

  /// The system picker grants access to one local document. The payment
  /// provider delivers it independently. Never trust the name or origin.
  Future<void> install({
    required bool Function() canContinue,
    required Future<void> Function() backup,
  }) async {
    final offer = release;
    if (_closed || busy || offer == null || !canContinue()) return;
    message = null;
    _change(UpdatePhase.checking);
    var staged = false;
    var handedOff = false;
    void guard() {
      if (_closed || !canContinue()) throw const _Interrupted();
    }

    Future<void> confirmOffer() async {
      final current = await source.latest();
      guard();
      if (!offer.matches(current)) throw const _Withdrawn();
    }

    try {
      await confirmOffer();
      if (await updateChannel.invokeMethod<bool>('allowed') != true) {
        needsPermission = true;
        message =
            'Izinkan pemasangan dari aplikasi ini di setelan Android. Setelah itu, kembali dan pilih APK. Anda tetap menentukan apakah pembaruan dipasang.';
        return;
      }
      needsPermission = false;
      guard();
      final details = {
        'hash': offer.hash,
        'bytes': offer.bytes,
        'version': offer.version,
        'build': offer.build,
      };
      _change(UpdatePhase.picking);
      staged = true;
      final picked = await updateChannel.invokeMethod<bool>('pick', details);
      if (picked != true) throw const _Interrupted();
      guard();
      _change(UpdatePhase.verifying);
      await updateChannel.invokeMethod<void>('verify', details);
      guard();
      _change(UpdatePhase.checking);
      await confirmOffer();
      _change(UpdatePhase.backup);
      await backup();
      guard();
      _change(UpdatePhase.installing);
      await updateChannel.invokeMethod<void>('install', details);
      handedOff = true;
      message =
          'Cadangan tersimpan di HP. Jika pemasangan dibatalkan, versi lama tetap bisa dipakai.';
    } catch (e) {
      if (e is _Interrupted) {
        message = 'Pembaruan dibatalkan. Versi lama tetap bisa dipakai.';
      } else if (phase == UpdatePhase.checking) {
        available = null;
        release = null;
        needsPermission = false;
        message = e is _Withdrawn
            ? 'Pembaruan berubah atau ditarik. Periksa lagi.'
            : 'Versi belum bisa dikonfirmasi. Periksa koneksi dan coba lagi.';
        try {
          await updateChannel.invokeMethod<void>('remember', {'version': ''});
        } catch (_) {/* A notification alone cannot start installation. */}
      } else if (phase == UpdatePhase.backup) {
        message =
            'Cadangan belum berhasil dibuat atau diperiksa. Cek ruang HP. Pemasangan dihentikan.';
      } else if (phase == UpdatePhase.verifying ||
          e is PlatformException && e.code == 'invalid') {
        message =
            'APK tidak cocok dengan pembaruan resmi. Unduh ulang dari akses pembelian Anda.';
      } else if (phase == UpdatePhase.installing) {
        message =
            'Pemasang Android belum bisa dibuka. Periksa izin pemasangan.';
      } else {
        message = 'APK belum bisa dibaca. Periksa berkas dan ruang kosong HP.';
      }
    } finally {
      if (staged && !handedOff) {
        try {
          await updateChannel.invokeMethod<void>('discard');
        } catch (_) {/* Cache is also cleared on the next selection. */}
      }
      _change(UpdatePhase.idle);
    }
  }
}

class _Interrupted implements Exception {
  const _Interrupted();
}

class _Withdrawn implements Exception {
  const _Withdrawn();
}
