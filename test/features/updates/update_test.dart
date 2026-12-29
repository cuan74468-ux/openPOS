import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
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

const sample = [1, 2, 3, 4];
Map<String, dynamic> asset(
        {String version = '9.10.1', String name = 'Bayo-Kasir.apk'}) =>
    {
      'name': name,
      'state': 'uploaded',
      'size': sample.length,
      'digest': 'sha256:${sha256.convert(sample)}',
      'browser_download_url':
          'https://github.com/cuan74468-ux/openPOS/releases/download/v$version/$name',
    };
Map<String, dynamic> metadata({String version = '9.10.1'}) => {
      'assets': [asset(version: version)],
      'draft': false,
      'prerelease': false,
      'tag_name': 'v$version',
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
  void Function()? beforeSave;
  @override
  Future<PosRelease> latest() async {
    reads++;
    if (offline) throw const SocketException('offline');
    return release;
  }

  @override
  Future<void> download(
      PosRelease release, File file, void Function(double) progress) async {
    events.add('download');
    beforeSave?.call();
    await saveVerified(Stream.value(sample), file, release, progress);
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
        case 'verify':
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
  test('only a stable release, one official APK and valid hash and bounds', () {
    expect(PosRelease.parse(metadata()).bytes, 4);
    for (final change in [
      {'draft': true},
      {'prerelease': true},
      {
        'assets': [asset(), asset()]
      },
      for (final bad in [
        {'name': 'artifacts.zip'},
        {'size': 0},
        {'size': 210 * 1024 * 1024},
        {'digest': null},
        {'digest': 'sha256:123'},
        {'state': 'open'},
        {'browser_download_url': 'https://github.com/example/Bayo-Kasir.apk'}
      ])
        {
          'assets': [
            {...asset(), ...bad}
          ]
        }
    ]) {
      expect(() => PosRelease.parse({...metadata(), ...change}),
          throwsFormatException);
    }
  });
  test('1.8.5 can still check the last release before the rename', () {
    final release = PosRelease.parse({
      ...metadata(version: '1.8.5'),
      'assets': [asset(version: '1.8.5', name: 'BAKSO-LEN-POS.apk')]
    });
    expect(release.url.pathSegments.last, 'BAKSO-LEN-POS.apk');
  });
  test('both names identify one file regardless of asset order', () {
    final old = asset(name: 'BAKSO-LEN-POS.apk');
    final current = asset();
    for (final pair in [
      [old, current],
      [current, old]
    ]) {
      final release = PosRelease.parse({...metadata(), 'assets': pair});
      expect(release.url.pathSegments.last, 'Bayo-Kasir.apk');
      expect(release.hash, sha256.convert(sample).toString());
    }
    for (final bad in [
      [old],
      [old, old, current],
      [old, current, current],
      [
        current,
        {...old, 'size': 9}
      ],
      [
        current,
        {...old, 'browser_download_url': current['browser_download_url']}
      ],
      [
        current,
        {
          ...old,
          'digest': 'sha256:${sha256.convert([9])}'
        }
      ],
      [
        old,
        {...current, 'state': 'open'}
      ],
    ]) {
      expect(() => PosRelease.parse({...metadata(), 'assets': bad}),
          throwsFormatException);
    }
  });
  test('reject unexpected or plaintext redirects', () {
    for (final uri in [
      'http://release-assets.githubusercontent.com/x',
      'https://objects.githubusercontent.com.example.org/x',
      'https://user@objects.githubusercontent.com/x',
      'https://objects.githubusercontent.com:444/x',
      'file:///tmp/file'
    ]) {
      expect(trustedAssetRedirect(Uri.parse(uri)), isFalse);
    }
    expect(
        trustedAssetRedirect(
            Uri.parse('https://release-assets.githubusercontent.com/a?x=y')),
        isTrue);
  });
  test(
      'stream rejects truncated, changed, oversized data and deletes partial bytes',
      () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final target = File('${dir.path}/file.apk');
    for (final bad in [
      [0, 0, 0, 0],
      [1, 2],
      [1, 2, 3, 4, 5]
    ]) {
      await expectLater(
          saveVerified(Stream.value(bad), target, source.release, (_) {}),
          throwsFormatException);
      expect(dir.listSync(), isEmpty);
    }
    await saveVerified(
        Stream.fromIterable([
          [1, 2],
          [3, 4]
        ]),
        target,
        source.release,
        (_) {});
    expect(target.readAsBytesSync(), sample);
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
    source.release = PosRelease.parse(metadata(version: kAppVersion));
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
    'cancel'
  ]) {
    test('installer sequence $scenario', () async {
      final dir = await Directory.systemTemp.createTemp();
      addTearDown(() => dir.delete(recursive: true));
      await u.check();
      var safe = scenario != 'busy cart';
      canInstall = scenario != 'permission';
      reject = scenario == 'invalid';
      if (scenario == 'withdrawn') {
        source.release = PosRelease.parse(metadata(version: kAppVersion));
      }
      if (scenario == 'cancel') source.beforeSave = u.cancelDownload;
      if (scenario == 'new cart') {
        source.beforeSave = () {
          safe = false;
        };
      }
      Future<void> run() => u.install(
          canContinue: () => safe,
          backup: () async {
            source.events.add('backup');
            if (scenario == 'backup failed') throw const FileSystemException();
          },
          cache: () async => dir);
      await Future.wait([run(), run()]);
      expect(u.busy, isFalse);
      if (scenario == 'ok') {
        expect(source.events, ['download', 'verify', 'backup', 'install']);
      } else {
        expect(source.events, isNot(contains('install')));
        expect(File('${dir.path}/pos-update/update.apk').existsSync(), isFalse);
        if (scenario != 'backup failed') {
          expect(source.events, isNot(contains('backup')));
        }
      }
    });
  }
  for (final width in [360.0, 412.0]) {
    testWidgets('update page at $width dp with text at 200%, sale in progress',
        (tester) async {
      useScreen(tester, size: Size(width, 760));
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
      final button = find.widgetWithText(FilledButton, 'Perbarui sekarang');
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
