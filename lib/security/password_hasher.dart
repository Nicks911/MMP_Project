import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

class _Pbkdf2Request {
  const _Pbkdf2Request({
    required this.password,
    required this.salt,
    required this.iterations,
  });

  final String password;
  final String salt;
  final int iterations;
}

String _hashPasswordWorker(_Pbkdf2Request request) {
  return PasswordHasher.hashPassword(
    password: request.password,
    salt: request.salt,
    iterations: request.iterations,
  );
}

/// Salted PBKDF2-HMAC-SHA256 password hashing and constant-time verification
/// for temporary local accounts before Firebase Auth is integrated.
class PasswordHasher {
  PasswordHasher._();

  static const int defaultIterations = 10000;
  static const int _derivedKeyLength = 32;
  static const int _saltLength = 16;

  static String generateSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(_saltLength, (_) => random.nextInt(256));
    return base64Url.encode(bytes);
  }

  static String hashPassword({
    required String password,
    required String salt,
    int iterations = defaultIterations,
  }) {
    final derived = _pbkdf2HmacSha256(
      passwordBytes: utf8.encode(password),
      saltBytes: utf8.encode(salt),
      iterations: iterations,
      keyLength: _derivedKeyLength,
    );
    return base64Url.encode(derived);
  }

  static Future<String> hashPasswordAsync({
    required String password,
    required String salt,
    int iterations = defaultIterations,
  }) {
    final request = _Pbkdf2Request(
      password: password,
      salt: salt,
      iterations: iterations,
    );
    if (kIsWeb || iterations <= 500) {
      return SynchronousFuture<String>(_hashPasswordWorker(request));
    }
    return compute(_hashPasswordWorker, request);
  }

  static bool verifyPassword({
    required String password,
    required String salt,
    required String expectedHash,
    int iterations = defaultIterations,
  }) {
    final candidateHash = hashPassword(
      password: password,
      salt: salt,
      iterations: iterations,
    );
    return constantTimeEquals(candidateHash, expectedHash);
  }

  static Future<bool> verifyPasswordAsync({
    required String password,
    required String salt,
    required String expectedHash,
    int iterations = defaultIterations,
  }) {
    if (kIsWeb || iterations <= 500) {
      return SynchronousFuture<bool>(
        verifyPassword(
          password: password,
          salt: salt,
          expectedHash: expectedHash,
          iterations: iterations,
        ),
      );
    }
    return hashPasswordAsync(
      password: password,
      salt: salt,
      iterations: iterations,
    ).then((candidateHash) => constantTimeEquals(candidateHash, expectedHash));
  }

  /// Compares two strings without short-circuiting to avoid timing leaks.
  static bool constantTimeEquals(String a, String b) {
    final aBytes = utf8.encode(a);
    final bBytes = utf8.encode(b);
    final maxLen = aBytes.length > bBytes.length
        ? aBytes.length
        : bBytes.length;

    var diff = aBytes.length ^ bBytes.length;
    for (var i = 0; i < maxLen; i++) {
      final aByte = i < aBytes.length ? aBytes[i] : 0;
      final bByte = i < bBytes.length ? bBytes[i] : 0;
      diff |= aByte ^ bByte;
    }
    return diff == 0;
  }

  static Uint8List _pbkdf2HmacSha256({
    required List<int> passwordBytes,
    required List<int> saltBytes,
    required int iterations,
    required int keyLength,
  }) {
    const hashLength = 32;
    final blockCount = (keyLength + hashLength - 1) ~/ hashLength;
    final output = Uint8List(blockCount * hashLength);
    final hmac = Hmac(sha256, passwordBytes);

    for (var blockIndex = 1; blockIndex <= blockCount; blockIndex++) {
      final blockInput = Uint8List(saltBytes.length + 4)
        ..setAll(0, saltBytes)
        ..[saltBytes.length] = (blockIndex >> 24) & 0xFF
        ..[saltBytes.length + 1] = (blockIndex >> 16) & 0xFF
        ..[saltBytes.length + 2] = (blockIndex >> 8) & 0xFF
        ..[saltBytes.length + 3] = blockIndex & 0xFF;

      var u = Uint8List.fromList(hmac.convert(blockInput).bytes);
      final t = Uint8List.fromList(u);

      for (var i = 1; i < iterations; i++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (var j = 0; j < hashLength; j++) {
          t[j] ^= u[j];
        }
      }

      output.setRange(
        (blockIndex - 1) * hashLength,
        blockIndex * hashLength,
        t,
      );
    }

    return Uint8List.sublistView(output, 0, keyLength);
  }
}

class AuthValidator {
  AuthValidator._();

  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 128;
  static const int maxEmailLength = 254;
  static const int minNameLength = 2;
  static const int maxNameLength = 60;

  static final RegExp _emailRegex = RegExp(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+$",
  );
  static final RegExp _controlChars = RegExp(r'[\x00-\x1F\x7F]');
  static final RegExp _hasUppercase = RegExp(r'[A-Z]');
  static final RegExp _hasLowercase = RegExp(r'[a-z]');
  static final RegExp _hasDigit = RegExp(r'[0-9]');
  static final RegExp _hasSymbol = RegExp(r'[^A-Za-z0-9]');

  static String normalizeEmail(String email) => email.trim().toLowerCase();

  static String sanitizeName(String name) =>
      name.replaceAll(_controlChars, '').replaceAll(RegExp(r'\s+'), ' ').trim();

  static String? validateEmail(String? value) {
    final normalized = normalizeEmail(value ?? '');
    if (normalized.isEmpty) {
      return 'Email wajib diisi.';
    }
    if (normalized.length > maxEmailLength) {
      return 'Email terlalu panjang.';
    }
    if (!_emailRegex.hasMatch(normalized)) {
      return 'Format email tidak valid.';
    }
    return null;
  }

  static String? validateLoginPassword(String? value) {
    final password = value ?? '';
    if (password.isEmpty) {
      return 'Kata sandi wajib diisi.';
    }
    if (password.length < minPasswordLength) {
      return 'Kata sandi minimal $minPasswordLength karakter.';
    }
    if (password.length > maxPasswordLength) {
      return 'Kata sandi terlalu panjang.';
    }
    return null;
  }

  static String? validateRegistrationPassword(
    String? value, {
    String? name,
    String? email,
  }) {
    final baseError = validateLoginPassword(value);
    if (baseError != null) return baseError;

    final password = value!;
    if (!_hasUppercase.hasMatch(password) ||
        !_hasLowercase.hasMatch(password) ||
        !_hasDigit.hasMatch(password)) {
      return 'Gunakan kombinasi huruf besar, huruf kecil, dan angka.';
    }

    final lowerPassword = password.toLowerCase();
    final emailLocalPart = normalizeEmail(email ?? '').split('@').first;
    if (emailLocalPart.length >= 3 && lowerPassword.contains(emailLocalPart)) {
      return 'Kata sandi tidak boleh memuat alamat email Anda.';
    }
    final nameParts = sanitizeName(name ?? '')
        .toLowerCase()
        .split(' ')
        .where((part) => part.length >= 3);
    if (nameParts.any(lowerPassword.contains)) {
      return 'Kata sandi tidak boleh memuat nama Anda.';
    }
    return null;
  }

  static String? validateName(String? value) {
    final sanitized = sanitizeName(value ?? '');
    if (sanitized.isEmpty) {
      return 'Nama lengkap wajib diisi.';
    }
    if (sanitized.length < minNameLength) {
      return 'Nama minimal $minNameLength karakter.';
    }
    if (sanitized.length > maxNameLength) {
      return 'Nama maksimal $maxNameLength karakter.';
    }
    return null;
  }

  /// Returns a password strength score between 0 and 4.
  static int passwordStrengthScore(String password) {
    if (password.isEmpty) return 0;
    var score = 0;
    if (password.length >= minPasswordLength) score++;
    if (_hasUppercase.hasMatch(password) && _hasLowercase.hasMatch(password)) {
      score++;
    }
    if (_hasDigit.hasMatch(password)) score++;
    if (_hasSymbol.hasMatch(password) || password.length >= 12) score++;
    return score;
  }
}
