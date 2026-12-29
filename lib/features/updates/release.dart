import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:pos_app/core/build_flags.dart' show kPosUpdates;

const _repository = 'cuan74468-ux/openPOS';
const _apk = 'Bayo-Kasir.apk';
// Android 1.8.5 filters the release by this exact name, including case.
const _legacyApk = 'BAKSO-LEN-POS.apk';
const _maxBytes = 200 * 1024 * 1024;
const _latest = 'https://api.github.com/repos/$_repository/releases/latest';

/// Stable releases only. Compare numbers, never lexicographically.
List<int> _parts(String v) {
  if (!RegExp(r'^(0|[1-9]\d{0,5})\.(0|[1-9]\d{0,5})\.(0|[1-9]\d{0,5})$')
      .hasMatch(v)) {
    throw const FormatException();
  }
  return v.split('.').map(int.parse).toList();
}

bool newerThan(String candidate, String installed) {
  final a = _parts(candidate), b = _parts(installed);
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

class PosRelease {
  const PosRelease._(this.version, this.bytes, this.hash, this.fileName);
  final String version;
  final int bytes;
  final String hash;
  final String fileName;
  Uri get url => Uri.https(
      'github.com', '/$_repository/releases/download/v$version/$fileName');

  factory PosRelease.parse(Object? data) {
    if (data is! Map ||
        data['draft'] != false ||
        data['prerelease'] != false ||
        data['tag_name'] is! String ||
        data['assets'] is! List) {
      throw const FormatException();
    }
    final tag = data['tag_name'] as String;
    if (!tag.startsWith('v')) throw const FormatException();
    final version = tag.substring(1);
    _parts(version);
    final files = <String, PosRelease>{};
    for (final file in (data['assets'] as List).whereType<Map>()) {
      final name = file['name'];
      if (name is! String || (name != _apk && name != _legacyApk)) continue;
      if (files.containsKey(name)) throw const FormatException();
      files[name] = _asset(version, name, file);
    }
    final primary = files[_apk];
    final legacy = files[_legacyApk];
    if (primary == null) {
      if (legacy == null || newerThan(version, '1.8.5')) {
        throw const FormatException();
      }
      return legacy;
    }
    // A mirror can never offer different bytes to old tills.
    if (legacy != null &&
        (primary.hash != legacy.hash || primary.bytes != legacy.bytes)) {
      throw const FormatException();
    }
    return primary;
  }

  static PosRelease _asset(String version, String name, Map file) {
    final size = file['size'], digest = file['digest'];
    if (file['state'] != 'uploaded' ||
        size is! int ||
        size < 1 ||
        size > _maxBytes ||
        digest is! String ||
        !RegExp(r'^sha256:[a-f0-9]{64}$').hasMatch(digest)) {
      throw const FormatException();
    }
    final release = PosRelease._(version, size, digest.substring(7), name);
    if (file['browser_download_url'] != release.url.toString()) {
      throw const FormatException();
    }
    return release;
  }
}

bool trustedAssetRedirect(Uri uri) =>
    uri.scheme == 'https' &&
    uri.port == 443 &&
    uri.userInfo.isEmpty &&
    !uri.hasFragment &&
    const {
      'release-assets.githubusercontent.com',
      'objects.githubusercontent.com',
    }.contains(uri.host);

abstract interface class ReleaseSource {
  Future<PosRelease> latest();
  Future<void> download(
      PosRelease release, File target, void Function(double) progress);
  void cancel();
}

/// A new, anonymous GET client for each operation. No arbitrary URL, cookies,
/// application data, client identifiers, API tokens or server-supplied UI.
class GitHubReleases implements ReleaseSource {
  HttpClient? _active;

  @override
  void cancel() => _active?.close(force: true);

  Future<T> _read<T>(
      Uri uri, Duration limit, Future<T> Function(HttpClientResponse) read,
      {bool apk = false}) async {
    if (!kPosUpdates) throw UnsupportedError('Pembaruan dinonaktifkan');
    final client = HttpClient()
      ..userAgent = 'BLP-Android-Updates'
      ..autoUncompress = false
      ..connectionTimeout = const Duration(seconds: 10);
    _active = client;
    Future<T> run() async {
      for (var step = 0; step < 3; step++) {
        final request = await client.getUrl(uri);
        request.followRedirects = false;
        request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
        request.headers.set(HttpHeaders.acceptHeader,
            apk ? 'application/octet-stream' : 'application/vnd.github+json');
        final response = await request.close();
        if (response.statusCode == 200) return read(response);
        if (!apk || !response.isRedirect) throw const HttpException('release');
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (location == null) throw const FormatException();
        final next = Uri.parse(location);
        if (!trustedAssetRedirect(next)) throw const FormatException();
        await response.listen((_) {}).cancel();
        uri = next;
      }
      throw const FormatException();
    }

    try {
      return await run().timeout(limit);
    } finally {
      client.close(force: true);
      if (identical(client, _active)) _active = null;
    }
  }

  @override
  Future<PosRelease> latest() =>
      _read(Uri.parse(_latest), const Duration(seconds: 15), (res) async {
        final bytes = <int>[];
        await for (final chunk in res) {
          if (bytes.length + chunk.length > 256 * 1024) {
            throw const FormatException();
          }
          bytes.addAll(chunk);
        }
        return PosRelease.parse(jsonDecode(utf8.decode(bytes)));
      });

  @override
  Future<void> download(
          PosRelease release, File target, void Function(double) progress) =>
      _read(release.url, const Duration(minutes: 12), (res) {
        if (res.contentLength >= 0 && res.contentLength != release.bytes) {
          throw const FormatException();
        }
        return saveVerified(res.timeout(const Duration(seconds: 30)), target,
            release, progress);
      }, apk: true);
}

/// Keep only a complete file and bound writes even for chunked responses.
Future<void> saveVerified(Stream<List<int>> body, File target,
    PosRelease release, void Function(double) progress) async {
  final part = File('${target.path}.part');
  await part.parent.create(recursive: true);
  if (await target.exists()) await target.delete();
  try {
    var bytes = 0, last = -1;
    final file = await part.open(mode: FileMode.write);
    try {
      await for (final chunk in body) {
        bytes += chunk.length;
        if (bytes > release.bytes) throw const FormatException();
        await file.writeFrom(chunk);
        final percent = bytes * 100 ~/ release.bytes;
        if (percent != last) {
          last = percent;
          progress(bytes / release.bytes);
        }
      }
      await file.flush();
    } finally {
      await file.close();
    }
    if (bytes != release.bytes ||
        (await sha256.bind(part.openRead()).first).toString() != release.hash) {
      throw const FormatException();
    }
    await part.rename(target.path);
  } finally {
    if (await part.exists()) await part.delete();
  }
}
