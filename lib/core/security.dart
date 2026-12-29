import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

/// Password hashing utilities using random per-user salt and iterative HMAC-SHA256.
class EduraSecurity {
  static const int _iterations = 4096;

  static String generateSalt([int length = 16]) {
    final rng = Random.secure();
    final bytes = List<int>.generate(length, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  static String hashSecret(String secret, String salt) {
    final saltBytes = utf8.encode(salt);
    List<int> digest = utf8.encode('$salt:$secret');
    final hmac = Hmac(sha256, saltBytes);
    for (var i = 0; i < _iterations; i++) {
      digest = hmac.convert(digest).bytes;
    }
    return base64UrlEncode(digest);
  }

  static bool verifySecret(String secret, String salt, String expectedHash) {
    final actual = hashSecret(secret, salt);
    if (actual.length != expectedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return diff == 0;
  }

  /// Generate a clean human-readable recovery code (for offline password reset).
  static String generateRecoveryCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    String group() =>
        List.generate(4, (_) => chars[rng.nextInt(chars.length)]).join();
    return '${group()}-${group()}-${group()}';
  }

  /// PKCE code verifier and challenge for Spotify OAuth 2.0.
  static String generateCodeVerifier() {
    final rng = Random.secure();
    final bytes = List<int>.generate(64, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String codeChallengeS256(String verifier) {
    final bytes = sha256.convert(utf8.encode(verifier)).bytes;
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  static String generateId([String prefix = 'id']) {
    final rng = Random.secure();
    final bytes = List<int>.generate(12, (_) => rng.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${prefix}_$hex';
  }
}
