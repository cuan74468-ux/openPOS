import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pos_app/core/app_version.dart';
import 'package:pos_app/features/updates/release.dart';

const updateChannel = MethodChannel('id.linggauai.kasirumkm/update');
final releaseSourceProvider =
    Provider<ReleaseSource>((ref) => GitHubReleases());
final updateProvider = ChangeNotifierProvider<UpdateController>(
    (ref) => UpdateController(ref.watch(releaseSourceProvider)));

bool autoDue(int last, int now) =>
    last <= 0 ||
    last > now ||
    now - last >= const Duration(days: 1).inMilliseconds;

enum UpdatePhase { idle, checking, downloading, verifying, backup, installing }

class UpdateController extends ChangeNotifier {
  UpdateController(this.source);
  final ReleaseSource source;
  Future<void>? _init;
  bool _closed = false;
  bool _cancelled = false;
  int _checked = 0;
  bool automatic = true;
  bool ready = false;
  bool needsPermission = false;
  String? available;
  PosRelease? release;
  String? message;
  double progress = 0;
  UpdatePhase phase = UpdatePhase.idle;
  bool get busy => phase != UpdatePhase.idle;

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

  Future<void> _load() async {
    try {
      final p =
          await updateChannel.invokeMapMethod<String, dynamic>('prefs') ?? {};
      automatic = p['auto'] != false;
      _checked = p['checked'] as int? ?? 0;
      final saved = p['version'];
      if (saved is String &&
          saved.isNotEmpty &&
          newerThan(saved, kAppVersion)) {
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
    if (!ready || busy) return;
    try {
      await updateChannel.invokeMethod<void>('remember', {'auto': value});
      automatic = value;
      message = null;
    } catch (_) {
      message = 'Pengaturan belum tersimpan. Coba lagi.';
    }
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
    _change(UpdatePhase.checking);
    try {
      _checked = now;
      await updateChannel.invokeMethod<void>('remember', {'checked': now});
      if (_closed) return;
      final latest = await source.latest();
      if (_closed) return;
      final newer = newerThan(latest.version, kAppVersion);
      release = newer ? latest : null;
      available = release?.version;
      await updateChannel
          .invokeMethod<void>('remember', {'version': available ?? ''});
      message = newer ? null : 'Versi terpasang sudah yang terbaru.';
      needsPermission = false;
    } catch (_) {
      message =
          'Belum bisa memeriksa versi. Kasir tetap bisa dipakai. Coba lagi saat ada internet.';
    } finally {
      _change(UpdatePhase.idle);
    }
  }

  void cancelDownload() {
    if (phase != UpdatePhase.downloading) return;
    _cancelled = true;
    source.cancel();
  }

  Future<void> permission() async {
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
        message = 'Izin diterima. Tekan Perbarui sekarang untuk melanjutkan.';
        _change(UpdatePhase.idle);
      }
    } catch (_) {/* The user can return to Android settings. */}
  }

  /// Re-fetch before downloading. A withdrawn or superseded offer can
  /// never be installed from a remembered version, or after a cart change.
  Future<void> install({
    required bool Function() canContinue,
    required Future<void> Function() backup,
    required Future<Directory> Function() cache,
  }) async {
    final offer = release;
    if (_closed || busy || offer == null || !canContinue()) return;
    _cancelled = false;
    message = null;
    progress = 0;
    _change(UpdatePhase.checking);
    File? target;
    var handedOff = false;
    void guard() {
      if (_closed || _cancelled || !canContinue()) throw const _Interrupted();
    }

    try {
      if (await updateChannel.invokeMethod<bool>('allowed') != true) {
        needsPermission = true;
        message =
            'Android perlu izin pemasangan dari aplikasi ini. Setelah memberi izin, kembali ke sini. Anda tetap memilih saat memasang.';
        return;
      }
      needsPermission = false;
      guard();
      final current = await source.latest();
      guard();
      if (current.version != offer.version ||
          current.hash != offer.hash ||
          current.bytes != offer.bytes) {
        release = null;
        available = null;
        message =
            'Versi yang tersedia berubah. Periksa lagi sebelum melanjutkan.';
        return;
      }
      final folder = await cache();
      target = File('${folder.path}/pos-update/update.apk');
      guard();
      _change(UpdatePhase.downloading);
      await source.download(offer, target, (value) {
        if (!_closed && !_cancelled && phase == UpdatePhase.downloading) {
          progress = value;
          notifyListeners();
        }
      });
      guard();
      final details = {
        'hash': offer.hash,
        'bytes': offer.bytes,
        'version': offer.version
      };
      _change(UpdatePhase.verifying);
      await updateChannel.invokeMethod<void>('verify', details);
      guard();
      _change(UpdatePhase.backup);
      await backup();
      guard();
      _change(UpdatePhase.installing);
      await updateChannel.invokeMethod<void>('install', details);
      handedOff = true;
      message =
          'Cadangan tersimpan di HP. Jika pemasangan dibatalkan, versi lama tetap bisa dipakai.';
    } catch (e) {
      if (e is _Interrupted || _cancelled) {
        message = 'Pembaruan dibatalkan. Versi lama tetap bisa dipakai.';
      } else if (phase == UpdatePhase.backup) {
        message =
            'Cadangan belum berhasil dibuat atau diperiksa. Cek ruang HP. Pemasangan dihentikan.';
      } else if (phase == UpdatePhase.verifying ||
          e is FormatException ||
          e is PlatformException && e.code == 'invalid') {
        message = 'Berkas pembaruan tidak lolos pemeriksaan. Tidak dipasang.';
      } else if (phase == UpdatePhase.installing) {
        message =
            'Pemasang Android belum bisa dibuka. Periksa izin pemasangan.';
      } else {
        message =
            'Pembaruan belum berhasil. Periksa internet dan ruang kosong HP, lalu coba lagi.';
      }
    } finally {
      if (!handedOff && target != null) {
        try {
          await target.delete();
        } on FileSystemException {/* Already absent. */}
      }
      _change(UpdatePhase.idle);
    }
  }
}

class _Interrupted implements Exception {
  const _Interrupted();
}

Future<Directory> updateCache() => getTemporaryDirectory();
