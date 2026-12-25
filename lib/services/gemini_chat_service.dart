import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/env_config.dart';
import '../models/city_report.dart';
import 'kotaku_chat_prompt.dart';

enum GeminiChatErrorType {
  notConfigured,
  offline,
  rateLimited,
  timeout,
  unauthorized,
  network,
  invalidResponse,
  unknown,
}

class GeminiChatReply {
  const GeminiChatReply({
    required this.text,
    this.interactionId,
    this.isSuccess = true,
    this.errorType,
    this.fallbackReason,
  });

  final String text;
  final String? interactionId;
  final bool isSuccess;
  final GeminiChatErrorType? errorType;
  final String? fallbackReason;
}

/// REST client for the Gemini Interactions API powering **Asisten Kota**.
///
/// Uses `v1beta/interactions` with CORS-safe headers (`Content-Type` and
/// `x-goog-api-key`), sends the full interaction-scoped `system_instruction`
/// every turn, chains conversation state via `previous_interaction_id`, and
/// returns sanitized Indonesian replies without throwing unhandled exceptions.
class GeminiChatService {
  GeminiChatService({
    http.Client? client,
    String? apiKey,
    String? model,
    String? baseUrl,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _apiKey = (apiKey ?? EnvConfig.geminiApiKey).trim(),
       _model = _nonEmptyOr(model, EnvConfig.geminiModel),
       _baseUrl = _nonEmptyOr(baseUrl, EnvConfig.geminiBaseUrl);

  final http.Client _client;
  final bool _ownsClient;
  final String _apiKey;
  final String _model;
  final String _baseUrl;
  final Duration timeout;

  bool get isConfigured => _apiKey.isNotEmpty;
  String get model => _model;

  Future<GeminiChatReply> sendMessage({
    required String userPrompt,
    required List<CityReport> relatedReports,
    Map<String, double> reportDistancesMeters = const {},
    String? activeUserName,
    String? previousInteractionId,
    String? activeKeyword,
    double? rangeMeters,
    bool usedOutOfRangeFallback = false,
    bool isFallbackNewest = false,
  }) async {
    if (!isConfigured) {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.notConfigured,
        fallbackReason: 'Konfigurasi layanan asisten belum tersedia.',
      );
    }

    final uri = _resolveInteractionsUri(_baseUrl);
    if (uri == null) {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.invalidResponse,
        fallbackReason: 'Alamat layanan asisten tidak valid.',
      );
    }

    final systemInstruction = KotaKuChatPrompt.buildSystemInstruction(
      activeUserFirstName: _extractFirstName(activeUserName),
    );
    final turnInput = KotaKuChatPrompt.buildTurnInput(
      userPrompt: userPrompt,
      relatedReports: relatedReports,
      reportDistancesMeters: reportDistancesMeters,
      activeKeyword: activeKeyword,
      rangeMeters: rangeMeters,
      usedOutOfRangeFallback: usedOutOfRangeFallback,
      isFallbackNewest: isFallbackNewest,
    );

    final prevId = previousInteractionId?.trim();
    final payload = <String, dynamic>{
      'model': _model,
      'system_instruction': systemInstruction,
      'input': turnInput,
      if (prevId != null && prevId.isNotEmpty)
        'previous_interaction_id': prevId,
      'generation_config': <String, dynamic>{
        'max_output_tokens': KotaKuChatPrompt.maxOutputTokens,
        'thinking_level': 'minimal',
      },
    };

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'x-goog-api-key': _apiKey,
    };

    try {
      final response = await _client
          .post(uri, headers: headers, body: jsonEncode(payload))
          .timeout(timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return _mapHttpError(response.statusCode, response.body);
      }

      return _parseSuccessResponse(response.body);
    } on TimeoutException {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.timeout,
        fallbackReason: 'Waktu tunggu respons layanan habis.',
      );
    } on http.ClientException {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.network,
        fallbackReason: 'Gagal terhubung ke jaringan layanan.',
      );
    } on FormatException {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.invalidResponse,
        fallbackReason: 'Format respons layanan tidak valid.',
      );
    } catch (error) {
      final typeName = error.runtimeType.toString();
      if (typeName.contains('SocketException') ||
          typeName.contains('HandshakeException') ||
          typeName.contains('HttpException')) {
        return const GeminiChatReply(
          text: '',
          isSuccess: false,
          errorType: GeminiChatErrorType.network,
          fallbackReason: 'Koneksi jaringan terganggu.',
        );
      }
      debugPrint('GeminiChatService.sendMessage unexpected error: $typeName');
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.unknown,
        fallbackReason: 'Terjadi kendala saat memproses permintaan.',
      );
    }
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }

  GeminiChatReply _mapHttpError(int statusCode, String responseBody) {
    final errorSummary = _extractSafeErrorSummary(responseBody);
    final suffix = errorSummary == null ? '' : ', $errorSummary';
    debugPrint('GeminiChatService HTTP $statusCode (model=$_model$suffix)');
    if (statusCode == 429) {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.rateLimited,
        fallbackReason: 'Permintaan ke layanan asisten sedang dibatasi.',
      );
    }
    if (statusCode == 401 || statusCode == 403) {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.unauthorized,
        fallbackReason: 'Autentikasi layanan asisten ditolak.',
      );
    }
    if (statusCode == 503) {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.rateLimited,
        fallbackReason: 'Layanan asisten sedang mengalami lonjakan permintaan.',
      );
    }
    if (statusCode >= 500) {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.network,
        fallbackReason: 'Layanan asisten sedang mengalami gangguan sementara.',
      );
    }
    return const GeminiChatReply(
      text: '',
      isSuccess: false,
      errorType: GeminiChatErrorType.unknown,
      fallbackReason: 'Layanan asisten tidak dapat memproses permintaan.',
    );
  }

  static String? _extractSafeErrorSummary(String responseBody) {
    if (responseBody.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(responseBody);
      Map<String, dynamic>? root;
      if (decoded is Map) {
        root = Map<String, dynamic>.from(decoded);
      } else if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
        root = Map<String, dynamic>.from(decoded.first as Map);
      }
      if (root == null) return null;

      final errorRaw = root['error'];
      if (errorRaw is! Map) return null;
      final errorMap = Map<String, dynamic>.from(errorRaw);

      final parts = <String>[];
      final status = errorMap['status'];
      if (status is String && status.trim().isNotEmpty) {
        parts.add('status=${status.trim()}');
      }
      final code = errorMap['code'];
      if (code is String && code.trim().isNotEmpty) {
        parts.add('code=${code.trim()}');
      }
      final details = errorMap['details'];
      if (details is List) {
        for (final detail in details) {
          if (detail is Map && detail['reason'] is String) {
            final reason = (detail['reason'] as String).trim();
            if (reason.isNotEmpty) {
              parts.add('reason=$reason');
              break;
            }
          }
        }
      }
      return parts.isEmpty ? null : parts.join(', ');
    } catch (_) {
      return null;
    }
  }

  GeminiChatReply _parseSuccessResponse(String body) {
    if (body.trim().isEmpty) {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.invalidResponse,
        fallbackReason: 'Respons layanan kosong.',
      );
    }

    final decoded = jsonDecode(body);
    if (decoded is! Map<String, dynamic>) {
      return const GeminiChatReply(
        text: '',
        isSuccess: false,
        errorType: GeminiChatErrorType.invalidResponse,
        fallbackReason: 'Struktur respons layanan tidak valid.',
      );
    }

    final rawId = decoded['id'];
    final interactionId =
        rawId is String && rawId.trim().isNotEmpty ? rawId.trim() : null;

    var rawText = _extractTrailingStepsText(decoded['steps']);
    if (rawText.isEmpty) {
      rawText = _extractOutputsText(decoded['outputs']);
    }

    final sanitized = KotaKuChatPrompt.sanitizeReply(rawText);
    if (sanitized.isEmpty) {
      return GeminiChatReply(
        text: '',
        interactionId: interactionId,
        isSuccess: false,
        errorType: GeminiChatErrorType.invalidResponse,
        fallbackReason: 'Jawaban layanan tidak mengandung teks yang valid.',
      );
    }

    return GeminiChatReply(
      text: sanitized,
      interactionId: interactionId,
      isSuccess: true,
    );
  }

  static String _extractTrailingStepsText(dynamic rawSteps) {
    if (rawSteps is! List || rawSteps.isEmpty) return '';

    final trailingOutputs = <Map<String, dynamic>>[];
    for (var i = rawSteps.length - 1; i >= 0; i--) {
      final step = rawSteps[i];
      if (step is! Map) break;
      final stepMap = Map<String, dynamic>.from(step);
      if (stepMap['type'] == 'model_output') {
        trailingOutputs.add(stepMap);
      } else if (trailingOutputs.isNotEmpty) {
        break;
      }
    }

    if (trailingOutputs.isEmpty) return '';

    final buffer = StringBuffer();
    for (final step in trailingOutputs.reversed) {
      final content = step['content'];
      if (content is! List) continue;
      for (final item in content) {
        if (item is Map && item['type'] == 'text') {
          final textPart = item['text'];
          if (textPart is String && textPart.isNotEmpty) {
            buffer.write(textPart);
          }
        }
      }
    }
    return buffer.toString();
  }

  static String _extractOutputsText(dynamic rawOutputs) {
    if (rawOutputs is! List || rawOutputs.isEmpty) return '';
    final buffer = StringBuffer();
    for (final item in rawOutputs) {
      if (item is Map && item['type'] == 'text') {
        final textPart = item['text'];
        if (textPart is String && textPart.isNotEmpty) {
          buffer.write(textPart);
        }
      }
    }
    return buffer.toString();
  }

  static Uri? _resolveInteractionsUri(String rawBaseUrl) {
    final trimmed = rawBaseUrl.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.endsWith('/')
        ? trimmed.substring(0, trimmed.length - 1)
        : trimmed;
    final target = (normalized.endsWith('/v1beta') || normalized.endsWith('/v1'))
        ? '$normalized/interactions'
        : normalized;
    final uri = Uri.tryParse(target);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return null;
    }
    return uri;
  }

  static String _nonEmptyOr(String? candidate, String fallback) {
    final trimmed = candidate?.trim();
    return (trimmed != null && trimmed.isNotEmpty) ? trimmed : fallback;
  }

  static String? _extractFirstName(String? fullName) {
    if (fullName == null) return null;
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return null;
    return parts.first;
  }
}
