import 'dart:async';
import 'dart:io';

import 'dart:convert';
import 'package:pos_app/features/updates/buyer_portal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pos_app/core/app_version.dart';
import 'package:pos_app/features/cart/domain/cart_item.dart';
import 'package:pos_app/features/cart/presentation/providers/cart_notifier.dart';
import 'package:pos_app/features/updates/release.dart';
import 'package:pos_app/features/updates/update_controller.dart';
import 'package:pos_app/features/updates/update_screen.dart';

import '../../layout/layout_support.dart';

Map<String, dynamic> metadata({String version = '9.10.1', int build = 501}) => {
      'schema': 1,
      'package': 'id.linggauai.kasirumkm',
      'version': version,
      'build': build,
      'bytes': 95445728,
      'sha256': 'a' * 64,
      'available': true,
    };

class _FullCart extends CartNotifier {
  @override
  List<CartItem> build() => [
        CartItem(
            productId: 1,
            name: 'Mi',
            unitPrice: 1000,
            quantity: 1,
            isTaxable: false)
      ];
}

class _Source implements ReleaseSource {
  int reads = 0;
  bool offline = false;
  PosRelease release = PosRelease.parse(metadata());
  List<String> events = [];
  bool cancelPicker = false;
  void Function()? afterPick;
  @override
  Future<PosRelease> latest() async {
    reads++;
    if (offline) throw const SocketException('offline');
    return release;
  }

  @override
  void cancel() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _Source source;
  late Map<String, dynamic> prefs;
  late UpdateController u;
  late bool canInstall;
  late bool reject;
  setUp(() {
    prefs = {};
    source = _Source();
    canInstall = true;
    reject = false;
    u = UpdateController(source);
    messenger.setMockMethodCallHandler(updateChannel, (call) async {
      switch (call.method) {
        case 'prefs':
          return prefs;
        case 'remember':
          prefs.addAll(Map<String, dynamic>.from(call.arguments as Map));
          return null;
        case 'allowed':
          return canInstall;
        case 'pick':
          expect((call.arguments as Map)['build'], 501);
          expect((call.arguments as Map)['bytes'], 95445728);
          source.events.add('pick');
          source.afterPick?.call();
          return !source.cancelPicker;
        case 'discard':
          source.events.add('discard');
          return null;
        case 'verify':
          expect((call.arguments as Map)['hash'], 'a' * 64);
          source.events.add('verify');
          if (reject) throw PlatformException(code: 'invalid');
          return null;
        case 'install':
          source.events.add('install');
          return null;
        default:
          throw UnsupportedError(call.method);
      }
    });
  });
  tearDown(() {
    u.dispose();
    messenger.setMockMethodCallHandler(updateChannel, null);
  });
  test('numeric ordering, rollback and invalid tags', () {
    expect(newerThan('1.10.0', '1.9.99'), isTrue);
    expect(newerThan('1.8.4', '1.8.5'), isFalse);
    expect(newerThan(kAppVersion, kAppVersion), isFalse);
    for (final v in ['1.9', '01.2.3', '1.0.12-beta', '2.1.4/../', 'x.8.0']) {
      expect(
          () => PosRelease.parse(metadata(version: v)), throwsFormatException);
    }
  });
  test('version and build must both increase and the offer must be open', () {
    for (final change in [
      {'available': false},
      {'version': kAppVersion},
      {'version': '1.1.0'},
      {'build': 1},
      {'build': int.parse(kAppBuildNumber)},
    ]) {
      expect(
          PosRelease.parse({...metadata(), ...change})
              .offeredTo(kAppVersion, int.parse(kAppBuildNumber)),
          isFalse);
    }
    expect(source.release.offeredTo(kAppVersion, int.parse(kAppBuildNumber)),
        isTrue);
  });
  test('rejects URLs, credentials, malformed fields and other packages', () {
    for (final change in [
      {'schema': 2},
      {'schema': 1.0},
      {'url': 'https://example.org'},
      {'token': 'ignored'},
      {'package': 'other'},
      {'build': 0},
      {'build': 1.9},
      {'build': 2100000001},
      {'available': 1},
      {'bytes': 0},
      {'bytes': 209715201},
      {'bytes': '1'},
      {'sha256': null},
      {'sha256': 'F' * 64},
      {'sha256': 'a' * 63},
    ]) {
      expect(() => PosRelease.parse({...metadata(), ...change}),
          throwsFormatException);
    }
    for (final key in metadata().keys) {
      expect(() => PosRelease.parse(metadata()..remove(key)),
          throwsFormatException);
    }
  });
  test('feed accepts only bounded, complete JSON without redirects', () async {
    final body = utf8.encode(jsonEncode(metadata()));
    Future<PosRelease> read(
            {int status = 200,
            String? mime = 'application/json',
            int length = -1,
            List<int>? bytes}) =>
        readManifest(
            Stream.fromIterable(
                [body.take(10).toList(), bytes ?? body.skip(10).toList()]),
            status: status,
            mime: mime,
            size: length);
    expect((await read()).version, '9.10.1');
    expect((await read(length: body.length)).build, 501);
    for (final status in [301, 302, 307, 403, 404, 500]) {
      await expectLater(read(status: status), throwsFormatException);
    }
    for (final mime in ['text/html', null, 'application/octet-stream']) {
      await expectLater(read(mime: mime), throwsFormatException);
    }
    await expectLater(read(length: body.length - 1), throwsFormatException);
    await expectLater(read(length: 1025), throwsFormatException);
    await expectLater(
        read(bytes: List.filled(1024, 32)), throwsFormatException);
    await expectLater(read(bytes: [255]), throwsFormatException);
    await expectLater(read(bytes: []), throwsFormatException);
  });
  test(
      'buyer portal is fixed HTTPS, never a direct file, left off without a verified store',
      () {
    expect(
        buyerPortal('toko-uji')?.toString(), 'https://toko-uji.myr.id/portal');
    for (final bad in [
      '',
      'a.b',
      'a-',
      '-b',
      'a/b',
      'name@bad',
      'name?x',
      'a:443',
      'a#x',
      'a' * 64,
      'https://example.org'
    ]) {
      expect(buyerPortal(bad), isNull);
    }
  });
  test('deployed manifest has only product metadata', () async {
    final data = await File('landing/version.json').readAsBytes();
    final release = await readManifest(Stream.value(data),
        status: 200, mime: 'application/json', size: data.length);
    expect(release.build, lessThanOrEqualTo(int.parse(kAppBuildNumber)));
    expect(newerThan(release.version, kAppVersion), isFalse);
  });
  test('bad cached notice cannot enable an offer or override opt-out',
      () async {
    prefs = {'version': 'not a version', 'auto': false};
    await u.check();
    expect(u.ready, isTrue);
    expect(u.available, isNull);
    expect(source.reads, 0);
    expect(u.release, isNull);
  });
  test('withdrawn or unreachable offer is no longer actionable', () async {
    await u.check();
    expect(u.release, isNotNull);
    source.offline = true;
    await u.check(manual: true);
    expect(u.release, isNull);
    expect(u.available, isNull);
    source.offline = false;
    source.release = PosRelease.parse({...metadata(), 'available': false});
    await u.check(manual: true);
    expect(u.release, isNull);
    expect(prefs['version'], '');
    expect(u.message, contains('Belum ada pembaruan'));
  });
  test(
      'once per day, including concurrent resumes, persisted opt-out and manual check',
      () async {
    expect(autoDue(100, 100 + 86400000), isTrue);
    expect(autoDue(100, 99), isTrue);
    expect(autoDue(100, 100 + 86399999), isFalse);
    await Future.wait([u.check(), u.check()]);
    await u.check();
    expect(source.reads, 1);
    await u.setAutomatic(false);
    prefs['checked'] = 1;
    final next = UpdateController(source);
    addTearDown(next.dispose);
    await next.check();
    expect(next.automatic, isFalse);
    expect(source.reads, 1);
    await next.check(manual: true);
    expect(source.reads, 2);
    expect(next.available, '9.10.1');
  });
  test('offline is recoverable and current version has no offer', () async {
    source.offline = true;
    await u.check();
    expect(u.message, contains('Kasir tetap'));
    expect(u.busy, isFalse);
    source.offline = false;
    source.release = PosRelease.parse(
        metadata(version: kAppVersion, build: int.parse(kAppBuildNumber)));
    await u.check(manual: true);
    expect(u.available, isNull);
    expect(u.message, contains('terbaru'));
  });
  for (final scenario in [
    'ok',
    'busy cart',
    'new cart',
    'permission',
    'invalid',
    'backup failed',
    'withdrawn',
    'cancel',
    'changed digest',
    'changed build',
    'withdrawn after pick',
    'offline after pick',
    'cart after backup'
  ]) {
    test('installer sequence $scenario', () async {
      await u.check();
      var safe = scenario != 'busy cart';
      canInstall = scenario != 'permission';
      reject = scenario == 'invalid';
      if (scenario == 'withdrawn') {
        source.release = PosRelease.parse(
            metadata(version: kAppVersion, build: int.parse(kAppBuildNumber)));
      }
      source.cancelPicker = scenario == 'cancel';
      source.afterPick = () {
        if (scenario == 'new cart') safe = false;
        if (scenario == 'withdrawn after pick') {
          source.release =
              PosRelease.parse({...metadata(), 'available': false});
        }
        if (scenario == 'changed digest') {
          source.release =
              PosRelease.parse({...metadata(), 'sha256': 'b' * 64});
        }
        if (scenario == 'changed build') {
          source.release = PosRelease.parse(metadata(build: 502));
        }
        if (scenario == 'offline after pick') source.offline = true;
      };
      Future<void> run() => u.install(
          canContinue: () => safe,
          backup: () async {
            source.events.add('backup');
            if (scenario == 'backup failed') throw const FileSystemException();
            if (scenario == 'cart after backup') safe = false;
          });
      await Future.wait([run(), run()]);
      expect(u.busy, isFalse);
      if (scenario == 'ok') {
        expect(source.events, ['pick', 'verify', 'backup', 'install']);
      } else {
        expect(source.events, isNot(contains('install')));
        if (source.events.contains('pick')) {
          expect(source.events.last, 'discard');
        }
        if (scenario != 'backup failed' && scenario != 'cart after backup') {
          expect(source.events, isNot(contains('backup')));
        }
      }
    });
  }
  for (final width in [360.0, 412.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('update page at $width dp, scale $scale, sale in progress',
          (tester) async {
        useScreen(tester, size: Size(width, 760), textScale: scale);
        final container = ProviderContainer(overrides: [
          releaseSourceProvider.overrideWithValue(source),
          cartProvider.overrideWith(_FullCart.new),
        ]);
        addTearDown(container.dispose);
        await tester.pumpWidget(UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: UpdateScreen())));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Periksa pembaruan'));
        await tester.pumpAndSettle();
        expect(container.read(updateProvider).available, '9.10.1');
        expect(find.textContaining('bukti pembelian'), findsOneWidget);
        final button = find.widgetWithText(FilledButton, 'Pilih APK');
        await tester.scrollUntilVisible(
            find.textContaining('Selesaikan atau simpan'), 130,
            maxScrolls: 12);
        await tester.pumpAndSettle();
        expect(find.textContaining('Selesaikan atau simpan'), findsOneWidget);
        await tester.scrollUntilVisible(button, 130, maxScrolls: 12);
        expect(tester.widget<FilledButton>(button).onPressed, isNull);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
