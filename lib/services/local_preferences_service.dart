import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/report_draft.dart';

export '../models/report_draft.dart' show ReportDraft;

/// Crash-safe local persistence backed by [SharedPreferences] for theme mode,
/// unfinished report drafts, and per-user read notification state.
class LocalPreferencesService {
  static const String themeModeKey = 'kotaku_theme_mode';
  static const String reportDraftKey = 'kotaku_report_draft';
  static const String readNotificationsKey = 'kotaku_read_notifications';
  static const int maxReadIdsPerUser = 200;

  Future<SharedPreferences?> _prefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('LocalPreferencesService._prefs note: $e');
      return null;
    }
  }

  Future<ThemeMode?> loadThemeMode() async {
    final prefs = await _prefs();
    if (prefs == null) return null;
    try {
      final raw = prefs.getString(themeModeKey);
      if (raw == null) return null;
      for (final mode in ThemeMode.values) {
        if (mode.name == raw) return mode;
      }
      return null;
    } catch (e) {
      debugPrint('LocalPreferencesService.loadThemeMode note: $e');
      return null;
    }
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await _prefs();
    if (prefs == null) return;
    try {
      await prefs.setString(themeModeKey, mode.name);
    } catch (e) {
      debugPrint('LocalPreferencesService.saveThemeMode note: $e');
    }
  }

  Future<ReportDraft?> loadReportDraft() async {
    final prefs = await _prefs();
    if (prefs == null) return null;
    try {
      final raw = prefs.getString(reportDraftKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final draft = ReportDraft.fromJson(decoded);
      return draft.isEmpty ? null : draft;
    } catch (e) {
      debugPrint('LocalPreferencesService.loadReportDraft note: $e');
      return null;
    }
  }

  Future<void> saveReportDraft(ReportDraft? draft) async {
    final prefs = await _prefs();
    if (prefs == null) return;
    try {
      if (draft == null || draft.isEmpty) {
        await prefs.remove(reportDraftKey);
      } else {
        await prefs.setString(reportDraftKey, jsonEncode(draft.toJson()));
      }
    } catch (e) {
      debugPrint('LocalPreferencesService.saveReportDraft note: $e');
    }
  }

  Future<Map<String, Set<String>>> loadReadNotifications() async {
    final prefs = await _prefs();
    if (prefs == null) return const {};
    try {
      final raw = prefs.getString(readNotificationsKey);
      if (raw == null || raw.isEmpty) return const {};
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const {};
      final result = <String, Set<String>>{};
      decoded.forEach((key, value) {
        if (key is String && value is List) {
          final ids = value.whereType<String>().toSet();
          if (ids.isNotEmpty) {
            result[key] = ids;
          }
        }
      });
      return result;
    } catch (e) {
      debugPrint('LocalPreferencesService.loadReadNotifications note: $e');
      return const {};
    }
  }

  Future<void> saveReadNotifications(Map<String, Set<String>> readByUser) async {
    final prefs = await _prefs();
    if (prefs == null) return;
    try {
      final encodedMap = <String, List<String>>{};
      readByUser.forEach((userId, ids) {
        if (ids.isEmpty) return;
        final list = ids.toList(growable: false);
        encodedMap[userId] = list.length <= maxReadIdsPerUser
            ? list
            : list.sublist(list.length - maxReadIdsPerUser);
      });
      await prefs.setString(readNotificationsKey, jsonEncode(encodedMap));
    } catch (e) {
      debugPrint('LocalPreferencesService.saveReadNotifications note: $e');
    }
  }
}
