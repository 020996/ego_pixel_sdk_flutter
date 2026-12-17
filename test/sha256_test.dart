import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:ego_pixel_sdk/ego_pixel_sdk.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sha256Hex matches package:crypto', () {
    final vectors = ['', 'abc', 'khách@example.com', 'x' * 200, '😀'];
    for (final s in vectors) {
      expect(
        sha256Hex(s),
        crypto.sha256.convert(utf8.encode(s)).toString(),
        reason: s,
      );
    }
  });
}
