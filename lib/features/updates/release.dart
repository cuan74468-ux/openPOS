import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:pos_app/core/build_flags.dart' show kPosUpdates;

// Metadata only. A remote response cannot set a link, text or intent.
const _latest = 'https://cuan74468-ux.github.io/openPOS/version.json';
const _limit = 1024;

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
  const PosRelease._(
      this.version, this.build, this.bytes, this.hash, this.available);
  final String version;
  final int build;
  final int bytes;
  final String hash;
  final bool available;

  bool offeredTo(String installed, int code) =>
      available && build > code && newerThan(version, installed);

  bool matches(PosRelease other) =>
      available &&
      other.available &&
      version == other.version &&
      build == other.build &&
      hash == other.hash &&
      bytes == other.bytes;

  factory PosRelease.parse(Object? data) {
    if (data is! Map ||
        data.length != 7 ||
        data['schema'] is! int ||
        data['schema'] != 1 ||
        data['package'] != 'id.linggauai.kasirumkm') {
      throw const FormatException();
    }
    final version = data['version'], build = data['build'];
    final size = data['bytes'],
        hash = data['sha256'],
        available = data['available'];
    if (version is! String ||
        build is! int ||
        build < 1 ||
        build > 2100000000 ||
        size is! int ||
        size < 1 ||
        size > 200 * 1024 * 1024 ||
        hash is! String ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash) ||
        available is! bool) {
      throw const FormatException();
    }
    _parts(version);
    return PosRelease._(version, build, size, hash, available);
  }
}

abstract interface class ReleaseSource {
  Future<PosRelease> latest();
  void cancel();
}

Future<PosRelease> readManifest(Stream<List<int>> stream,
    {required int status, required String? mime, required int size}) async {
  if (status != 200 || mime != 'application/json' || size > _limit) {
    throw const FormatException();
  }
  final bytes = <int>[];
  await for (final chunk in stream) {
    if (bytes.length + chunk.length > _limit) throw const FormatException();
    bytes.addAll(chunk);
  }
  if (size >= 0 && size != bytes.length) throw const FormatException();
  return PosRelease.parse(jsonDecode(utf8.decode(bytes)));
}

/// No cookies, credentials, redirects, store details or device identifiers.
class VersionFeed implements ReleaseSource {
  HttpClient? _active;

  @override
  void cancel() => _active?.close(force: true);

  @override
  Future<PosRelease> latest() async {
    if (!kPosUpdates) throw UnsupportedError('Pembaruan dinonaktifkan');
    final client = HttpClient()
      ..userAgent = 'Bayo-Android-Updates'
      ..autoUncompress = false
      ..connectionTimeout = const Duration(seconds: 8);
    _active = client;
    Future<PosRelease> run() async {
      final request = await client.getUrl(Uri.parse(_latest));
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptEncodingHeader, 'identity');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response = await request.close();
      return readManifest(response,
          status: response.statusCode,
          mime: response.headers.contentType?.mimeType,
          size: response.contentLength);
    }

    try {
      return await run().timeout(const Duration(seconds: 15));
    } finally {
      client.close(force: true);
      if (identical(client, _active)) _active = null;
    }
  }
}
