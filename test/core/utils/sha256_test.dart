import 'package:flutter_test/flutter_test.dart';

import 'package:pos_app/core/utils/sha256.dart';

/// The PIN hash uses our own SHA-256 (FIPS 180-4) so the staff feature does
/// not import a crypto package the offline boundary keeps in the cloud
/// module. These are the standard test vectors.
void main() {
  test('the standard test vectors match', () {
    expect(sha256Hex(''),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
    expect(sha256Hex('abc'),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
    expect(
        sha256Hex('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq'),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1');
  });

  test('a salt + pin hashes to the same value every time', () {
    final a = sha256Hex('salt:1234');
    final b = sha256Hex('salt:1234');
    expect(a, b);
    expect(a.length, 64);
    expect(sha256Hex('salt:1235'), isNot(a));
  });
}
