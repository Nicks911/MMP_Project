import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../config/env_config.dart';

/// Categorized errors thrown by [GoogleAuthService] so [AuthStore] can map them
/// to clean, user-friendly Indonesian messages without exposing stack traces.
enum GoogleAuthFailureKind {
  cancelled,
  configurationError,
  unsupportedPlatform,
  interrupted,
  missingIdToken,
  unknown,
}

class GoogleAuthFailure implements Exception {
  const GoogleAuthFailure(this.kind, this.message);

  final GoogleAuthFailureKind kind;
  final String message;

  @override
  String toString() => 'GoogleAuthFailure($kind: $message)';
}

/// Wrapper around `google_sign_in` v7 (`GoogleSignIn.instance`) and Firebase
/// `GoogleAuthProvider` that handles one-time initialization, interactive
/// sign-in across Android/iOS/macOS/Web, and clean sign-out.
class GoogleAuthService {
  GoogleAuthService({
    String? clientId,
    String? serverClientId,
  }) : _clientIdOverride = clientId,
       _serverClientIdOverride = serverClientId;

  static const List<String> defaultScopes = <String>['email', 'profile'];

  static Future<void>? _sharedInitFuture;
  static bool _sharedInitialized = false;

  final String? _clientIdOverride;
  final String? _serverClientIdOverride;

  bool get _isSupportedMobileOrMac =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  String? _nonEmpty(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }

  Future<void> _ensureInitialized() {
    if (_sharedInitialized) {
      return SynchronousFuture<void>(null);
    }
    return _sharedInitFuture ??= _initializeOnce();
  }

  Future<void> _initializeOnce() async {
    final clientId =
        _nonEmpty(_clientIdOverride) ?? _nonEmpty(EnvConfig.googleClientId);
    final serverClientId =
        _nonEmpty(_serverClientIdOverride) ??
        _nonEmpty(EnvConfig.googleServerClientId);

    try {
      await GoogleSignIn.instance.initialize(
        clientId: clientId,
        serverClientId: serverClientId,
      );
      _sharedInitialized = true;
    } catch (_) {
      _sharedInitFuture = null;
      rethrow;
    }
  }

  /// Authenticates with Google and signs in to [firebaseAuth].
  ///
  /// - On Web, uses `FirebaseAuth.signInWithPopup(GoogleAuthProvider())`.
  /// - On Android / iOS / macOS, uses `GoogleSignIn.instance.authenticate(...)`
  ///   and exchanges the Google ID token for a Firebase [UserCredential].
  Future<UserCredential> signInWithFirebase(
    FirebaseAuth firebaseAuth, {
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (kIsWeb) {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..addScope('profile')
        ..setCustomParameters({'prompt': 'select_account'});
      return firebaseAuth.signInWithPopup(provider).timeout(timeout);
    }

    if (!_isSupportedMobileOrMac) {
      throw const GoogleAuthFailure(
        GoogleAuthFailureKind.unsupportedPlatform,
        'Masuk dengan Google hanya didukung pada Android, iOS, macOS, dan Web.',
      );
    }

    try {
      await _ensureInitialized();
      if (!GoogleSignIn.instance.supportsAuthenticate()) {
        throw const GoogleAuthFailure(
          GoogleAuthFailureKind.unsupportedPlatform,
          'Perangkat ini tidak mendukung autentikasi Google secara langsung.',
        );
      }

      final account = await GoogleSignIn.instance.authenticate(
        scopeHint: defaultScopes,
      );
      final idToken = account.authentication.idToken;
      if (idToken == null || idToken.isEmpty) {
        throw const GoogleAuthFailure(
          GoogleAuthFailureKind.missingIdToken,
          'Token identitas Google tidak diterima. Pastikan konfigurasi Web '
          'Client ID (google-services.json) sudah sesuai.',
        );
      }

      String? accessToken;
      try {
        final authorization = await account.authorizationClient
            .authorizationForScopes(defaultScopes);
        accessToken = authorization?.accessToken;
      } catch (error) {
        // Firebase Auth on Android/iOS only requires idToken; accessToken is optional.
        debugPrint('GoogleAuthService: optional accessToken skipped ($error)');
      }

      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
        accessToken: accessToken,
      );
      return await firebaseAuth.signInWithCredential(credential).timeout(timeout);
    } on GoogleAuthFailure {
      rethrow;
    } on GoogleSignInException catch (e) {
      throw _mapGoogleException(e);
    }
  }

  /// Signs out of the native Google session (if initialized) so the account
  /// picker is shown on the next sign-in attempt.
  Future<void> signOut() async {
    if (!_isSupportedMobileOrMac || !_sharedInitialized) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (error) {
      debugPrint('GoogleAuthService.signOut error: $error');
    }
  }

  GoogleAuthFailure _mapGoogleException(GoogleSignInException e) {
    switch (e.code) {
      case GoogleSignInExceptionCode.canceled:
        return const GoogleAuthFailure(
          GoogleAuthFailureKind.cancelled,
          'Masuk dengan Google dibatalkan.',
        );
      case GoogleSignInExceptionCode.clientConfigurationError:
      case GoogleSignInExceptionCode.providerConfigurationError:
        return const GoogleAuthFailure(
          GoogleAuthFailureKind.configurationError,
          'Konfigurasi Google Sign-In belum lengkap. Pastikan SHA-1/SHA-256 '
          'sudah ditambahkan di Firebase Console dan file google-services.json '
          'terbaru sudah dipasang.',
        );
      case GoogleSignInExceptionCode.interrupted:
      case GoogleSignInExceptionCode.uiUnavailable:
        return const GoogleAuthFailure(
          GoogleAuthFailureKind.interrupted,
          'Proses masuk dengan Google terganggu. Silakan coba lagi.',
        );
      default:
        final desc = e.description?.trim();
        return GoogleAuthFailure(
          GoogleAuthFailureKind.unknown,
          (desc != null && desc.isNotEmpty)
              ? 'Gagal masuk dengan Google: $desc'
              : 'Gagal masuk dengan Google. Silakan coba lagi.',
        );
    }
  }
}
