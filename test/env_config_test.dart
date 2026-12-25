import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/config/env_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('EnvConfig', () {
    test('reads values from dotenv input and exposes readiness flags', () {
      EnvConfig.loadFromString('''
APP_ENV=staging
OSM_TILE_URL=https://tiles.example.org/{z}/{x}/{y}.png
NOMINATIM_BASE_URL=https://nominatim.example.org
GEMINI_API_KEY=test-gemini-key
GEMINI_MODEL=gemini-helium
GEMINI_API_BASE_URL=https://example.googleapis.com/v1beta/interactions
CLOUDINARY_CLOUD_NAME=kotaku-cloud
CLOUDINARY_UPLOAD_PRESET=kotaku-preset
FIREBASE_API_KEY=fb-key
FIREBASE_APP_ID=1:123:android:abc
FIREBASE_MESSAGING_SENDER_ID=123
FIREBASE_PROJECT_ID=kotaku-lapor
FIREBASE_STORAGE_BUCKET=kotaku-lapor.appspot.com
''');

      expect(EnvConfig.appEnv, 'staging');
      expect(
        EnvConfig.osmTileUrl,
        'https://tiles.example.org/{z}/{x}/{y}.png',
      );
      expect(EnvConfig.nominatimBaseUrl, 'https://nominatim.example.org');
      expect(EnvConfig.geminiApiKey, 'test-gemini-key');
      expect(EnvConfig.geminiModel, 'gemini-helium');
      expect(
        EnvConfig.geminiBaseUrl,
        'https://example.googleapis.com/v1beta/interactions',
      );
      expect(EnvConfig.isGeminiConfigured, isTrue);
      expect(EnvConfig.isCloudinaryConfigured, isTrue);
      expect(EnvConfig.isFirebaseConfigured, isTrue);
    });

    test('falls back to defaults when optional keys are empty', () {
      EnvConfig.loadFromString('''
APP_ENV=
OSM_TILE_URL=
NOMINATIM_BASE_URL=
GEMINI_API_KEY=
GEMINI_MODEL=
GEMINI_API_BASE_URL=
CLOUDINARY_CLOUD_NAME=
CLOUDINARY_UPLOAD_PRESET=
FIREBASE_API_KEY=
FIREBASE_APP_ID=
FIREBASE_PROJECT_ID=
''');

      expect(EnvConfig.appEnv, 'development');
      expect(EnvConfig.osmTileUrl, EnvConfig.defaultOsmTileUrl);
      expect(EnvConfig.nominatimBaseUrl, EnvConfig.defaultNominatimBaseUrl);
      expect(EnvConfig.defaultGeminiModel, 'gemini-3.5-flash-lite');
      expect(EnvConfig.geminiModel, EnvConfig.defaultGeminiModel);
      expect(EnvConfig.geminiBaseUrl, EnvConfig.defaultGeminiBaseUrl);
      expect(EnvConfig.isGeminiConfigured, isFalse);
      expect(EnvConfig.isCloudinaryConfigured, isFalse);
      expect(EnvConfig.isFirebaseConfigured, isFalse);
    });

    test('load() degrades gracefully when requested env file is absent', () async {
      await EnvConfig.load(fileName: '.env.does_not_exist');

      expect(EnvConfig.appEnv, 'development');
      expect(EnvConfig.osmTileUrl, EnvConfig.defaultOsmTileUrl);
      expect(EnvConfig.geminiModel, EnvConfig.defaultGeminiModel);
      expect(EnvConfig.geminiBaseUrl, EnvConfig.defaultGeminiBaseUrl);
    });
  });
}
