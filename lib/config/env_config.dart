import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Centralized environment configuration backed by `.env` (`flutter_dotenv`)
/// with `--dart-define` and safe defaults as fallbacks.
abstract final class EnvConfig {
  static const String defaultOsmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String defaultNominatimBaseUrl =
      'https://nominatim.openstreetmap.org';

  /// Loads environment config from bundled assets (`.env.example` or `.env`).
  /// Safe to call multiple times and degrades gracefully.
  static Future<void> load({String fileName = '.env.example'}) async {
    try {
      await dotenv.load(fileName: fileName, isOptional: true);
    } catch (error) {
      debugPrint('EnvConfig: gagal memuat $fileName ($error)');
    }
  }

  /// Loads environment variables from raw string content (useful for tests).
  @visibleForTesting
  static void loadFromString(String content) {
    dotenv.loadFromString(envString: content, isOptional: true);
  }

  static String get appEnv => _read(
        'APP_ENV',
        dartDefine: const String.fromEnvironment('APP_ENV'),
        fallback: 'development',
      );

  static String get osmTileUrl => _read(
        'OSM_TILE_URL',
        dartDefine: const String.fromEnvironment('OSM_TILE_URL'),
        fallback: defaultOsmTileUrl,
      );

  static String get nominatimBaseUrl => _read(
        'NOMINATIM_BASE_URL',
        dartDefine: const String.fromEnvironment('NOMINATIM_BASE_URL'),
        fallback: defaultNominatimBaseUrl,
      );

  static String get geminiApiKey => _read(
        'GEMINI_API_KEY',
        dartDefine: const String.fromEnvironment('GEMINI_API_KEY'),
      );

  static String get cloudinaryCloudName => _read(
        'CLOUDINARY_CLOUD_NAME',
        dartDefine: const String.fromEnvironment('CLOUDINARY_CLOUD_NAME'),
      );

  static String get cloudinaryUploadPreset => _read(
        'CLOUDINARY_UPLOAD_PRESET',
        dartDefine: const String.fromEnvironment('CLOUDINARY_UPLOAD_PRESET'),
      );

  static String get firebaseApiKey => _read(
        'FIREBASE_API_KEY',
        dartDefine: const String.fromEnvironment('FIREBASE_API_KEY'),
      );

  static String get firebaseAppId => _read(
        'FIREBASE_APP_ID',
        dartDefine: const String.fromEnvironment('FIREBASE_APP_ID'),
      );

  static String get firebaseMessagingSenderId => _read(
        'FIREBASE_MESSAGING_SENDER_ID',
        dartDefine: const String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID'),
      );

  static String get firebaseProjectId => _read(
        'FIREBASE_PROJECT_ID',
        dartDefine: const String.fromEnvironment('FIREBASE_PROJECT_ID'),
      );

  static String get firebaseStorageBucket => _read(
        'FIREBASE_STORAGE_BUCKET',
        dartDefine: const String.fromEnvironment('FIREBASE_STORAGE_BUCKET'),
      );

  /// Optional OAuth Client ID (iOS / macOS / Web) for Google Sign-In.
  static String get googleClientId => _read(
        'GOOGLE_CLIENT_ID',
        dartDefine: const String.fromEnvironment('GOOGLE_CLIENT_ID'),
      );

  /// Optional Web OAuth Server Client ID (`client_type: 3` in
  /// `google-services.json`) used on Android if not auto-resolved from
  /// `google-services.json`.
  static String get googleServerClientId => _read(
        'GOOGLE_SERVER_CLIENT_ID',
        dartDefine: const String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID'),
      );

  static bool get isGeminiConfigured => geminiApiKey.isNotEmpty;

  static bool get isCloudinaryConfigured =>
      cloudinaryCloudName.isNotEmpty && cloudinaryUploadPreset.isNotEmpty;

  static bool get isFirebaseConfigured =>
      firebaseApiKey.isNotEmpty &&
      firebaseAppId.isNotEmpty &&
      firebaseProjectId.isNotEmpty;

  static String _read(
    String key, {
    String dartDefine = '',
    String fallback = '',
  }) {
    if (dartDefine.trim().isNotEmpty) {
      return dartDefine.trim();
    }
    if (dotenv.isInitialized) {
      final value = dotenv.maybeGet(key)?.trim();
      if (value != null && value.isNotEmpty) {
        return value;
      }
    }
    return fallback;
  }
}
