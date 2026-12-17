import 'dart:convert';

import 'package:crypto/crypto.dart';

/// SHA-256 of the UTF-8 bytes of [input], lowercase hex.
///
/// The RN SDK hand-rolls SHA-256 because Hermes lacks `crypto.subtle`; Dart has
/// a real implementation, so we use it. Byte output is identical.
String sha256Hex(String input) => sha256.convert(utf8.encode(input)).toString();
