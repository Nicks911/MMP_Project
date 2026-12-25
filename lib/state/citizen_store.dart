import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../config/env_config.dart';
import '../data/demo_accounts.dart';
import '../data/demo_reports.dart';
import '../models/app_user.dart';
import '../models/city_report.dart';
import '../services/firestore_repository.dart';
import '../services/gemini_chat_service.dart';
import '../services/kotaku_chat_prompt.dart';
import '../services/local_preferences_service.dart';

export '../models/report_draft.dart' show ReportDraft;

/// Outcome returned when submitting a report to Cloud Firestore or local state.
class ReportSubmitResult {
  const ReportSubmitResult({
    required this.success,
    this.syncedToFirestore = false,
    this.savedOffline = false,
    this.report,
    this.errorMessage,
  });

  final bool success;
  final bool syncedToFirestore;
  final bool savedOffline;
  final CityReport? report;
  final String? errorMessage;
}

/// AI Assistant Chat Message model with optional related report IDs.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.relatedReportIds = const [],
    this.reportDistancesMeters = const {},
  });

  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final List<String> relatedReportIds;
  final Map<String, double> reportDistancesMeters;
}

/// Result of searching reports for an AI assistant prompt.
class ReportSearchMatch {
  const ReportSearchMatch({
    required this.reports,
    required this.pickedKeywords,
    required this.pickedLocations,
    required this.rangeMeters,
    required this.distancesMeters,
    required this.isFallbackNewest,
    required this.usedOutOfRangeFallback,
    required this.isQuestion,
  });

  final List<CityReport> reports;
  final List<String> pickedKeywords;
  final List<String> pickedLocations;
  final double? rangeMeters;
  final Map<String, double> distancesMeters;
  final bool isFallbackNewest;
  final bool usedOutOfRangeFallback;
  final bool isQuestion;
}

/// Notification Item model.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    required this.iconType,
    required this.reportId,
    this.isRead = false,
    this.targetRoles,
    this.targetUserIds,
    this.readByUserIds = const {},
    this.isDemoSeed = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime timestamp;
  final String iconType;
  final String reportId;
  final bool isRead;

  /// Roles that should see this notification. `null` means visible to all roles.
  final Set<UserRole>? targetRoles;

  /// Specific user IDs that should see this notification. `null` broadcasts to
  /// everyone matching [targetRoles].
  final Set<String>? targetUserIds;

  /// Per-user read isolation for shared or role-broadcast notifications.
  final Set<String> readByUserIds;

  /// Marks seeded demo notifications so live Firebase sessions clear them.
  final bool isDemoSeed;

  bool isVisibleTo(UserRole? role, {String? userId}) {
    if (role != null && targetRoles != null && !targetRoles!.contains(role)) {
      return false;
    }
    if (userId != null &&
        userId.isNotEmpty &&
        targetUserIds != null &&
        !targetUserIds!.contains(userId)) {
      return false;
    }
    return true;
  }

  bool isReadBy({String? userId}) {
    if (isRead) return true;
    if (userId != null && userId.isNotEmpty) {
      return readByUserIds.contains(userId);
    }
    return false;
  }

  AppNotification copyWith({bool? isRead, Set<String>? readByUserIds}) {
    return AppNotification(
      id: id,
      title: title,
      body: body,
      timestamp: timestamp,
      iconType: iconType,
      reportId: reportId,
      isRead: isRead ?? this.isRead,
      targetRoles: targetRoles,
      targetUserIds: targetUserIds,
      readByUserIds: readByUserIds ?? this.readByUserIds,
      isDemoSeed: isDemoSeed,
    );
  }
}

class CitizenStore extends ChangeNotifier {
  CitizenStore({
    this._activeUserName = 'Rina Pratama',
    this._activeUserId = '',
    bool useFirebase = false,
    FirestoreRepository? repository,
    LocalPreferencesService? localPreferences,
    GeminiChatService? geminiChatService,
  }) : _reports = useFirebase ? <CityReport>[] : List.of(demoReports),
       _notifications = useFirebase
           ? <AppNotification>[]
           : _buildInitialNotifications(),
       _flags = useFirebase ? <ContentFlag>[] : _buildInitialFlags(),
       _assignmentLogs = useFirebase
           ? <AssignmentLog>[]
           : _buildInitialAssignmentLogs(demoReports),
       _isLoadingReports = useFirebase,
       _useFirebase = useFirebase,
       _repository = useFirebase ? (repository ?? FirestoreRepository()) : null,
       _localPrefs = localPreferences ?? LocalPreferencesService(),
       _injectedGeminiChatService = geminiChatService;

  final List<CityReport> _reports;
  final bool _useFirebase;
  final FirestoreRepository? _repository;
  final LocalPreferencesService _localPrefs;
  final GeminiChatService? _injectedGeminiChatService;
  GeminiChatService? _ownedGeminiChatService;
  final Map<String, List<ReportComment>> _commentsByReport = {};
  final Set<String> _upvotedReportIds = {};
  final Set<String> _checkedUpvoteReportIds = {};
  final Map<String, Set<String>> _persistedReadNotifIds = {};
  bool _localStateHydrated = false;

  String _activeUserName;
  String _activeUserId;
  String? _activeUserPhotoUrl;
  UserRole? _activeUserRole;
  bool _isGuest = false;
  bool _firebaseSession = false;
  bool _isLoadingReports;
  String? _reportsSyncError;
  int _reportsSyncGeneration = 0;
  bool _disposed = false;
  bool _isChatLoading = false;
  String? _chatNotice;
  String? _lastChatInteractionId;
  int _chatSessionGeneration = 0;
  StreamSubscription<List<CityReport>>? _reportsSub;
  StreamSubscription<List<ContentFlag>>? _flagsSub;
  StreamSubscription<List<AssignmentLog>>? _logsSub;
  final Map<String, StreamSubscription<List<ReportComment>>> _commentSubs = {};

  ReportDraft? _currentDraft;
  bool _isOffline = false;
  final List<CityReport> _pendingSyncReports = [];
  final List<ChatMessage> _chatHistory = [];
  final List<AppNotification> _notifications;
  final List<ContentFlag> _flags;
  final List<AssignmentLog> _assignmentLogs;

  String get activeUserName => _activeUserName;
  String get activeUserId => _activeUserId;
  String? get activeUserPhotoUrl => _activeUserPhotoUrl;
  bool get isGuest => _isGuest;
  bool get isFirebaseSession => _firebaseSession;
  bool get isLoadingReports => _isLoadingReports;
  bool get isWatchingLiveReports =>
      _useFirebase && _repository != null && _reportsSub != null;
  String? get reportsSyncError => _reportsSyncError;
  bool get isOffline => _isOffline;
  bool get isChatLoading => _isChatLoading;
  String? get chatNotice => _chatNotice;
  bool get isAiChatConfigured =>
      _injectedGeminiChatService?.isConfigured ??
      _ownedGeminiChatService?.isConfigured ??
      EnvConfig.isGeminiConfigured;
  int get pendingSyncCount => _pendingSyncReports.length;
  ReportDraft? get currentDraft => _currentDraft;
  List<ChatMessage> get chatHistory => List.unmodifiable(_chatHistory);
  List<AppNotification> get notifications => List.unmodifiable(_notifications);
  List<ContentFlag> get flags => List.unmodifiable(_flags);
  List<AssignmentLog> get assignmentLogs => List.unmodifiable(_assignmentLogs);

  int get pendingFlagsCount =>
      _flags.where((f) => f.status == FlagStatus.pending).length;

  int get escalatedFlagsCount =>
      _flags.where((f) => f.status == FlagStatus.escalatedToAdmin).length;

  /// Verified assignment logs forwarded by Operator for Admin oversight.
  List<AssignmentLog> get verifiedOversightLogs {
    final verified = _assignmentLogs
        .where((log) => log.assignmentStatus == AssignmentStatus.verified)
        .toList();
    verified.sort((a, b) {
      final aTime = a.verifiedAt ?? a.submittedAt;
      final bTime = b.verifiedAt ?? b.submittedAt;
      return bTime.compareTo(aTime);
    });
    return List.unmodifiable(verified);
  }

  List<AppNotification> notificationsForRole(
    UserRole? role, {
    String? userId,
  }) {
    if (role == null && (userId == null || userId.isEmpty)) {
      return notifications;
    }
    return List.unmodifiable(
      _notifications.where((n) => n.isVisibleTo(role, userId: userId)),
    );
  }

  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;

  int unreadNotificationCountForRole(UserRole? role, {String? userId}) {
    if (role == null && (userId == null || userId.isEmpty)) {
      return unreadNotificationCount;
    }
    return _notifications
        .where(
          (n) => !n.isReadBy(userId: userId) && n.isVisibleTo(role, userId: userId),
        )
        .length;
  }

  void setActiveUserName(String name) {
    if (_activeUserName == name) return;
    _activeUserName = name;
    notifyListeners();
  }

  void toggleOfflineMode() {
    _isOffline = !_isOffline;
    notifyListeners();
  }

  Future<int> syncOfflineReports() async {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return 0;
    if (_pendingSyncReports.isEmpty) return 0;
    final pending = List.of(_pendingSyncReports);

    if (!_firebaseSession || _repository == null) {
      for (final report in pending) {
        _notifyReportSubmitted(report);
      }
      _pendingSyncReports.clear();
      notifyListeners();
      return pending.length;
    }

    var syncedCount = 0;
    final failed = <CityReport>[];
    for (final report in pending) {
      try {
        await _repository
            .createReport(report)
            .timeout(const Duration(seconds: 15));
        _notifyReportSubmitted(report);
        syncedCount++;
      } catch (e) {
        debugPrint('syncOfflineReports error: $e');
        failed.add(report);
      }
    }

    _pendingSyncReports
      ..clear()
      ..addAll(failed);
    notifyListeners();
    return syncedCount;
  }

  Future<({int users, int reports})> seedDemoDataToFirestore({bool isAdmin = false}) async {
    final repo = _repository;
    if (repo == null) {
      return (users: 0, reports: 0);
    }
    return repo.seedDemoDataToFirestore(
      users: demoAccountUsers,
      reports: demoReports,
      currentUserId: _activeUserId,
      isAdmin: isAdmin,
    );
  }

  Future<void> hydrateLocalState() async {
    if (_localStateHydrated) return;
    _localStateHydrated = true;
    final savedDraft = await _localPrefs.loadReportDraft();
    final savedRead = await _localPrefs.loadReadNotifications();
    if (_disposed) return;

    var changed = false;
    if (savedDraft != null && !savedDraft.isEmpty && _currentDraft == null) {
      _currentDraft = savedDraft;
      changed = true;
    }
    if (savedRead.isNotEmpty) {
      savedRead.forEach((userId, ids) {
        _persistedReadNotifIds.putIfAbsent(userId, () => <String>{}).addAll(ids);
      });
      if (_applyPersistedReadStateToNotifications()) {
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  bool _applyPersistedReadStateToNotifications() {
    if (_persistedReadNotifIds.isEmpty) return false;
    var changed = false;
    for (var i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      var nextIsRead = n.isRead;
      Set<String>? nextReadBy;

      final defaultIds = _persistedReadNotifIds['_default'];
      if (defaultIds != null && defaultIds.contains(n.id) && !nextIsRead) {
        nextIsRead = true;
      }
      _persistedReadNotifIds.forEach((userKey, ids) {
        if (userKey == '_default' || !ids.contains(n.id)) return;
        if (!n.readByUserIds.contains(userKey)) {
          nextReadBy ??= Set<String>.of(n.readByUserIds);
          nextReadBy!.add(userKey);
          if (n.targetUserIds != null && n.targetUserIds!.length == 1) {
            nextIsRead = true;
          }
        }
      });
      if (nextIsRead != n.isRead || nextReadBy != null) {
        _notifications[i] = n.copyWith(
          isRead: nextIsRead != n.isRead ? nextIsRead : null,
          readByUserIds: nextReadBy,
        );
        changed = true;
      }
    }
    return changed;
  }

  void saveDraft(ReportDraft draft, {bool notify = true}) {
    _currentDraft = draft;
    unawaited(_localPrefs.saveReportDraft(draft));
    if (notify) notifyListeners();
  }

  void clearDraft() {
    if (_currentDraft == null) return;
    _currentDraft = null;
    unawaited(_localPrefs.saveReportDraft(null));
    notifyListeners();
  }

  /// Connects or disconnects live Cloud Firestore streams when user auth state
  /// changes. When [_useFirebase] is true, both Guest (read-only) and
  /// authenticated users stream real reports from Cloud Firestore without
  /// falling back to [demoReports]. When [_useFirebase] is false (offline demo
  /// / unit tests), keeps in-memory [demoReports].
  void syncSession({
    required String userId,
    required String userName,
    required bool firebaseSession,
    String? userPhotoUrl,
    UserRole? userRole,
    bool isGuest = false,
  }) {
    final effectiveIsGuest = isGuest || (_useFirebase && userId.isEmpty);
    final nextFirebaseSession =
        !effectiveIsGuest &&
        userId.isNotEmpty &&
        firebaseSession &&
        _useFirebase &&
        _repository != null;
    final needsLiveReportsSub =
        _useFirebase && _repository != null && _reportsSub == null;
    final userSwitched =
        _activeUserId != userId ||
        _activeUserRole != userRole ||
        _isGuest != effectiveIsGuest;
    final sessionChanged =
        _firebaseSession != nextFirebaseSession ||
        userSwitched ||
        needsLiveReportsSub;
    if (userSwitched) {
      _chatSessionGeneration++;
      _lastChatInteractionId = null;
      _chatNotice = null;
      _isChatLoading = false;
    }
    _activeUserId = userId;
    _activeUserName = userName;
    _activeUserPhotoUrl = userPhotoUrl;
    _activeUserRole = userRole;
    _isGuest = effectiveIsGuest;

    if (!sessionChanged) {
      notifyListeners();
      return;
    }

    final wasFirebaseSession = _firebaseSession;
    _cancelLiveSubscriptions();

    _firebaseSession = nextFirebaseSession;

    if (userSwitched) {
      _upvotedReportIds.clear();
      _checkedUpvoteReportIds.clear();
    }

    if (!_useFirebase || _repository == null) {
      _isLoadingReports = false;
      _reportsSyncError = null;
      if (wasFirebaseSession) {
        _reports
          ..clear()
          ..addAll(demoReports);
        _notifications
          ..clear()
          ..addAll(_buildInitialNotifications());
        _flags
          ..clear()
          ..addAll(_buildInitialFlags());
        _assignmentLogs
          ..clear()
          ..addAll(_buildInitialAssignmentLogs(demoReports));
        _commentsByReport.clear();
        _upvotedReportIds.clear();
        _checkedUpvoteReportIds.clear();
        _applyPersistedReadStateToNotifications();
      }
      _applyOfflineReportOwnership(userId: userId, isGuest: effectiveIsGuest);
      notifyListeners();
      return;
    }

    // Live Firestore mode: Guest gets read-only public reports stream, never demoReports.
    if (!_firebaseSession) {
      _upvotedReportIds.clear();
      _checkedUpvoteReportIds.clear();
      _flags.clear();
      _assignmentLogs.clear();
      _notifications.clear();
      _commentsByReport.clear();
      if (_pendingSyncReports.isNotEmpty) {
        final pendingIds = _pendingSyncReports.map((r) => r.id).toSet();
        _reports.removeWhere((r) => pendingIds.contains(r.id));
        _pendingSyncReports.clear();
      }
      for (var i = 0; i < _reports.length; i++) {
        final report = _reports[i];
        if (report.isMine || report.isUpvoted) {
          _reports[i] = report.copyWith(isMine: false, isUpvoted: false);
        }
      }
      _reportsSyncError = null;
      _isLoadingReports = _reports.isEmpty;
      _subscribeLiveReports(targetUserId: '', isAuthenticatedSession: false);
      notifyListeners();
      return;
    }

    if (!wasFirebaseSession) {
      _notifications.removeWhere((n) => n.isDemoSeed);
      _flags.clear();
      _assignmentLogs.clear();
    }

    _reportsSyncError = null;
    _isLoadingReports = _reports.isEmpty;
    _subscribeLiveReports(targetUserId: userId, isAuthenticatedSession: true);
    _subscribeRoleScopedStreams(userId: userId, userRole: userRole);
    notifyListeners();
  }

  void _cancelLiveSubscriptions() {
    _reportsSub?.cancel();
    _reportsSub = null;
    _flagsSub?.cancel();
    _flagsSub = null;
    _logsSub?.cancel();
    _logsSub = null;
    for (final sub in _commentSubs.values) {
      sub.cancel();
    }
    _commentSubs.clear();
  }

  void _applyOfflineReportOwnership({
    required String userId,
    required bool isGuest,
  }) {
    if (isGuest || userId.isEmpty) {
      for (var i = 0; i < _reports.length; i++) {
        final report = _reports[i];
        if (report.isMine || report.isUpvoted) {
          _reports[i] = report.copyWith(isMine: false, isUpvoted: false);
        }
      }
      return;
    }
    for (var i = 0; i < _reports.length; i++) {
      final report = _reports[i];
      final shouldBeMine = report.authorId == userId;
      if (report.isMine != shouldBeMine) {
        _reports[i] = report.copyWith(isMine: shouldBeMine);
      }
    }
  }

  void _subscribeLiveReports({
    required String targetUserId,
    required bool isAuthenticatedSession,
  }) {
    final repo = _repository;
    if (repo == null) return;
    _reportsSub?.cancel();
    _reportsSub = null;
    final generation = ++_reportsSyncGeneration;
    _reportsSub = repo
        .watchReports(currentUserId: targetUserId)
        .listen(
          (remoteReports) {
            unawaited(
              _applyRemoteReports(
                remoteReports,
                targetUserId: targetUserId,
                isAuthenticatedSession: isAuthenticatedSession,
                generation: generation,
              ),
            );
          },
          onError: (Object error) {
            if (_disposed || generation != _reportsSyncGeneration) return;
            debugPrint('CitizenStore.watchReports error: $error');
            _isLoadingReports = false;
            _reportsSyncError = _mapReportsStreamError(error);
            notifyListeners();
          },
        );
  }

  Future<void> _applyRemoteReports(
    List<CityReport> remoteReports, {
    required String targetUserId,
    required bool isAuthenticatedSession,
    required int generation,
  }) async {
    if (_disposed || generation != _reportsSyncGeneration) return;
    final visible = remoteReports.where((r) => !r.isDeleted).toList();

    if (isAuthenticatedSession && targetUserId.isNotEmpty) {
      final uncheckedIds = [
        for (final r in visible)
          if (_checkedUpvoteReportIds.add(r.id)) r.id,
      ];
      if (uncheckedIds.isNotEmpty && _repository != null) {
        try {
          final newlyUpvoted = await _repository.fetchUpvotedReportIds(
            reportIds: uncheckedIds,
            userId: targetUserId,
          );
          if (_disposed || generation != _reportsSyncGeneration) return;
          _upvotedReportIds.addAll(newlyUpvoted);
        } catch (e) {
          debugPrint('CitizenStore.fetchUpvotedReportIds error: $e');
        }
      }
      if (_disposed || generation != _reportsSyncGeneration) return;
    }

    _isLoadingReports = false;
    _reportsSyncError = null;
    _reports
      ..clear()
      ..addAll(
        visible.map((r) {
          final cachedComments = _commentsByReport[r.id];
          return r.copyWith(
            isMine: isAuthenticatedSession &&
                targetUserId.isNotEmpty &&
                r.authorId == targetUserId,
            isUpvoted:
                isAuthenticatedSession && _upvotedReportIds.contains(r.id),
            comments: cachedComments ?? r.comments,
            commentsCount: cachedComments != null
                ? cachedComments.length
                : r.commentsCount,
          );
        }),
      );
    notifyListeners();
  }

  void _subscribeRoleScopedStreams({
    required String userId,
    required UserRole? userRole,
  }) {
    final repo = _repository;
    if (repo == null) return;
    if (userRole == UserRole.operator || userRole == UserRole.admin) {
      try {
        _flagsSub = repo.watchFlags().listen(
          (remoteFlags) {
            if (_disposed) return;
            _flags
              ..clear()
              ..addAll(remoteFlags);
            notifyListeners();
          },
          onError: (Object error) {
            debugPrint('CitizenStore.watchFlags error: $error');
          },
        );
      } catch (e) {
        debugPrint('CitizenStore.watchFlags note: $e');
      }
    }

    if (userRole == UserRole.admin) {
      try {
        _logsSub = repo.watchVerifiedLogs().listen(
          (remoteLogs) {
            if (_disposed) return;
            _assignmentLogs
              ..clear()
              ..addAll(remoteLogs);
            notifyListeners();
          },
          onError: (Object error) {
            debugPrint('CitizenStore.watchVerifiedLogs error: $error');
          },
        );
      } catch (e) {
        debugPrint('CitizenStore.watchVerifiedLogs note: $e');
      }
    } else if (userRole == UserRole.petugas && userId.isNotEmpty) {
      try {
        _logsSub = repo.watchOfficerLogs(userId).listen(
          (remoteLogs) {
            if (_disposed) return;
            _assignmentLogs
              ..clear()
              ..addAll(remoteLogs);
            notifyListeners();
          },
          onError: (Object error) {
            debugPrint('CitizenStore.watchOfficerLogs error: $error');
          },
        );
      } catch (e) {
        debugPrint('CitizenStore.watchOfficerLogs note: $e');
      }
    }
  }

  /// Refreshes reports from Cloud Firestore when live mode is active, cleanly
  /// restarting the stream subscription and running a one-shot fetch.
  Future<void> refreshReports() async {
    if (_disposed || !_useFirebase || _repository == null) return;

    final targetUserId = _firebaseSession ? _activeUserId : '';
    final isAuthSession = _firebaseSession;
    _reportsSyncError = null;
    if (_reports.isEmpty) {
      _isLoadingReports = true;
    }
    notifyListeners();

    _subscribeLiveReports(
      targetUserId: targetUserId,
      isAuthenticatedSession: isAuthSession,
    );
    final generation = _reportsSyncGeneration;

    try {
      final fetched = await _repository
          .fetchReports(currentUserId: targetUserId)
          .timeout(const Duration(seconds: 12));
      await _applyRemoteReports(
        fetched,
        targetUserId: targetUserId,
        isAuthenticatedSession: isAuthSession,
        generation: generation,
      );
    } on NoSuchMethodError {
      // Minimal test stubs may implement watchReports() without fetchReports().
    } catch (error) {
      if (_disposed || generation != _reportsSyncGeneration) return;
      debugPrint('CitizenStore.refreshReports error: $error');
      _isLoadingReports = false;
      _reportsSyncError = _mapReportsStreamError(error);
      notifyListeners();
    }
  }

  static String _mapReportsStreamError(Object error) {
    if (error is FirebaseException) {
      return switch (error.code) {
        'permission-denied' || 'unauthenticated' =>
          'Laporan belum dapat dimuat saat ini. Periksa izin akses atau coba muat ulang.',
        'unavailable' || 'deadline-exceeded' =>
          'Koneksi sedang terganggu. Periksa internet Anda lalu coba muat ulang.',
        _ =>
          'Gagal memuat daftar laporan. Periksa koneksi Anda lalu coba lagi.',
      };
    }
    if (error is TimeoutException) {
      return 'Waktu memuat laporan habis. Periksa koneksi internet Anda lalu coba lagi.';
    }
    return 'Gagal memuat daftar laporan. Periksa koneksi Anda lalu coba lagi.';
  }

  bool get _canReadLiveComments =>
      _useFirebase && _repository != null && (_firebaseSession || _isGuest);

  void startWatchingComments(String reportId) {
    if (!_canReadLiveComments) return;
    _commentSubs.remove(reportId)?.cancel();
    try {
      _commentSubs[reportId] = _repository!
          .watchComments(reportId)
          .listen(
            (fetched) {
              if (_disposed) return;
              _commentsByReport[reportId] = fetched;
              final index = _reports.indexWhere((r) => r.id == reportId);
              if (index != -1) {
                _reports[index] = _reports[index].copyWith(
                  comments: fetched,
                  commentsCount: fetched.length,
                );
              }
              notifyListeners();
            },
            onError: (Object error) {
              debugPrint('CitizenStore.watchComments error: $error');
            },
          );
    } catch (_) {
      unawaited(loadComments(reportId));
    }
  }

  void stopWatchingComments(String reportId) {
    _commentSubs.remove(reportId)?.cancel();
  }

  Future<void> loadComments(String reportId) async {
    if (!_canReadLiveComments) return;
    try {
      final fetched = await _repository!.fetchComments(reportId);
      if (_disposed) return;
      _commentsByReport[reportId] = fetched;
      final index = _reports.indexWhere((r) => r.id == reportId);
      if (index != -1) {
        _reports[index] = _reports[index].copyWith(
          comments: fetched,
          commentsCount: fetched.length,
        );
        notifyListeners();
      }
    } catch (error) {
      debugPrint('CitizenStore.loadComments error: $error');
    }
  }

  List<CityReport> get reports => List.unmodifiable(_reports);

  List<CityReport> get myReports =>
      List.unmodifiable(_reports.where((report) => report.isMine));

  CityReport? reportById(String reportId) {
    for (final report in _reports) {
      if (report.id == reportId) return report;
    }
    return null;
  }

  /// All reports specifically assigned by an Operator to [officerId].
  List<CityReport> tasksForOfficer(String officerId) {
    final tasks = _reports
        .where((report) => report.assignment?.officerId == officerId)
        .toList();
    tasks.sort(
      (a, b) =>
          b.assignment!.assignedAt.compareTo(a.assignment!.assignedAt),
    );
    return List.unmodifiable(tasks);
  }

  /// Active field tasks assigned to [officerId] (excludes verified history).
  List<CityReport> activeTasksForOfficer(String officerId) {
    final tasks = _reports
        .where(
          (report) =>
              report.assignment?.officerId == officerId &&
              report.assignment!.status != AssignmentStatus.verified,
        )
        .toList();
    tasks.sort((a, b) {
      final aRevisi = a.assignment!.status == AssignmentStatus.needsRevision;
      final bRevisi = b.assignment!.status == AssignmentStatus.needsRevision;
      if (aRevisi != bRevisi) return aRevisi ? -1 : 1;
      return b.assignment!.assignedAt.compareTo(a.assignment!.assignedAt);
    });
    return List.unmodifiable(tasks);
  }

  /// Number of unverified active tasks currently held by [officerId].
  int activeTaskCountForOfficer(String officerId) {
    return _reports
        .where(
          (report) =>
              !report.isDeleted &&
              report.assignment?.officerId == officerId &&
              report.assignment!.status != AssignmentStatus.verified,
        )
        .length;
  }

  /// Number of tasks needing evidence revision currently held by [officerId].
  int needsRevisionCountForOfficer(String officerId) {
    return _reports
        .where(
          (report) =>
              !report.isDeleted &&
              report.assignment?.officerId == officerId &&
              report.assignment!.status == AssignmentStatus.needsRevision,
        )
        .length;
  }

  /// Operator queue: public reports awaiting first officer assignment.
  List<CityReport> get unassignedReports {
    final list = _reports
        .where(
          (report) =>
              !report.isDeleted &&
              report.status == ReportStatus.reported &&
              report.assignment == null,
        )
        .toList();
    list.sort((a, b) {
      final sevCompare = b.severity.compareTo(a.severity);
      if (sevCompare != 0) return sevCompare;
      return b.createdAt.compareTo(a.createdAt);
    });
    return List.unmodifiable(list);
  }

  /// Operator queue: assigned tasks waiting for the officer's acceptance.
  List<CityReport> get pendingAcceptanceReports {
    final list = _reports
        .where(
          (report) =>
              !report.isDeleted &&
              report.assignment?.status == AssignmentStatus.pendingAcceptance,
        )
        .toList();
    list.sort(
      (a, b) => b.assignment!.assignedAt.compareTo(a.assignment!.assignedAt),
    );
    return List.unmodifiable(list);
  }

  /// Operator queue: reports with submitted field evidence waiting verification.
  List<CityReport> get awaitingVerificationReports {
    final list = _reports
        .where(
          (report) =>
              !report.isDeleted &&
              report.assignment?.status == AssignmentStatus.awaitingVerification,
        )
        .toList();
    list.sort((a, b) {
      final aTime = a.assignment!.submittedAt ?? a.assignment!.assignedAt;
      final bTime = b.assignment!.submittedAt ?? b.assignment!.assignedAt;
      return bTime.compareTo(aTime);
    });
    return List.unmodifiable(list);
  }

  /// Operator queue: reports currently returned to Petugas for evidence revision.
  List<CityReport> get needsRevisionReports {
    final list = _reports
        .where(
          (report) =>
              !report.isDeleted &&
              report.assignment?.status == AssignmentStatus.needsRevision,
        )
        .toList();
    list.sort(
      (a, b) => b.assignment!.assignedAt.compareTo(a.assignment!.assignedAt),
    );
    return List.unmodifiable(list);
  }

  /// Operator queue: reports with verified field outcomes.
  List<CityReport> get verifiedReports {
    final list = _reports
        .where(
          (report) =>
              !report.isDeleted &&
              report.assignment?.status == AssignmentStatus.verified,
        )
        .toList();
    list.sort((a, b) {
      final aTime = a.updatedAt ?? a.assignment!.submittedAt ?? a.createdAt;
      final bTime = b.updatedAt ?? b.assignment!.submittedAt ?? b.createdAt;
      return bTime.compareTo(aTime);
    });
    return List.unmodifiable(list);
  }

  /// Count of unassigned reports waiting Operator dispatch.
  int get pendingAssignmentCount => unassignedReports.length;

  /// Count of reports waiting Operator verification decision.
  int get awaitingVerificationCount => awaitingVerificationReports.length;

  /// Tasks already sent by [officerId] to the Operator (awaiting verification,
  /// revision requested, or verified).
  List<CityReport> historyTasksForOfficer(String officerId) {
    const historyStatuses = {
      AssignmentStatus.awaitingVerification,
      AssignmentStatus.needsRevision,
      AssignmentStatus.verified,
    };
    final tasks = _reports
        .where(
          (report) =>
              report.assignment?.officerId == officerId &&
              historyStatuses.contains(report.assignment!.status),
        )
        .toList();
    tasks.sort((a, b) {
      final aDate = a.assignment!.submittedAt ?? a.assignment!.assignedAt;
      final bDate = b.assignment!.submittedAt ?? b.assignment!.assignedAt;
      return bDate.compareTo(aDate);
    });
    return List.unmodifiable(tasks);
  }

  /// Petugas Stage 1: accept the special assignment from Operator.
  /// Intentionally does NOT change the public [CityReport.status].
  bool acceptAssignment(String reportId, {required String officerId}) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    final index = _reports.indexWhere((r) => r.id == reportId);
    if (index == -1) return false;
    final report = _reports[index];
    final assignment = report.assignment;
    if (assignment == null ||
        assignment.officerId != officerId ||
        assignment.status != AssignmentStatus.pendingAcceptance) {
      return false;
    }

    final updatedAssignment = assignment.copyWith(
      status: AssignmentStatus.accepted,
      acceptedAt: DateTime.now(),
    );
    _reports[index] = report.copyWith(assignment: updatedAssignment);
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      unawaited(
        _repository
            .updateOfficerAssignment(
              reportId: reportId,
              assignment: updatedAssignment,
            )
            .catchError((Object e) {
              debugPrint('acceptAssignment sync error: $e');
            }),
      );
    }
    return true;
  }

  /// Petugas Stage 2: start field work on an accepted assignment.
  /// Intentionally does NOT change the public [CityReport.status].
  bool startAssignmentWork(String reportId, {required String officerId}) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    final index = _reports.indexWhere((r) => r.id == reportId);
    if (index == -1) return false;
    final report = _reports[index];
    final assignment = report.assignment;
    if (assignment == null ||
        assignment.officerId != officerId ||
        assignment.status != AssignmentStatus.accepted) {
      return false;
    }

    final updatedAssignment = assignment.copyWith(
      status: AssignmentStatus.inProgress,
      startedAt: DateTime.now(),
    );
    _reports[index] = report.copyWith(assignment: updatedAssignment);
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      unawaited(
        _repository
            .updateOfficerAssignment(
              reportId: reportId,
              assignment: updatedAssignment,
            )
            .catchError((Object e) {
              debugPrint('startAssignmentWork sync error: $e');
            }),
      );
    }
    return true;
  }

  /// Petugas Stage 3: upload evidence photos + handling notes (or obstacle
  /// reason) and submit to Operator for verification.
  /// Intentionally does NOT change the public [CityReport.status].
  bool submitAssignmentReport({
    required String reportId,
    required String officerId,
    required OfficerWorkOutcome outcome,
    required String officerNote,
    required List<String> evidencePhotoPaths,
  }) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    final index = _reports.indexWhere((r) => r.id == reportId);
    if (index == -1) return false;
    final report = _reports[index];
    final assignment = report.assignment;
    if (assignment == null || assignment.officerId != officerId) {
      return false;
    }
    if (assignment.status != AssignmentStatus.inProgress &&
        assignment.status != AssignmentStatus.needsRevision) {
      return false;
    }
    final cleanNote = officerNote.trim();
    if (cleanNote.isEmpty || evidencePhotoPaths.isEmpty) {
      return false;
    }

    final now = DateTime.now();
    final updatedAssignment = assignment.copyWith(
      status: AssignmentStatus.awaitingVerification,
      outcome: outcome,
      officerNote: cleanNote,
      evidencePhotoPaths: List.unmodifiable(evidencePhotoPaths),
      submittedAt: now,
    );
    _reports[index] = report.copyWith(assignment: updatedAssignment);
    _assignmentLogs.insert(
      0,
      AssignmentLog(
        id: 'log-${now.microsecondsSinceEpoch}',
        reportId: report.id,
        reportTitle: report.title,
        reportAddress: report.address,
        officerId: updatedAssignment.officerId,
        officerName: updatedAssignment.officerName,
        outcome: outcome,
        officerNote: cleanNote,
        evidencePhotoPaths: List.unmodifiable(evidencePhotoPaths),
        assignmentStatus: AssignmentStatus.awaitingVerification,
        submittedAt: now,
      ),
    );
    _pushNotification(
      title: 'Bukti Lapangan Siap Diverifikasi',
      body:
          '${updatedAssignment.officerName} mengirim bukti penanganan untuk '
          '"${report.title}".',
      iconType: 'verification',
      reportId: report.id,
      targetRoles: const {UserRole.operator},
    );
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      unawaited(
        _repository
            .submitOfficerReport(
              report: report,
              assignment: updatedAssignment,
            )
            .catchError((Object e) {
              debugPrint('submitAssignmentReport sync error: $e');
            }),
      );
    }
    return true;
  }

  /// Operator Stage 1: assigns a report to an active Petugas and sets
  /// the public [CityReport.status] to [ReportStatus.inProgress] ("Diproses").
  bool assignReportToOfficer({
    required String reportId,
    required AppUser operatorUser,
    required AppUser officer,
    required AssignmentPriority priority,
    required String instruction,
  }) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    if (operatorUser.role != UserRole.operator || operatorUser.isSuspended) {
      return false;
    }
    if (officer.role != UserRole.petugas || officer.isSuspended) {
      return false;
    }
    final cleanInstruction = instruction.trim();
    if (cleanInstruction.isEmpty || cleanInstruction.length > 500) {
      return false;
    }

    final index = _reports.indexWhere((r) => r.id == reportId);
    if (index == -1) return false;
    final report = _reports[index];
    if (report.isDeleted) return false;

    final canAssign =
        report.status == ReportStatus.reported ||
        (report.status == ReportStatus.inProgress &&
            (report.assignment == null ||
                report.assignment!.status ==
                    AssignmentStatus.pendingAcceptance));
    if (!canAssign) return false;

    final now = DateTime.now();
    final operatorDisplayName = operatorUser.name.trim().length >= 2
        ? operatorUser.name.trim()
        : 'Operator';
    final newAssignment = OfficerAssignment(
      officerId: officer.id,
      officerName: officer.name.trim(),
      assignedById: operatorUser.id,
      assignedByName: operatorDisplayName,
      assignedAt: now,
      priority: priority,
      status: AssignmentStatus.pendingAcceptance,
      operatorInstruction: cleanInstruction,
    );

    _reports[index] = report.copyWith(
      status: ReportStatus.inProgress,
      assignment: newAssignment,
      updatedAt: now,
    );
    _pushNotification(
      title: 'Penugasan Baru dari Operator',
      body:
          'Anda ditugaskan menangani "${report.title}" '
          '(prioritas ${priority.label}).',
      iconType: 'assignment',
      reportId: report.id,
      targetRoles: const {UserRole.petugas},
      targetUserIds: {officer.id},
    );
    if (report.authorId.isNotEmpty) {
      _pushNotification(
        title: 'Laporan Sedang Diproses',
        body:
            'Laporan "${report.title}" kini ditangani oleh ${officer.name.trim()}.',
        iconType: 'assignment',
        reportId: report.id,
        targetRoles: const {UserRole.warga},
        targetUserIds: {report.authorId},
      );
    }
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      unawaited(
        _repository
            .updateReportByOperator(
              reportId: reportId,
              status: ReportStatus.inProgress,
              assignment: newAssignment,
            )
            .catchError((Object e) {
              debugPrint('assignReportToOfficer sync error: $e');
            }),
      );
    }
    return true;
  }

  /// Operator Stage 2A: approves Petugas evidence, sets the final public
  /// status to [ReportStatus.done] or [ReportStatus.cannotResolve], and
  /// forwards the verified result to Admin oversight (`assignment_logs`).
  bool verifyAssignment({
    required String reportId,
    required AppUser operatorUser,
    required ReportStatus finalStatus,
    String verificationNote = '',
  }) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    if (operatorUser.role != UserRole.operator || operatorUser.isSuspended) {
      return false;
    }
    if (finalStatus != ReportStatus.done &&
        finalStatus != ReportStatus.cannotResolve) {
      return false;
    }

    final index = _reports.indexWhere((r) => r.id == reportId);
    if (index == -1) return false;
    final report = _reports[index];
    final assignment = report.assignment;
    if (assignment == null ||
        assignment.status != AssignmentStatus.awaitingVerification) {
      return false;
    }

    final now = DateTime.now();
    final cleanNote = verificationNote.trim();
    final resolvedNote = cleanNote.isNotEmpty
        ? cleanNote
        : 'Diverifikasi oleh ${operatorUser.name} dengan status publik ${finalStatus.label}.';

    final updatedAssignment = assignment.copyWith(
      status: AssignmentStatus.verified,
      revisionNote: '',
    );
    _reports[index] = report.copyWith(
      status: finalStatus,
      assignment: updatedAssignment,
      updatedAt: now,
    );

    final logIndex = _assignmentLogs.indexWhere(
      (log) => log.reportId == reportId,
    );
    if (logIndex != -1) {
      _assignmentLogs[logIndex] = _assignmentLogs[logIndex].copyWith(
        assignmentStatus: AssignmentStatus.verified,
        verificationNote: resolvedNote,
        verifiedAt: now,
      );
    } else {
      _assignmentLogs.insert(
        0,
        AssignmentLog(
          id: 'log-verified-${now.microsecondsSinceEpoch}',
          reportId: report.id,
          reportTitle: report.title,
          reportAddress: report.address,
          officerId: updatedAssignment.officerId,
          officerName: updatedAssignment.officerName,
          outcome: updatedAssignment.outcome ?? OfficerWorkOutcome.resolved,
          officerNote: updatedAssignment.officerNote,
          evidencePhotoPaths: updatedAssignment.evidencePhotoPaths,
          assignmentStatus: AssignmentStatus.verified,
          submittedAt: updatedAssignment.submittedAt ?? now,
          verificationNote: resolvedNote,
          verifiedAt: now,
        ),
      );
    }

    if (report.authorId.isNotEmpty) {
      _pushNotification(
        title: finalStatus == ReportStatus.done
            ? 'Laporan Selesai'
            : 'Status Laporan Diperbarui',
        body: 'Laporan "${report.title}" kini berstatus ${finalStatus.label}.',
        iconType: 'verification',
        reportId: report.id,
        targetRoles: const {UserRole.warga},
        targetUserIds: {report.authorId},
      );
    }
    _pushNotification(
      title: 'Hasil Tugas Diverifikasi',
      body:
          'Operator memverifikasi tugas "${report.title}" dengan status '
          '${finalStatus.label}.',
      iconType: 'verification',
      reportId: report.id,
      targetRoles: const {UserRole.petugas},
      targetUserIds: {assignment.officerId},
    );
    _pushNotification(
      title: 'Laporan Terverifikasi',
      body:
          'Operator memverifikasi "${report.title}" sebagai ${finalStatus.label}.',
      iconType: 'verification',
      reportId: report.id,
      targetRoles: const {UserRole.admin},
    );
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      unawaited(
        _repository
            .updateReportByOperator(
              reportId: reportId,
              status: finalStatus,
              assignment: updatedAssignment,
            )
            .catchError((Object e) {
              debugPrint('verifyAssignment sync error: $e');
            }),
      );
      unawaited(
        _repository
            .updateLatestAssignmentLog(
              reportId: reportId,
              assignmentStatus: AssignmentStatus.verified,
              verificationNote: resolvedNote,
              verifiedAt: now,
            )
            .catchError((Object e) {
              debugPrint('verifyAssignment log sync error: $e');
            }),
      );
    }
    return true;
  }

  /// Operator Stage 2B: returns the assignment to Petugas with status
  /// [AssignmentStatus.needsRevision] and a required [revisionNote].
  /// Keeps public [CityReport.status] at [ReportStatus.inProgress] ("Diproses").
  bool requestAssignmentRevision({
    required String reportId,
    required AppUser operatorUser,
    required String revisionNote,
  }) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    if (operatorUser.role != UserRole.operator || operatorUser.isSuspended) {
      return false;
    }
    final cleanNote = revisionNote.trim();
    if (cleanNote.isEmpty || cleanNote.length > 500) {
      return false;
    }

    final index = _reports.indexWhere((r) => r.id == reportId);
    if (index == -1) return false;
    final report = _reports[index];
    final assignment = report.assignment;
    if (assignment == null ||
        assignment.status != AssignmentStatus.awaitingVerification) {
      return false;
    }

    final now = DateTime.now();
    final updatedAssignment = assignment.copyWith(
      status: AssignmentStatus.needsRevision,
      revisionNote: cleanNote,
    );
    _reports[index] = report.copyWith(
      status: ReportStatus.inProgress,
      assignment: updatedAssignment,
      updatedAt: now,
    );

    final logIndex = _assignmentLogs.indexWhere(
      (log) => log.reportId == reportId,
    );
    if (logIndex != -1) {
      _assignmentLogs[logIndex] = _assignmentLogs[logIndex].copyWith(
        assignmentStatus: AssignmentStatus.needsRevision,
        verificationNote: cleanNote,
      );
    }

    _pushNotification(
      title: 'Permintaan Revisi dari Operator',
      body:
          'Tugas "${report.title}" dikembalikan ke ${assignment.officerName}: '
          '$cleanNote',
      iconType: 'revision',
      reportId: report.id,
      targetRoles: const {UserRole.petugas},
      targetUserIds: {assignment.officerId},
    );
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      unawaited(
        _repository
            .updateReportByOperator(
              reportId: reportId,
              status: ReportStatus.inProgress,
              assignment: updatedAssignment,
            )
            .catchError((Object e) {
              debugPrint('requestAssignmentRevision sync error: $e');
            }),
      );
      unawaited(
        _repository
            .updateLatestAssignmentLog(
              reportId: reportId,
              assignmentStatus: AssignmentStatus.needsRevision,
              verificationNote: cleanNote,
            )
            .catchError((Object e) {
              debugPrint('requestAssignmentRevision log sync error: $e');
            }),
      );
    }
    return true;
  }

  /// Persists a user-submitted content flag into the Moderation Queue and
  /// notifies Operator & Admin.
  ContentFlag? flagReport({
    required String reportId,
    required String reason,
    String? reporterId,
    String? reporterName,
    String? commentId,
    String? contentPreview,
  }) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return null;
    final report = reportById(reportId);
    if (report == null) return null;
    final cleanReason = reason.trim().isEmpty ? 'Spam' : reason.trim();
    final now = DateTime.now();
    var flagId = 'flag-${now.microsecondsSinceEpoch}';
    if (_firebaseSession && _repository != null) {
      try {
        final generatedId = _repository.newFlagId();
        if (generatedId.isNotEmpty) flagId = generatedId;
      } catch (_) {}
    }

    final flag = ContentFlag(
      id: flagId,
      reportId: report.id,
      reportTitle: report.title,
      reportCategory: report.category,
      targetType: commentId == null ? 'report' : 'comment',
      commentId: commentId,
      contentPreview: (contentPreview ?? report.description).trim(),
      reason: cleanReason,
      reportedById: (reporterId ?? _activeUserId).trim().isEmpty
          ? 'anonymous'
          : (reporterId ?? _activeUserId).trim(),
      reportedByName: (reporterName ?? _activeUserName).trim().isEmpty
          ? 'Warga Kota'
          : (reporterName ?? _activeUserName).trim(),
      createdAt: now,
      status: FlagStatus.pending,
      classification: FlagClassification.fromReason(cleanReason),
    );
    _flags.insert(0, flag);
    _pushNotification(
      title: commentId == null
          ? 'Laporan Perlu Ditinjau'
          : 'Komentar Perlu Ditinjau',
      body:
          '"${report.title}" ditandai sebagai $cleanReason oleh '
          '${flag.reportedByName}.',
      iconType: 'moderation',
      reportId: report.id,
      targetRoles: const {UserRole.operator},
    );
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      try {
        unawaited(
          _repository.createFlag(flag).catchError((Object e) {
            debugPrint('flagReport sync error: $e');
            return flag.id;
          }),
        );
      } catch (e) {
        debugPrint('flagReport sync note: $e');
      }
    }
    return flag;
  }

  /// Operator moderation action: classifies a flagged item and escalates it to
  /// Admin for final soft-delete decision. Operator never soft-deletes content.
  bool escalateFlagToAdmin({
    required String flagId,
    required AppUser operatorUser,
    required FlagClassification classification,
    required String operatorNote,
  }) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    if ((operatorUser.role != UserRole.operator &&
            operatorUser.role != UserRole.admin) ||
        operatorUser.isSuspended) {
      return false;
    }
    final cleanNote = operatorNote.trim();
    if (cleanNote.length < 5 || cleanNote.length > 500) {
      return false;
    }
    final index = _flags.indexWhere((f) => f.id == flagId);
    if (index == -1) return false;
    final current = _flags[index];
    if (current.status == FlagStatus.resolved) return false;

    final reviewedAt = DateTime.now();
    _flags[index] = current.copyWith(
      status: FlagStatus.escalatedToAdmin,
      classification: classification,
      operatorNote: cleanNote,
      reviewedByName: operatorUser.name,
      reviewedAt: reviewedAt,
    );
    _pushNotification(
      title: 'Eskalasi Moderasi dari Operator',
      body:
          '"${current.reportTitle}" diklasifikasi ${classification.label} dan '
          'dieskalasi ke Admin.',
      iconType: 'moderation',
      reportId: current.reportId,
      targetRoles: const {UserRole.admin},
    );
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      try {
        unawaited(
          _repository
              .updateFlagReview(
                flagId: flagId,
                status: FlagStatus.escalatedToAdmin,
                classification: classification,
                operatorNote: cleanNote,
                reviewedByName: operatorUser.name,
                reviewedAt: reviewedAt,
              )
              .catchError((Object e) {
                debugPrint('escalateFlagToAdmin sync error: $e');
              }),
        );
      } catch (e) {
        debugPrint('escalateFlagToAdmin sync note: $e');
      }
    }
    return true;
  }

  /// Operator moderation action: marks a pending flag as reviewed & safe
  /// (no violation found).
  bool markFlagReviewedNoViolation({
    required String flagId,
    required AppUser operatorUser,
    String operatorNote = '',
  }) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    if ((operatorUser.role != UserRole.operator &&
            operatorUser.role != UserRole.admin) ||
        operatorUser.isSuspended) {
      return false;
    }
    final index = _flags.indexWhere((f) => f.id == flagId);
    if (index == -1) return false;
    final current = _flags[index];
    if (current.status == FlagStatus.resolved) return false;

    final reviewedAt = DateTime.now();
    final resolvedNote = operatorNote.trim().isNotEmpty
        ? operatorNote.trim()
        : 'Ditinjau oleh ${operatorUser.name}: tidak ditemukan pelanggaran.';
    _flags[index] = current.copyWith(
      status: FlagStatus.dismissed,
      operatorNote: resolvedNote,
      reviewedByName: operatorUser.name,
      reviewedAt: reviewedAt,
    );
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      try {
        unawaited(
          _repository
              .updateFlagReview(
                flagId: flagId,
                status: FlagStatus.dismissed,
                operatorNote: resolvedNote,
                reviewedByName: operatorUser.name,
                reviewedAt: reviewedAt,
              )
              .catchError((Object e) {
                debugPrint('markFlagReviewedNoViolation sync error: $e');
              }),
        );
      } catch (e) {
        debugPrint('markFlagReviewedNoViolation sync note: $e');
      }
    }
    return true;
  }

  /// Admin-only moderation action: soft-deletes a flagged report or comment as
  /// `<telah dihapus admin>` and resolves related flags.
  bool softDeleteFlaggedReportByAdmin({
    required String flagId,
    required AppUser adminUser,
  }) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    if (adminUser.role != UserRole.admin || adminUser.isSuspended) {
      return false;
    }
    final flagIndex = _flags.indexWhere((f) => f.id == flagId);
    if (flagIndex == -1) return false;
    final flag = _flags[flagIndex];
    final reviewedAt = DateTime.now();

    if (flag.targetType == 'comment' &&
        flag.commentId != null &&
        flag.commentId!.isNotEmpty) {
      return _softDeleteCommentAndResolveFlags(
        reportId: flag.reportId,
        commentId: flag.commentId!,
        adminUser: adminUser,
        reviewedAt: reviewedAt,
        reasonLabel: flag.classification.label,
        forceResolveEvenIfCommentMissing: true,
      );
    }

    final reportIndex = _reports.indexWhere((r) => r.id == flag.reportId);
    final deletedAuthorId = reportIndex != -1
        ? _reports[reportIndex].authorId
        : '';
    if (reportIndex != -1) {
      final report = _reports[reportIndex];
      _reports[reportIndex] = report.copyWith(
        title: '<telah dihapus admin>',
        description: '<telah dihapus admin>',
        isDeleted: true,
        updatedAt: reviewedAt,
      );
    }

    final resolvedFlagIds = <String>[];
    for (var i = 0; i < _flags.length; i++) {
      if (_flags[i].reportId == flag.reportId &&
          _flags[i].targetType != 'comment') {
        _flags[i] = _flags[i].copyWith(
          status: FlagStatus.resolved,
          reviewedByName: adminUser.name,
          reviewedAt: reviewedAt,
        );
        resolvedFlagIds.add(_flags[i].id);
      }
    }

    _pushNotification(
      title: 'Tindakan Moderasi Admin',
      body:
          'Admin telah menghapus laporan "${flag.reportTitle}" '
          'dari forum publik.',
      iconType: 'moderation',
      reportId: flag.reportId,
      targetRoles: const {UserRole.operator},
    );
    if (deletedAuthorId.isNotEmpty) {
      _pushNotification(
        title: 'Laporan Dihapus oleh Admin',
        body:
            'Laporan "${flag.reportTitle}" dihapus karena melanggar pedoman '
            'komunitas (${flag.classification.label}).',
        iconType: 'moderation',
        reportId: flag.reportId,
        targetRoles: const {UserRole.warga},
        targetUserIds: {deletedAuthorId},
      );
    }
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      try {
        unawaited(
          _repository
              .softDeleteReportByAdmin(reportId: flag.reportId)
              .catchError((Object e) {
                debugPrint('softDeleteFlaggedReportByAdmin sync error: $e');
              }),
        );
        for (final resolvedId in resolvedFlagIds) {
          unawaited(
            _repository
                .updateFlagReview(
                  flagId: resolvedId,
                  status: FlagStatus.resolved,
                  reviewedByName: adminUser.name,
                  reviewedAt: reviewedAt,
                )
                .catchError((Object e) {
                  debugPrint('softDeleteFlaggedReportByAdmin flag sync error: $e');
                }),
          );
        }
      } catch (e) {
        debugPrint('softDeleteFlaggedReportByAdmin sync note: $e');
      }
    }
    return true;
  }

  bool _softDeleteCommentAndResolveFlags({
    required String reportId,
    required String commentId,
    required AppUser adminUser,
    required DateTime reviewedAt,
    String? reasonLabel,
    bool forceResolveEvenIfCommentMissing = false,
  }) {
    final reportIndex = _reports.indexWhere((r) => r.id == reportId);
    final currentComments = reportIndex != -1
        ? _reports[reportIndex].comments
        : (_commentsByReport[reportId] ?? const <ReportComment>[]);
    final commentIndex = currentComments.indexWhere((c) => c.id == commentId);
    if (commentIndex == -1 && !forceResolveEvenIfCommentMissing) {
      return false;
    }

    var deletedCommentAuthorId = '';
    var reportTitle = reportIndex != -1 ? _reports[reportIndex].title : 'Laporan';
    if (commentIndex != -1) {
      final target = currentComments[commentIndex];
      if (target.isDeleted && !forceResolveEvenIfCommentMissing) {
        return false;
      }
      deletedCommentAuthorId = target.authorId;
      final updatedComments = List<ReportComment>.of(currentComments);
      updatedComments[commentIndex] = ReportComment(
        id: target.id,
        authorId: target.authorId,
        author: target.author,
        message: '<telah dihapus admin>',
        createdAt: target.createdAt,
        isDeleted: true,
      );
      _commentsByReport[reportId] = updatedComments;
      if (reportIndex != -1) {
        _reports[reportIndex] = _reports[reportIndex].copyWith(
          comments: updatedComments,
        );
      }
    }

    final resolvedFlagIds = <String>[];
    for (var i = 0; i < _flags.length; i++) {
      final f = _flags[i];
      if (f.reportId == reportId && f.commentId == commentId) {
        if (reportTitle == 'Laporan' && f.reportTitle.isNotEmpty) {
          reportTitle = f.reportTitle;
        }
        _flags[i] = f.copyWith(
          status: FlagStatus.resolved,
          reviewedByName: adminUser.name,
          reviewedAt: reviewedAt,
        );
        resolvedFlagIds.add(f.id);
      }
    }

    if (deletedCommentAuthorId.isNotEmpty &&
        deletedCommentAuthorId != adminUser.id) {
      _pushNotification(
        title: 'Komentar Dihapus oleh Admin',
        body: reasonLabel != null
            ? 'Komentar Anda pada "$reportTitle" dihapus karena melanggar '
                  'pedoman komunitas ($reasonLabel).'
            : 'Komentar Anda pada "$reportTitle" dihapus oleh Admin.',
        iconType: 'moderation',
        reportId: reportId,
        targetRoles: const {UserRole.warga},
        targetUserIds: {deletedCommentAuthorId},
      );
    }
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      try {
        unawaited(
          _repository
              .softDeleteCommentByAdmin(
                reportId: reportId,
                commentId: commentId,
              )
              .catchError((Object e) {
                debugPrint('softDeleteCommentByAdmin sync error: $e');
              }),
        );
        for (final resolvedId in resolvedFlagIds) {
          unawaited(
            _repository
                .updateFlagReview(
                  flagId: resolvedId,
                  status: FlagStatus.resolved,
                  reviewedByName: adminUser.name,
                  reviewedAt: reviewedAt,
                )
                .catchError((Object e) {
                  debugPrint('softDeleteCommentByAdmin flag sync error: $e');
                }),
          );
        }
      } catch (e) {
        debugPrint('softDeleteCommentByAdmin sync note: $e');
      }
    }
    return true;
  }

  /// Admin-only moderation action: soft-deletes a specific comment inside a
  /// report thread as `<telah dihapus admin>` and resolves matching flags.
  bool softDeleteCommentByAdmin({
    required String reportId,
    required String commentId,
    required AppUser adminUser,
  }) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    if (adminUser.role != UserRole.admin || adminUser.isSuspended) {
      return false;
    }
    return _softDeleteCommentAndResolveFlags(
      reportId: reportId,
      commentId: commentId,
      adminUser: adminUser,
      reviewedAt: DateTime.now(),
    );
  }

  /// Admin-only action: toggles whether a public report is pinned at the top
  /// of feeds and oversight monitors.
  bool toggleReportPinByAdmin({
    required String reportId,
    required AppUser adminUser,
  }) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return false;
    if (adminUser.role != UserRole.admin || adminUser.isSuspended) {
      return false;
    }
    final index = _reports.indexWhere((r) => r.id == reportId);
    if (index == -1) return false;
    final report = _reports[index];
    if (report.isDeleted) return false;

    final nextPinned = !report.isPinned;
    _reports[index] = report.copyWith(
      isPinned: nextPinned,
      updatedAt: DateTime.now(),
    );
    if (nextPinned && report.authorId.isNotEmpty) {
      _pushNotification(
        title: 'Laporan Anda Disematkan',
        body:
            'Admin menyematkan "${report.title}" sebagai laporan prioritas '
            'di forum.',
        iconType: 'pin',
        reportId: report.id,
        targetRoles: const {UserRole.warga},
        targetUserIds: {report.authorId},
      );
    }
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      unawaited(
        _repository
            .updateReportPinByAdmin(
              reportId: reportId,
              isPinned: nextPinned,
            )
            .catchError((Object e) {
              debugPrint('toggleReportPinByAdmin sync error: $e');
            }),
      );
    }
    return true;
  }

  Future<ReportSubmitResult> submitReportAsync({
    required String title,
    required String description,
    required String category,
    required String address,
    required double latitude,
    required double longitude,
    required String photoPath,
    required bool isAnonymous,
    required int severity,
  }) async {
    if (_isGuest) {
      return const ReportSubmitResult(
        success: false,
        errorMessage:
            'Mode Tamu tidak dapat membuat laporan. Silakan masuk terlebih dahulu.',
      );
    }
    if (_useFirebase && !_firebaseSession) {
      return const ReportSubmitResult(
        success: false,
        errorMessage:
            'Sesi pengguna tidak ditemukan. Silakan masuk sebelum mengirim laporan.',
      );
    }
    final now = DateTime.now();
    final repo = _repository;
    final useLiveFirestore = _firebaseSession && repo != null;
    final docId = useLiveFirestore
        ? repo.newReportId()
        : now.microsecondsSinceEpoch.toString();

    final newReport = CityReport(
      id: docId,
      authorId: _activeUserId,
      authorName: isAnonymous ? 'Warga Anonim' : _activeUserName,
      authorPhotoUrl: isAnonymous ? null : _activeUserPhotoUrl,
      title: title.trim(),
      description: description.trim(),
      category: category,
      address: address.trim(),
      latitude: latitude,
      longitude: longitude,
      createdAt: now,
      updatedAt: now,
      votes: 0,
      comments: const [],
      commentsCount: 0,
      status: ReportStatus.reported,
      isMine: true,
      isAnonymous: isAnonymous,
      photoPath: photoPath,
      severity: severity.clamp(1, 5),
    );

    if (_isOffline) {
      _pendingSyncReports.add(newReport);
      _reports.insert(0, newReport);
      _currentDraft = null;
      unawaited(_localPrefs.saveReportDraft(null));
      notifyListeners();
      return ReportSubmitResult(
        success: true,
        savedOffline: true,
        report: newReport,
      );
    }

    if (useLiveFirestore) {
      if (_activeUserId.isEmpty) {
        return const ReportSubmitResult(
          success: false,
          errorMessage:
              'Sesi pengguna tidak ditemukan. Silakan masuk ulang sebelum mengirim laporan.',
        );
      }
      try {
        await repo.createReport(newReport).timeout(const Duration(seconds: 15));
        if (!_reports.any((r) => r.id == newReport.id)) {
          _reports.insert(0, newReport);
        }
        _notifyReportSubmitted(newReport);
        _currentDraft = null;
        unawaited(_localPrefs.saveReportDraft(null));
        notifyListeners();
        return ReportSubmitResult(
          success: true,
          syncedToFirestore: true,
          report: newReport,
        );
      } on FirebaseException catch (e) {
        debugPrint('submitReportAsync FirebaseException: ${e.code} ${e.message}');
        return ReportSubmitResult(
          success: false,
          errorMessage: _mapFirestoreSubmitError(e),
        );
      } on TimeoutException {
        return const ReportSubmitResult(
          success: false,
          errorMessage:
              'Waktu koneksi habis. Periksa koneksi internet lalu coba lagi.',
        );
      } catch (e) {
        debugPrint('submitReportAsync error: $e');
        return const ReportSubmitResult(
          success: false,
          errorMessage: 'Gagal mengirim laporan. Silakan coba lagi.',
        );
      }
    }

    _reports.insert(0, newReport);
    _notifyReportSubmitted(newReport);
    _currentDraft = null;
    unawaited(_localPrefs.saveReportDraft(null));
    notifyListeners();
    return ReportSubmitResult(
      success: true,
      syncedToFirestore: false,
      report: newReport,
    );
  }

  /// Author self-edit on an unassigned report still in [ReportStatus.reported].
  Future<ReportSubmitResult> updateOwnReportAsync({
    required String reportId,
    required String title,
    required String description,
    required String category,
    required String address,
    double? latitude,
    double? longitude,
    required int severity,
  }) async {
    if (_isGuest || (_useFirebase && !_firebaseSession)) {
      return const ReportSubmitResult(
        success: false,
        errorMessage: 'Mode Tamu tidak dapat mengedit laporan.',
      );
    }
    final index = _reports.indexWhere((r) => r.id == reportId);
    if (index == -1) {
      return const ReportSubmitResult(
        success: false,
        errorMessage: 'Laporan tidak ditemukan.',
      );
    }
    final existing = _reports[index];
    if (!existing.isMine ||
        existing.isDeleted ||
        existing.status != ReportStatus.reported ||
        existing.assignment != null) {
      return const ReportSubmitResult(
        success: false,
        errorMessage:
            'Hanya laporan milik Anda yang masih berstatus Dilaporkan dan belum ditugaskan yang dapat diedit.',
      );
    }

    final cleanTitle = title.trim();
    final cleanDescription = description.trim();
    final cleanAddress = address.trim();
    final cleanCategory = category.trim();
    if (cleanTitle.length < 5 || cleanTitle.length > 120) {
      return const ReportSubmitResult(
        success: false,
        errorMessage: 'Judul laporan harus 5 hingga 120 karakter.',
      );
    }
    if (cleanDescription.length < 10 || cleanDescription.length > 2000) {
      return const ReportSubmitResult(
        success: false,
        errorMessage: 'Deskripsi laporan minimal 10 karakter.',
      );
    }
    if (cleanAddress.length < 3 || cleanAddress.length > 300) {
      return const ReportSubmitResult(
        success: false,
        errorMessage: 'Alamat atau lokasi minimal 3 karakter.',
      );
    }
    if (cleanCategory.isEmpty) {
      return const ReportSubmitResult(
        success: false,
        errorMessage: 'Kategori masalah harus dipilih.',
      );
    }

    final nextLat = (latitude ?? existing.latitude).clamp(-90.0, 90.0);
    final nextLng = (longitude ?? existing.longitude).clamp(-180.0, 180.0);
    final nextSeverity = severity.clamp(1, 5);
    final now = DateTime.now();

    final repo = _repository;
    final useLiveFirestore = _firebaseSession && repo != null && !_isOffline;
    if (useLiveFirestore) {
      try {
        await repo
            .updateReportByAuthor(
              reportId: reportId,
              title: cleanTitle,
              description: cleanDescription,
              category: cleanCategory,
              address: cleanAddress,
              latitude: nextLat,
              longitude: nextLng,
              severity: nextSeverity,
            )
            .timeout(const Duration(seconds: 15));
      } on FirebaseException catch (e) {
        debugPrint('updateOwnReportAsync FirebaseException: ${e.code} ${e.message}');
        return ReportSubmitResult(
          success: false,
          errorMessage: _mapFirestoreSubmitError(e),
        );
      } on TimeoutException {
        return const ReportSubmitResult(
          success: false,
          errorMessage:
              'Waktu koneksi habis. Periksa koneksi internet lalu coba lagi.',
        );
      } catch (e) {
        debugPrint('updateOwnReportAsync error: $e');
        return const ReportSubmitResult(
          success: false,
          errorMessage: 'Gagal menyimpan perubahan laporan. Silakan coba lagi.',
        );
      }
    }

    final updated = existing.copyWith(
      title: cleanTitle,
      description: cleanDescription,
      category: cleanCategory,
      address: cleanAddress,
      latitude: nextLat,
      longitude: nextLng,
      severity: nextSeverity,
      updatedAt: now,
    );
    _reports[index] = updated;
    final pendingIndex = _pendingSyncReports.indexWhere((r) => r.id == reportId);
    if (pendingIndex != -1) {
      _pendingSyncReports[pendingIndex] = updated;
    }
    notifyListeners();
    return ReportSubmitResult(
      success: true,
      syncedToFirestore: useLiveFirestore,
      report: updated,
    );
  }

  static String _mapFirestoreSubmitError(FirebaseException e) {
    return switch (e.code) {
      'permission-denied' =>
        'Izin ditolak. Pastikan akun Anda aktif dan semua data laporan sudah valid.',
      'unauthenticated' =>
        'Sesi masuk Anda berakhir. Silakan masuk kembali untuk mengirim laporan.',
      'unavailable' =>
        'Layanan sedang tidak terjangkau. Periksa koneksi internet Anda.',
      'deadline-exceeded' =>
        'Waktu koneksi habis. Silakan coba kirim ulang.',
      'invalid-argument' =>
        'Data laporan tidak sesuai format. Periksa kembali foto atau isi laporan Anda.',
      _ => 'Gagal menyimpan laporan. Silakan coba lagi.',
    };
  }

  void addReport({
    required String title,
    required String description,
    required String category,
    required String address,
    required double latitude,
    required double longitude,
    required String photoPath,
    required bool isAnonymous,
    required int severity,
  }) {
    unawaited(
      submitReportAsync(
        title: title,
        description: description,
        category: category,
        address: address,
        latitude: latitude,
        longitude: longitude,
        photoPath: photoPath,
        isAnonymous: isAnonymous,
        severity: severity,
      ),
    );
  }

  void toggleUpvote(String reportId) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return;
    final index = _reports.indexWhere((report) => report.id == reportId);
    if (index == -1) return;

    final report = _reports[index];
    if (report.isMine) return;
    final wasUpvoted = report.isUpvoted;
    if (wasUpvoted) {
      _upvotedReportIds.remove(reportId);
    } else {
      _upvotedReportIds.add(reportId);
    }
    _checkedUpvoteReportIds.add(reportId);
    _reports[index] = report.copyWith(
      votes: report.votes + (wasUpvoted ? -1 : 1),
      isUpvoted: !wasUpvoted,
    );
    notifyListeners();

    if (_firebaseSession && _repository != null && _activeUserId.isNotEmpty) {
      unawaited(
        _repository
            .toggleUpvote(
              reportId: reportId,
              userId: _activeUserId,
              currentlyUpvoted: wasUpvoted,
            )
            .catchError((Object e) {
              debugPrint('toggleUpvote sync error: $e');
            }),
      );
    }
  }

  void addComment(String reportId, String message) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return;
    final index = _reports.indexWhere((report) => report.id == reportId);
    if (index == -1) return;

    final report = _reports[index];
    final authorShort = _activeUserName.split(' ').first;
    final comment = ReportComment(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      authorId: _activeUserId,
      author: authorShort,
      message: message,
      createdAt: DateTime.now(),
    );
    final nextComments = [...report.comments, comment];
    _commentsByReport[reportId] = nextComments;
    _reports[index] = report.copyWith(
      comments: nextComments,
      commentsCount: report.effectiveCommentsCount + 1,
    );
    if (report.authorId.isNotEmpty && report.authorId != _activeUserId) {
      _pushNotification(
        title: 'Komentar Baru',
        body: '$authorShort mengomentari laporan "${report.title}"',
        iconType: 'comment',
        reportId: report.id,
        targetRoles: const {UserRole.warga},
        targetUserIds: {report.authorId},
      );
    }
    notifyListeners();

    if (_firebaseSession && _repository != null && _activeUserId.isNotEmpty) {
      unawaited(
        _repository
            .addComment(
              reportId: reportId,
              authorId: _activeUserId,
              authorName: authorShort,
              message: message,
            )
            .catchError((Object e) {
              debugPrint('addComment sync error: $e');
            }),
      );
    }
  }

  void removeReport(String reportId) {
    if (_isGuest || (_useFirebase && !_firebaseSession)) return;
    _reports.removeWhere((report) => report.id == reportId && report.isMine);
    _pendingSyncReports.removeWhere((report) => report.id == reportId);
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      unawaited(
        _repository.deleteReport(reportId).catchError((Object e) {
          debugPrint('removeReport sync error: $e');
        }),
      );
    }
  }

  // AI Analysis simulation (1-click Gemini Multimodal photo analysis)
  Map<String, dynamic> analyzePhotoWithAi(String categoryHint) {
    return switch (categoryHint) {
      'Jalan' => {
        'category': 'Jalan',
        'severity': 4,
        'title': 'Kerusakan Aspal Jalan Berlubang',
        'description':
            'Terlihat lubang jalan berdiameter ±40 cm dengan kedalaman 8 cm pada permukaan jalan utama. Berpotensi membahayakan pengendara roda dua.',
        'aiSummary':
            'Lubang jalan signifikan di jalur utama yang berisiko membahayakan lalu lintas.',
      },
      'Sampah' => {
        'category': 'Sampah',
        'severity': 3,
        'title': 'Tumpukan Sampah di Pinggir Jalan',
        'description':
            'Penyertaan sampah organik dan limbah rumah tangga meluap di sekitar kontainer. Menimbulkan bau tidak sedap.',
        'aiSummary':
            'Tumpukan sampah meluap di area publik yang membutuhkan pengangkutan segera.',
      },
      'Banjir & Drainase' => {
        'category': 'Banjir & Drainase',
        'severity': 4,
        'title': 'Sumbatan Gorong-gorong dan Genangan Air',
        'description':
            'Saluran drainase tertutup sampah plastik sehingga aliran air tersumbat dan meluap ke badan jalan saat hujan.',
        'aiSummary':
            'Genangan air akibat saluran drainase tersumbat sampah plastik.',
      },
      'Lampu Jalan' => {
          'category': 'Lampu Jalan',
          'severity': 3,
          'title': 'Lampu Penerangan Jalan Padam',
          'description':
              'Fasilitas penerangan jalan umum (PJU) padam pada malam hari. Kondisi lokasi gelap dan minim visibilitas.',
          'aiSummary': 'Fasilitas PJU mati yang membuat area jalan gelap.',
        },
      'Pohon Tumbang' => {
          'category': 'Pohon Tumbang',
          'severity': 5,
          'title': 'Dahan Pohon Rimbun Membahayakan Jalan',
          'description':
              'Dahan pohon besar tampak miring dan retak mengarah ke jalur kendaraan. Perlu pemangkasan darurat.',
          'aiSummary': 'Dahan pohon retak dan miring yang berisiko tumbang ke jalan.',
        },
      _ => {
        'category': categoryHint,
        'severity': 3,
        'title': 'Kerusakan Fasilitas Publik Kota',
        'description':
            'Kerusakan fasilitas umum memerlukan pemeriksaan dan perbaikan oleh unit teknis terkait.',
        'aiSummary': 'Laporan masalah fasilitas kota memerlukan penanganan.',
      },
    };
  }

  static const double defaultCenterLatitude = -6.9147;
  static const double defaultCenterLongitude = 107.6098;

  static const Set<String> _chatStopwords = {
    'yang', 'dan', 'atau', 'dari', 'untuk', 'dalam', 'pada', 'dengan', 'cara',
    'bagaimana', 'apa', 'saja', 'ada', 'apakah', 'bisa', 'saya', 'aku', 'tolong',
    'cari', 'carikan', 'tampilkan', 'lihat', 'cek', 'laporan', 'lapor', 'masalah',
    'kota', 'radius', 'jarak', 'sekitar', 'terdekat', 'dekat', 'terbaru', 'baru',
    'di', 'ke', 'ini', 'itu', 'the', 'and', 'for', 'with', 'near',
    'within', 'range', 'report', 'reports', 'show', 'find', 'new', 'newest',
    'latest', 'meter', 'kilometer', 'km', 'm', 'semua', 'area', 'wilayah',
  };

  GeminiChatService? _resolveGeminiChatService() {
    if (_injectedGeminiChatService != null) {
      return _injectedGeminiChatService;
    }
    if (!EnvConfig.isGeminiConfigured) {
      return null;
    }
    return _ownedGeminiChatService ??= GeminiChatService();
  }

  // AI Assistant Chat methods
  Future<void> sendChatMessage(
    String prompt, {
    String? keyword,
    double? rangeMeters,
    double? centerLat,
    double? centerLng,
  }) async {
    if (_disposed || _isChatLoading) return;

    final trimmedPrompt = prompt.trim();
    final trimmedKeyword = keyword?.trim();
    final hasKeyword = trimmedKeyword != null && trimmedKeyword.isNotEmpty;
    if (trimmedPrompt.isEmpty && !hasKeyword) {
      return;
    }

    final displayPrompt = trimmedPrompt.isNotEmpty
        ? trimmedPrompt
        : 'Cari laporan "$trimmedKeyword"'
              '${rangeMeters != null ? ' dalam radius ${_formatDistance(rangeMeters)}' : ''}';

    final now = DateTime.now();
    final userMsg = ChatMessage(
      id: now.microsecondsSinceEpoch.toString(),
      text: displayPrompt,
      isUser: true,
      timestamp: now,
    );

    final guardrailReply = trimmedPrompt.isNotEmpty
        ? KotaKuChatPrompt.validateUserInput(displayPrompt)
        : null;
    if (guardrailReply != null) {
      _chatNotice = null;
      _chatHistory.add(userMsg);
      _chatHistory.add(
        ChatMessage(
          id: (DateTime.now().microsecondsSinceEpoch + 1).toString(),
          text: guardrailReply,
          isUser: false,
          timestamp: DateTime.now(),
        ),
      );
      notifyListeners();
      return;
    }

    _chatHistory.add(userMsg);

    final searchResult = searchReportsForPrompt(
      displayPrompt,
      keyword: trimmedKeyword,
      rangeMeters: rangeMeters,
      centerLat: centerLat,
      centerLng: centerLng,
    );

    final effectiveService = _resolveGeminiChatService();
    final canCallRemote =
        !_isOffline &&
        effectiveService != null &&
        effectiveService.isConfigured;

    if (!canCallRemote) {
      _chatNotice = (_isOffline && (effectiveService?.isConfigured ?? false))
          ? 'Koneksi terganggu, menampilkan panduan cepat lokal.'
          : null;
      _chatHistory.add(
        _buildLocalAssistantMessage(
          displayPrompt: displayPrompt,
          searchResult: searchResult,
        ),
      );
      notifyListeners();
      return;
    }

    final generation = _chatSessionGeneration;
    _isChatLoading = true;
    _chatNotice = null;
    notifyListeners();

    try {
      final includeRelatedReports =
          !searchResult.isFallbackNewest || hasKeyword || rangeMeters != null;
      final remoteReports =
          includeRelatedReports ? searchResult.reports : const <CityReport>[];
      final remoteDistances = includeRelatedReports
          ? searchResult.distancesMeters
          : const <String, double>{};
      final remoteIsFallbackNewest =
          includeRelatedReports && searchResult.isFallbackNewest;
      final activeKeyword = hasKeyword
          ? trimmedKeyword
          : (searchResult.pickedKeywords.isNotEmpty
              ? searchResult.pickedKeywords.join(', ')
              : null);
      final reply = await effectiveService.sendMessage(
        userPrompt: displayPrompt,
        relatedReports: remoteReports,
        reportDistancesMeters: remoteDistances,
        activeUserName: _activeUserName,
        previousInteractionId: _lastChatInteractionId,
        activeKeyword: activeKeyword,
        rangeMeters: searchResult.rangeMeters,
        usedOutOfRangeFallback: searchResult.usedOutOfRangeFallback,
        isFallbackNewest: remoteIsFallbackNewest,
      );

      if (_disposed || generation != _chatSessionGeneration) {
        return;
      }

      if (reply.isSuccess) {
        final sanitized = KotaKuChatPrompt.sanitizeReply(reply.text).trim();
        if (sanitized.isNotEmpty) {
          _lastChatInteractionId = reply.interactionId;
          _chatHistory.add(
            ChatMessage(
              id: (DateTime.now().microsecondsSinceEpoch + 1).toString(),
              text: sanitized,
              isUser: false,
              timestamp: DateTime.now(),
              relatedReportIds: remoteReports.map((r) => r.id).toList(),
              reportDistancesMeters: remoteDistances,
            ),
          );
          return;
        }
        _chatNotice = _chatFallbackNoticeFor(
          GeminiChatErrorType.invalidResponse,
        );
        _chatHistory.add(
          _buildLocalAssistantMessage(
            displayPrompt: displayPrompt,
            searchResult: searchResult,
          ),
        );
        return;
      }

      _chatNotice = _chatFallbackNoticeFor(reply.errorType);
      _chatHistory.add(
        _buildLocalAssistantMessage(
          displayPrompt: displayPrompt,
          searchResult: searchResult,
        ),
      );
    } catch (_) {
      if (_disposed || generation != _chatSessionGeneration) {
        return;
      }
      _chatNotice = _chatFallbackNoticeFor(GeminiChatErrorType.unknown);
      _chatHistory.add(
        _buildLocalAssistantMessage(
          displayPrompt: displayPrompt,
          searchResult: searchResult,
        ),
      );
    } finally {
      if (!_disposed && generation == _chatSessionGeneration) {
        _isChatLoading = false;
        notifyListeners();
      }
    }
  }

  ChatMessage _buildLocalAssistantMessage({
    required String displayPrompt,
    required ReportSearchMatch searchResult,
  }) {
    var aiReplyText = _generateAiResponse(
      displayPrompt,
      pickedKeywords: searchResult.pickedKeywords,
      pickedLocations: searchResult.pickedLocations,
      rangeMeters: searchResult.rangeMeters,
      matchedCount: searchResult.reports.length,
      hasMatches: searchResult.reports.isNotEmpty,
      isQuestion: searchResult.isQuestion,
      isFallbackNewest: searchResult.isFallbackNewest,
      usedOutOfRangeFallback: searchResult.usedOutOfRangeFallback,
    );

    if (searchResult.reports.isNotEmpty) {
      final summaryParts = <String>[
        if (searchResult.pickedKeywords.isNotEmpty)
          searchResult.pickedKeywords.join(', '),
        if (searchResult.pickedLocations.isNotEmpty)
          'area ${searchResult.pickedLocations.join(', ')}',
      ];
      final kwLabel = summaryParts.isNotEmpty
          ? summaryParts.join(' • ')
          : 'semua topik';
      final rangeLabel = searchResult.rangeMeters != null
          ? ' dalam radius ${_formatDistance(searchResult.rangeMeters!)}'
          : '';

      if (searchResult.usedOutOfRangeFallback) {
        aiReplyText +=
            '\n\n**Laporan terbaru yang cocok di luar radius ($kwLabel):**';
      } else if (searchResult.isFallbackNewest) {
        aiReplyText += '\n\n**Laporan terbaru saat ini:**';
      } else {
        aiReplyText += '\n\n**Laporan Terkait ($kwLabel$rangeLabel):**';
      }

      for (final r in searchResult.reports) {
        final dist = searchResult.distancesMeters[r.id];
        final distText = dist != null ? ' • ${_formatDistance(dist)}' : '';
        aiReplyText +=
            '\n• **${r.title}** (${r.status.label}$distText) — ${r.address}';
      }
    }

    return ChatMessage(
      id: (DateTime.now().microsecondsSinceEpoch + 1).toString(),
      text: aiReplyText,
      isUser: false,
      timestamp: DateTime.now(),
      relatedReportIds: searchResult.reports.map((r) => r.id).toList(),
      reportDistancesMeters: searchResult.distancesMeters,
    );
  }

  String _chatFallbackNoticeFor(GeminiChatErrorType? errorType) {
    return switch (errorType) {
      GeminiChatErrorType.rateLimited =>
        'Layanan asisten sedang padat, menampilkan panduan cepat lokal.',
      GeminiChatErrorType.offline ||
      GeminiChatErrorType.network ||
      GeminiChatErrorType.timeout =>
        'Koneksi terganggu, menampilkan panduan cepat lokal.',
      _ =>
        'Layanan asisten sedang tidak tersedia, menampilkan panduan cepat lokal.',
    };
  }

  void clearChatHistory() {
    final hadState =
        _chatHistory.isNotEmpty ||
        _lastChatInteractionId != null ||
        _chatNotice != null ||
        _isChatLoading;
    _chatSessionGeneration++;
    _chatHistory.clear();
    _lastChatInteractionId = null;
    _chatNotice = null;
    _isChatLoading = false;
    if (hadState) {
      notifyListeners();
    }
  }

  String _formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    final km = meters / 1000;
    return km == km.roundToDouble()
        ? '${km.toInt()} km'
        : '${km.toStringAsFixed(1)} km';
  }

  double? _extractRangeMetersFromPrompt(String p) {
    final regex = RegExp(r'(\d+(?:[.,]\d+)?)\s*(km|kilometer|m|meter)\b');
    final match = regex.firstMatch(p);
    if (match != null) {
      final rawNum = match.group(1)!.replaceAll(',', '.');
      final value = double.tryParse(rawNum);
      final unit = match.group(2)!;
      if (value != null && value > 0) {
        if (unit == 'km' || unit == 'kilometer') {
          return value * 1000;
        }
        return value;
      }
    }
    if (p.contains('terdekat') || p.contains('sekitar') || p.contains('dekat')) {
      return 1000;
    }
    return null;
  }

  List<String> _extractLocationKeywords(String prompt) {
    final p = prompt.toLowerCase();
    final found = <String>{};

    // 1. Extract phrase after Indonesian/English location prepositions
    final locRegex = RegExp(
      r'\b(?:di|daerah|kota|area|wilayah|kecamatan|kelurahan|dekat|sekitar|in|near)\s+([a-z0-9.\-\s]{2,32})',
    );
    const stopAfterLoc = {
      'yang', 'apakah', 'ada', 'dalam', 'radius', 'jarak', 'terbaru', 'baru',
      'berapa', 'bagaimana', 'gimana', 'kenapa', 'mengapa', 'dan', 'atau',
      'dengan', 'untuk', 'saat', 'ini', 'itu', 'tidak', 'gak', 'nggak',
      'sekitar', 'dekat', 'saja', 'tolong', 'cari', 'carikan', 'laporan',
    };

    for (final match in locRegex.allMatches(p)) {
      final raw = match.group(1)!.trim();
      final words = raw
          .replaceAll(RegExp(r'[?!,;:]'), ' ')
          .trim()
          .split(RegExp(r'\s+'));
      final kept = <String>[];
      for (final w in words) {
        if (stopAfterLoc.contains(w) ||
            RegExp(r'^\d+(?:[.,]\d+)?(?:km|m|meter|kilometer)?$').hasMatch(w)) {
          break;
        }
        kept.add(w);
        if (kept.length >= 3) break;
      }
      final phrase = kept.join(' ').trim();
      if (phrase.length >= 2 &&
          phrase != 'mana' &&
          phrase != 'sini' &&
          phrase != 'situ' &&
          phrase != 'kota') {
        found.add(phrase);
      }
    }

    // 2. Also detect known city/street/place tokens present in current reports
    for (final report in _reports) {
      if (report.isDeleted) continue;
      final addrParts = report.address
          .toLowerCase()
          .split(RegExp(r'[,]+'))
          .map((s) => s.trim())
          .where((s) => s.length >= 3);
      for (final part in addrParts) {
        if (p.contains(part)) {
          found.add(part);
        } else {
          // Check individual meaningful words of the address (e.g. "braga", "merdeka", "sukajadi")
          for (final token in part.split(RegExp(r'\s+'))) {
            final clean = token.replaceAll('.', '');
            if (clean.length >= 4 &&
                clean != 'jalan' &&
                clean != 'taman' &&
                clean != 'halte' &&
                RegExp('\\b${RegExp.escape(clean)}\\b').hasMatch(p)) {
              found.add(clean);
            }
          }
        }
      }
    }

    return found.toList();
  }

  bool _isQuestionSentence(String prompt) {
    final trimmed = prompt.trim();
    if (trimmed.endsWith('?')) return true;
    final p = trimmed.toLowerCase();
    return RegExp(
      r'\b(apakah|apa|adakah|bagaimana|gimana|kenapa|mengapa|kapan|dimana|di mana|siapa|berapa|bisakah|bolehkah|mana|how|what|where|when|why|is there|are there)\b',
    ).hasMatch(p);
  }

  bool _isAskingHandlingSteps(String prompt) {
    final p = prompt.toLowerCase();
    return RegExp(
      r'\b(cara|bagaimana|gimana|langkah|panduan|tutorial|prosedur|syarat|alur|how to)\b',
    ).hasMatch(p);
  }

  List<String> _extractKeywords(
    String prompt, {
    String? explicitKeyword,
    List<String> excludeLocations = const [],
  }) {
    if (explicitKeyword != null && explicitKeyword.trim().isNotEmpty) {
      return [explicitKeyword.trim().toLowerCase()];
    }

    var cleaned = prompt
        .toLowerCase()
        .replaceAll(RegExp(r'\d+(?:[.,]\d+)?\s*(km|kilometer|m|meter)\b'), ' ')
        .replaceAll(RegExp(r'[^\w\s]'), ' ');

    final locTokens = excludeLocations
        .expand((loc) => loc.toLowerCase().split(RegExp(r'[\s.]+')))
        .where((t) => t.isNotEmpty)
        .toSet();

    final tokens = cleaned
        .split(RegExp(r'\s+'))
        .where((w) =>
            w.length >= 2 &&
            !_chatStopwords.contains(w) &&
            !locTokens.contains(w) &&
            double.tryParse(w) == null)
        .toSet()
        .toList();

    return tokens;
  }

  String? _inferCategoryFromText(String text) {
    final p = text.toLowerCase();
    if (p.contains('jalan') ||
        p.contains('lubang') ||
        p.contains('berlubang') ||
        p.contains('aspal') ||
        p.contains('trotoar')) {
      return 'Jalan';
    }
    if (p.contains('sampah') ||
        p.contains('tps') ||
        p.contains('limbah') ||
        p.contains('bau') ||
        p.contains('tumpukan')) {
      return 'Sampah';
    }
    if (p.contains('banjir') ||
        p.contains('drainase') ||
        p.contains('selokan') ||
        p.contains('gorong') ||
        p.contains('genangan') ||
        p.contains('saluran')) {
      return 'Banjir & Drainase';
    }
    if (p.contains('lampu') ||
        p.contains('pju') ||
        p.contains('mati') ||
        p.contains('gelap') ||
        p.contains('penerangan')) {
      return 'Lampu Jalan';
    }
    if (p.contains('fasilitas') ||
        p.contains('halte') ||
        p.contains('taman') ||
        p.contains('bangku') ||
        p.contains('trotoar')) {
      return 'Fasilitas Umum';
    }
    if (p.contains('pohon') || p.contains('tumbang') || p.contains('dahan')) {
      return 'Pohon Tumbang';
    }
    return null;
  }

  /// Extracts active matching reports from prompt keywords, category, and range,
  /// sorted newest-first, and ensures at least the newest report is shown when
  /// searching or when no in-range match is found.
  List<CityReport> findMatchingReportsForPrompt(
    String prompt, {
    String? keyword,
    double? rangeMeters,
    double? centerLat,
    double? centerLng,
  }) {
    return searchReportsForPrompt(
      prompt,
      keyword: keyword,
      rangeMeters: rangeMeters,
      centerLat: centerLat,
      centerLng: centerLng,
    ).reports;
  }

  ReportSearchMatch searchReportsForPrompt(
    String prompt, {
    String? keyword,
    double? rangeMeters,
    double? centerLat,
    double? centerLng,
  }) {
    final p = prompt.toLowerCase().trim();
    final isQuestion = _isQuestionSentence(prompt);
    final effectiveRange = rangeMeters ?? _extractRangeMetersFromPrompt(p);
    final pickedLocations = _extractLocationKeywords(p);
    final pickedKeywords = _extractKeywords(
      p,
      explicitKeyword: keyword,
      excludeLocations: pickedLocations,
    );

    final origin = LatLng(
      centerLat ?? defaultCenterLatitude,
      centerLng ?? defaultCenterLongitude,
    );
    const distanceCalc = Distance();
    final distances = <String, double>{};
    for (final report in _reports) {
      distances[report.id] = distanceCalc.as(
        LengthUnit.Meter,
        origin,
        LatLng(report.latitude, report.longitude),
      );
    }

    final allSortedByNewest = _reports.where((r) => !r.isDeleted).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (p.isEmpty &&
        pickedKeywords.isEmpty &&
        pickedLocations.isEmpty &&
        effectiveRange == null) {
      return ReportSearchMatch(
        reports: const [],
        pickedKeywords: const [],
        pickedLocations: const [],
        rangeMeters: null,
        distancesMeters: distances,
        isFallbackNewest: false,
        usedOutOfRangeFallback: false,
        isQuestion: isQuestion,
      );
    }

    final keywordQueryText = pickedKeywords.isNotEmpty
        ? pickedKeywords.join(' ')
        : p;
    final targetCategory = _inferCategoryFromText(keywordQueryText);

    bool matchesLocation(CityReport report) {
      if (pickedLocations.isEmpty) return true;
      final addrLower = report.address.toLowerCase();
      final titleLower = report.title.toLowerCase();
      final descLower = report.description.toLowerCase();
      for (final loc in pickedLocations) {
        if (addrLower.contains(loc) ||
            titleLower.contains(loc) ||
            descLower.contains(loc)) {
          return true;
        }
      }
      return false;
    }

    bool matchesKeywordOrCategory(CityReport report) {
      if (pickedKeywords.isEmpty && targetCategory == null) {
        return true;
      }
      if (targetCategory != null && report.category == targetCategory) {
        return true;
      }
      final titleLower = report.title.toLowerCase();
      final descLower = report.description.toLowerCase();
      final addrLower = report.address.toLowerCase();
      final catLower = report.category.toLowerCase();
      for (final word in pickedKeywords) {
        if (titleLower.contains(word) ||
            descLower.contains(word) ||
            addrLower.contains(word) ||
            catLower.contains(word) ||
            report.comments.any((c) => c.message.toLowerCase().contains(word))) {
          return true;
        }
      }
      return false;
    }

    // Prefer reports matching BOTH keyword/category AND location; if none, relax to either
    final bothMatches = allSortedByNewest
        .where((r) => matchesKeywordOrCategory(r) && matchesLocation(r))
        .toList();
    final keywordMatches = bothMatches.isNotEmpty
        ? bothMatches
        : allSortedByNewest
            .where((r) =>
                (pickedKeywords.isNotEmpty && matchesKeywordOrCategory(r)) ||
                (pickedLocations.isNotEmpty && matchesLocation(r)))
            .toList();

    final inRangeMatches = effectiveRange == null
        ? keywordMatches
        : keywordMatches
            .where((r) => (distances[r.id] ?? double.infinity) <= effectiveRange)
            .toList();

    if (inRangeMatches.isNotEmpty) {
      return ReportSearchMatch(
        reports: inRangeMatches.take(3).toList(),
        pickedKeywords: pickedKeywords,
        pickedLocations: pickedLocations,
        rangeMeters: effectiveRange,
        distancesMeters: distances,
        isFallbackNewest: false,
        usedOutOfRangeFallback: false,
        isQuestion: isQuestion,
      );
    }

    // Fallback 1: keyword/location matched outside range -> at least show the newest matching one
    if (keywordMatches.isNotEmpty && effectiveRange != null) {
      return ReportSearchMatch(
        reports: keywordMatches.take(1).toList(),
        pickedKeywords: pickedKeywords,
        pickedLocations: pickedLocations,
        rangeMeters: effectiveRange,
        distancesMeters: distances,
        isFallbackNewest: false,
        usedOutOfRangeFallback: true,
        isQuestion: isQuestion,
      );
    }

    // Fallback 2: no keyword/location match at all -> at least show the newest report overall
    final isExplicitReportSearch =
        (keyword != null && keyword.trim().isNotEmpty) ||
        effectiveRange != null ||
        pickedLocations.isNotEmpty ||
        p.contains('laporan') ||
        p.contains('cari') ||
        p.contains('terbaru') ||
        p.contains('baru') ||
        p.contains('kasus') ||
        p.contains('report') ||
        pickedKeywords.isNotEmpty;

    if (isExplicitReportSearch && allSortedByNewest.isNotEmpty) {
      return ReportSearchMatch(
        reports: allSortedByNewest.take(1).toList(),
        pickedKeywords: pickedKeywords,
        pickedLocations: pickedLocations,
        rangeMeters: effectiveRange,
        distancesMeters: distances,
        isFallbackNewest: true,
        usedOutOfRangeFallback: false,
        isQuestion: isQuestion,
      );
    }

    return ReportSearchMatch(
      reports: const [],
      pickedKeywords: pickedKeywords,
      pickedLocations: pickedLocations,
      rangeMeters: effectiveRange,
      distancesMeters: distances,
      isFallbackNewest: false,
      usedOutOfRangeFallback: false,
      isQuestion: isQuestion,
    );
  }

  /// Context-aware AI Response Generator analyzing specific words/sentences from user input.
  String _generateAiResponse(
    String prompt, {
    List<String> pickedKeywords = const [],
    List<String> pickedLocations = const [],
    double? rangeMeters,
    int matchedCount = 0,
    bool hasMatches = false,
    bool isQuestion = false,
    bool isFallbackNewest = false,
    bool usedOutOfRangeFallback = false,
  }) {
    final p = prompt.toLowerCase().trim();
    final askingSteps = _isAskingHandlingSteps(p);

    // 1. Salam / Sapaan
    if (p.contains('halo') ||
        p.contains('hai') ||
        p.contains('pagi') ||
        p.contains('siang') ||
        p.contains('sore') ||
        p.contains('malam') ||
        p.contains('assalamu') ||
        p.contains('permisi')) {
      return 'Halo ${_activeUserName.split(' ').first}! Saya Asisten Kota AI. '
          'Ada yang bisa saya bantu terkait pelaporan masalah kota, cek status penanganan, atau panduan penggunaan aplikasi KotaKu Lapor hari ini?';
    }

    // 2. Jalan / Lubang / Aspal / Trotoar (hanya jika meminta langkah/cara)
    if (askingSteps &&
        (p.contains('jalan') ||
            p.contains('lubang') ||
            p.contains('berlubang') ||
            p.contains('aspal') ||
            p.contains('trotoar') ||
            p.contains('marka') ||
            p.contains('paving'))) {
      return 'Untuk melaporkan kerusakan **Jalan atau Trotoar**:\n\n'
          '1. Ketuk tombol **Lapor** (ikon pengeras suara di tengah navigasi bawah).\n'
          '2. Foto lokasi jalan berlubang atau trotoar rusak dari jarak ideal.\n'
          '3. Gunakan tombol **"Bantu Isi Draf"** jika ingin menyusun draf judul dan deskripsi awal secara cepat.\n'
          '4. Tentukan titik lokasi pada mini map.\n'
          '5. Pilih kategori **Jalan** dan tekan **Kirim Laporan**.\n\n'
          'Operator akan memeriksa dan meneruskan penugasan penambalan jalan ke Petugas Dinas Bina Marga.';
    }

    // 3. Sampah / TPS / Tumpukan / Bau (hanya jika meminta langkah/cara)
    if (askingSteps &&
        (p.contains('sampah') ||
            p.contains('tps') ||
            p.contains('tumpukan') ||
            p.contains('bau') ||
            p.contains('limbah') ||
            p.contains('plastik') ||
            p.contains('kontainer'))) {
      return 'Untuk masalah **Sampah atau Kebersihan Kota**:\n\n'
          '• Pilih kategori **Sampah** pada form laporan.\n'
          '• Sertakan foto tumpukan sampah atau kontainer TPS yang meluap.\n'
          '• Tentukan tingkat keparahan (1–5) sesuai dampak lingkungan atau bau.\n'
          '• Laporan akan langsung masuk ke radar Operator untuk dijadwalkan pengangkutan oleh tim Dinas Lingkungan Hidup.';
    }

    // 4. Banjir / Drainase / Selokan / Gorong-gorong / Genangan (hanya jika meminta langkah/cara)
    if (askingSteps &&
        (p.contains('banjir') ||
            p.contains('drainase') ||
            p.contains('selokan') ||
            p.contains('gorong') ||
            p.contains('genangan') ||
            p.contains('luapan') ||
            p.contains('air'))) {
      return 'Untuk penanganan **Banjir & Drainase tersumbat**:\n\n'
          '1. Foto mulut gorong-gorong atau genangan air di lokasi.\n'
          '2. Pilih kategori **Banjir & Drainase**.\n'
          '3. Jika genangan cukup dalam dan mengganggu lalu lintas, atur tingkat keparahan ke **4 atau 5**.\n'
          '4. Aplikasi akan otomatis memeriksa apakah ada laporan serupa dalam radius 100m untuk menghindari pendaftaran ganda.\n\n'
          'Tim evakuasi/pembersihan drainase akan segera ditugaskan oleh Operator.';
    }

    // 5. Lampu Jalan / PJU / Mati / Gelap (hanya jika meminta langkah/cara)
    if (askingSteps &&
        (p.contains('lampu') ||
            p.contains('pju') ||
            p.contains('mati') ||
            p.contains('gelap') ||
            p.contains('penerangan') ||
            p.contains('tiang'))) {
      return 'Untuk melaporkan **Lampu Jalan (PJU) Mati**:\n\n'
          '1. Foto tiang/lampu penerangan yang padam.\n'
          '2. Tentukan titik lokasi presisi menggunakan GPS & Kompas.\n'
          '3. Pilih kategori **Lampu Jalan**.\n'
          '4. Setelah dikirim, Operator akan menugaskan petugas teknis PJU untuk pengecekan panel listrik & perbaikan lampu.';
    }

    // 6. Pohon Tumbang / Dahan Rimbun (hanya jika meminta langkah/cara)
    if (askingSteps &&
        (p.contains('pohon') ||
            p.contains('tumbang') ||
            p.contains('rimbun') ||
            p.contains('dahan') ||
            p.contains('ranting') ||
            p.contains('roboh'))) {
      return 'Untuk kondisi **Pohon Tumbang / Dahan Membahayakan**:\n\n'
          '• Kondisi ini termasuk dalam kategori darurat publik.\n'
          '• Foto posisi dahan/pohon dan arah kemiringannya.\n'
          '• Pilih kategori **Pohon Tumbang** dan atur keparahan ke **5** jika menutupi akses jalan raya.\n'
          '• Admin dan Operator akan memberikan penanganan prioritas tinggi ke tim pertamanan & pemadam kebakaran.';
    }

    // 7. Fasilitas Umum / Halte / Taman / Bangku (hanya jika meminta langkah/cara)
    if (askingSteps &&
        (p.contains('fasilitas') ||
            p.contains('halte') ||
            p.contains('taman') ||
            p.contains('bangku') ||
            p.contains('rambu') ||
            p.contains('publik'))) {
      return 'Untuk kerusakan **Fasilitas Umum** (Halte, Bangku Taman, Rambu Jalan, dll):\n\n'
          '• Foto bagian fasilitas yang rusak atau tidak dapat difungsikan.\n'
          '• Pilih kategori **Fasilitas Umum**.\n'
          '• Jelaskan secara singkat pada deskripsi mengenai dampaknya bagi warga sekitar.';
    }

    // 8. Anonim / Rahasia / Identitas
    if (p.contains('anonim') ||
        p.contains('rahasia') ||
        p.contains('privasi') ||
        p.contains('nama') ||
        p.contains('sembunyi')) {
      return 'Mengenai **Privasi & Laporan Anonim**:\n\n'
          '• Saat membuat laporan, Anda dapat mengaktifkan sakelar **"Kirim sebagai Anonim"**.\n'
          '• Nama Anda akan disembunyikan dan hanya ditampilkan sebagai "Warga Anonim" pada forum publik.';
    }

    // 9. Status Laporan / Alur Penanganan
    if (p.contains('status') ||
        p.contains('alur') ||
        p.contains('diproses') ||
        p.contains('selesai') ||
        p.contains('verifikasi') ||
        p.contains('revisi')) {
      return 'Penjelasan **Status Laporan di KotaKu Lapor**:\n\n'
          '1. **Dilaporkan**: Laporan baru masuk dan tampil di feed/peta publik.\n'
          '2. **Diproses**: Operator telah menerbitkan penugasan resmi kepada Petugas lapangan.\n'
          '3. **Selesai**: Petugas telah menyelesaikan pengerjaan & Operator memverifikasi kelayakan foto bukti lapangan.\n'
          '4. **Tidak Dapat Diselesaikan**: Terjadi kendala terjustifikasi di lapangan (misal galian utilitas berizin).\n'
          '5. **Perlu Revisi**: Operator meminta Petugas memperbaiki/melengkapi foto bukti kerja.';
    }

    // 10. Peran / Aktor (Warga, Operator, Petugas, Admin)
    if (p.contains('peran') ||
        p.contains('aktor') ||
        p.contains('operator') ||
        p.contains('petugas') ||
        p.contains('admin') ||
        p.contains('role')) {
      return 'Aplikasi KotaKu Lapor memiliki **4 Peran Utama**:\n\n'
          '• **Warga**: Mengunggah laporan, berdiskusi, memberikan dukungan (upvote), dan memantau status.\n'
          '• **Operator**: Memantau feed/peta, menugaskan Petugas, memverifikasi foto bukti kerja, & menetapkan status publik.\n'
          '• **Petugas**: Menerima tugas, melaksanakan pengerjaan lapangan, & mengunggah foto bukti penanganan.\n'
          '• **Admin**: Mengelola akun pengguna (ubah peran & nonaktifkan akun), moderasi konten, menyematkan laporan darurat, & statistik kota.';
    }

    // 11. Dukungan / Upvote / Poin / Lencana
    if (p.contains('dukung') ||
        p.contains('upvote') ||
        p.contains('poin') ||
        p.contains('lencana') ||
        p.contains('badge') ||
        p.contains('kontribusi')) {
      return 'Mengenai **Dukungan (Upvote) & Gamifikasi Poin**:\n\n'
          '• Setiap akun warga dapat menekan **Dukung** 1x pada laporan warga lain untuk membantu menaikkan prioritas penanganan.\n'
          '• Laporan dengan dukungan terbanyak dapat diurutkan pada feed forum.\n'
          '• Anda mendapatkan **Poin Kontribusi** untuk setiap laporan terverifikasi dan dapat membuka lencana kontributor (Pelapor Aktif, Penjaga Jalan, Warga Peduli).';
    }

    // 12. Guncang HP / Sensor
    if (p.contains('guncang') ||
        p.contains('shake') ||
        p.contains('sensor') ||
        p.contains('akselerometer')) {
      return 'Untuk membuat laporan dengan cepat:\n\n'
          '• Ketuk tombol **Lapor** di bagian tengah bilah navigasi bawah.\n'
          '• Ambil foto lokasi, pilih titik pada peta, lalu lengkapi detail laporan.';
    }

    // 13. Mode Offline & Sinkronisasi
    if (p.contains('offline') ||
        p.contains('internet') ||
        p.contains('koneksi') ||
        p.contains('sinkron') ||
        p.contains('draft')) {
      return 'Mengenai **Pengiriman saat Koneksi Terganggu**:\n\n'
          '• Draf laporan yang sedang diisi otomatis tersimpan di perangkat.\n'
          '• Jika laporan tertunda karena jaringan, Anda dapat mengirimkannya kembali saat koneksi internet tersedia melalui halaman **Laporanku**.';
    }

    // 14. Berbagi Laporan
    if (p.contains('pdf') ||
        p.contains('ekspor') ||
        p.contains('cetak') ||
        p.contains('whatsapp') ||
        p.contains('bagikan') ||
        p.contains('share')) {
      return 'Mengenai **Berbagi Laporan**:\n\n'
          '• Buka halaman **Detail Laporan** atau tekan ikon bagikan pada kartu laporan.\n'
          '• Ringkasan laporan beserta status dan lokasinya akan disalin sehingga mudah dibagikan ke pesan atau grup warga.';
    }

    // 15. Fitur Bantuan Cerdas
    if (p.contains('ai') ||
        p.contains('gemini') ||
        p.contains('analisis') ||
        p.contains('foto') ||
        p.contains('otomatis')) {
      return 'Fitur **Bantuan Cerdas KotaKu Lapor**:\n\n'
          '1. **Bantu Isi Draf**: Di formulir laporan, tersedia bantuan penyusunan draf judul dan deskripsi awal sesuai kategori masalah.\n'
          '2. **Asisten Kota**: Membantu mencari laporan di sekitar Anda serta menjawab panduan penggunaan aplikasi.';
    }

    // 16. Ucapan Terima Kasih
    if (p.contains('terima kasih') ||
        p.contains('makasih') ||
        p.contains('thanks') ||
        p.contains('mantap') ||
        p.contains('keren') ||
        p.contains('ok') ||
        p.contains('oke')) {
      return 'Sama-sama ${_activeUserName.split(' ').first}! Senang bisa membantu. Jangan ragu untuk bertanya lagi jika membutuhkan panduan seputar layanan kota.';
    }

    // 17. Adaptasi Pertanyaan vs Pernyataan dengan kata kunci topik & daerah/kota
    if (hasMatches ||
        pickedKeywords.isNotEmpty ||
        pickedLocations.isNotEmpty ||
        rangeMeters != null) {
      final topicText = pickedKeywords.isNotEmpty
          ? '**${pickedKeywords.join(', ')}**'
          : 'laporan kota';
      final locationText = pickedLocations.isNotEmpty
          ? ' di area **${pickedLocations.join(', ')}**'
          : '';
      final rangeText = rangeMeters != null
          ? ' dalam radius **${_formatDistance(rangeMeters)}**'
          : '';

      if (isQuestion) {
        if (usedOutOfRangeFallback) {
          return 'Belum ditemukan laporan mengenai $topicText$locationText$rangeText, namun saya menemukan laporan terbaru yang relevan di luar radius tersebut.';
        }
        if (isFallbackNewest) {
          return 'Belum ada laporan yang cocok untuk $topicText$locationText$rangeText. Berikut laporan terbaru yang masuk saat ini.';
        }
        if (hasMatches) {
          return 'Ya, ditemukan **$matchedCount laporan** terkait $topicText$locationText$rangeText (diurutkan dari yang paling baru).';
        }
        return 'Saat ini belum ada laporan yang sesuai untuk $topicText$locationText$rangeText.';
      } else {
        // Pernyataan (statement)
        if (usedOutOfRangeFallback) {
          return 'Terima kasih atas informasinya mengenai $topicText$locationText. Belum ada laporan serupa$rangeText, namun berikut laporan terbaru yang berkaitan.';
        }
        if (isFallbackNewest) {
          return 'Baik, saya catat informasi Anda mengenai $topicText$locationText. Belum ada laporan serupa yang cocok$rangeText — Anda bisa mengetuk tombol **Lapor** untuk membuatnya, atau lihat laporan terbaru berikut.';
        }
        return 'Baik, saya catat informasi Anda mengenai $topicText$locationText. Berikut laporan serupa yang sudah masuk$rangeText (dari yang paling baru) agar Anda bisa memantau atau memberi dukungan jika lokasinya sama.';
      }
    }

    final words = p
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .split(' ')
        .where((w) => w.length > 3)
        .toList();
    final keywordContext = words.isNotEmpty ? words.take(3).join(', ') : prompt;

    return isQuestion
        ? 'Maaf, saya belum menemukan data spesifik mengenai "$keywordContext". Anda dapat menanyakan laporan berdasarkan topik atau daerah/kota (misalnya: "Apakah ada jalan rusak di Bandung?").'
        : 'Terima kasih atas informasinya mengenai "$keywordContext". Anda dapat menyebutkan jenis masalah dan daerah/kota agar saya bisa mencarikan laporan terkait di sekitar lokasi tersebut.';
  }

  // Notifications methods
  void _notifyReportSubmitted(CityReport newReport) {
    _pushNotification(
      title: 'Laporan Baru Masuk',
      body:
          'Laporan "${newReport.title}" (${newReport.category}) menunggu '
          'peninjauan dan penugasan.',
      iconType: 'status',
      reportId: newReport.id,
      targetRoles: const {UserRole.operator},
    );
    if (newReport.authorId.isNotEmpty) {
      _pushNotification(
        title: 'Laporan Terkirim',
        body:
            'Laporan "${newReport.title}" berhasil dikirim dan menunggu peninjauan.',
        iconType: 'status',
        reportId: newReport.id,
        targetRoles: const {UserRole.warga},
        targetUserIds: {newReport.authorId},
      );
    }
  }

  void _pushNotification({
    required String title,
    required String body,
    required String iconType,
    required String reportId,
    Set<UserRole>? targetRoles,
    Set<String>? targetUserIds,
  }) {
    _notifications.insert(
      0,
      AppNotification(
        id: 'notif-${DateTime.now().microsecondsSinceEpoch}-${_notifications.length}',
        title: title,
        body: body,
        timestamp: DateTime.now(),
        iconType: iconType,
        reportId: reportId,
        isRead: false,
        targetRoles: targetRoles,
        targetUserIds: targetUserIds,
      ),
    );
  }

  void markAllNotificationsAsRead({UserRole? role, String? userId}) {
    var changed = false;
    final hasUserId = userId != null && userId.isNotEmpty;
    final persistKey = hasUserId ? userId : '_default';
    for (var i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      if (!n.isReadBy(userId: userId) && n.isVisibleTo(role, userId: userId)) {
        if (hasUserId) {
          final isSingleTarget =
              n.targetUserIds != null && n.targetUserIds!.length == 1;
          _notifications[i] = n.copyWith(
            isRead: isSingleTarget ? true : null,
            readByUserIds: {...n.readByUserIds, userId},
          );
        } else {
          _notifications[i] = n.copyWith(isRead: true);
        }
        _persistedReadNotifIds.putIfAbsent(persistKey, () => <String>{}).add(n.id);
        changed = true;
      }
    }
    if (changed) {
      unawaited(_localPrefs.saveReadNotifications(_persistedReadNotifIds));
      notifyListeners();
    }
  }

  void markNotificationAsRead(String id, {String? userId}) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index == -1) return;
    final n = _notifications[index];
    if (n.isReadBy(userId: userId)) return;

    final hasUserId = userId != null && userId.isNotEmpty;
    final persistKey = hasUserId ? userId : '_default';
    if (hasUserId) {
      final isSingleTarget =
          n.targetUserIds != null && n.targetUserIds!.length == 1;
      _notifications[index] = n.copyWith(
        isRead: isSingleTarget ? true : null,
        readByUserIds: {...n.readByUserIds, userId},
      );
    } else {
      _notifications[index] = n.copyWith(isRead: true);
    }
    _persistedReadNotifIds.putIfAbsent(persistKey, () => <String>{}).add(id);
    unawaited(_localPrefs.saveReadNotifications(_persistedReadNotifIds));
    notifyListeners();
  }

  static List<AppNotification> _buildInitialNotifications() {
    return [
      AppNotification(
        id: 'notif-op-1',
        title: 'Bukti Lapangan Siap Diverifikasi',
        body:
            'Fajar Nugroho mengirim bukti penanganan untuk "Kontainer sampah pasar meluap ke bahu jalan".',
        timestamp: DateTime.now().subtract(const Duration(minutes: 15)),
        iconType: 'verification',
        reportId: 'report-9',
        isRead: false,
        targetRoles: const {UserRole.operator},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-op-2',
        title: 'Laporan Kendala Menunggu Verifikasi',
        body:
            'Sari Wulandari melaporkan kendala lapangan pada "Bangku taman patah dan pagar pembatas miring".',
        timestamp: DateTime.now().subtract(const Duration(minutes: 35)),
        iconType: 'verification',
        reportId: 'report-10',
        isRead: false,
        targetRoles: const {UserRole.operator},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-op-3',
        title: 'Antrean Moderasi: Laporan Baru Ditandai',
        body:
            'Warga menandai laporan "Aspal mengelupas di tanjakan Cihampelas" sebagai Duplikat untuk ditinjau.',
        timestamp: DateTime.now().subtract(const Duration(hours: 1)),
        iconType: 'moderation',
        reportId: 'report-8',
        isRead: false,
        targetRoles: const {UserRole.operator},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-admin-1',
        title: 'Eskalasi Moderasi dari Operator',
        body:
            '"Tumpukan karung puing dibuang di trotoar Braga" diklasifikasi Tidak pantas dan dieskalasi ke Admin.',
        timestamp: DateTime.now().subtract(const Duration(hours: 6)),
        iconType: 'moderation',
        reportId: 'report-15',
        isRead: false,
        targetRoles: const {UserRole.admin},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-admin-2',
        title: 'Laporan Terverifikasi',
        body: 'Operator memverifikasi "Lampu jalan tidak menyala" sebagai Selesai.',
        timestamp: DateTime.now().subtract(const Duration(days: 1)),
        iconType: 'verification',
        reportId: 'report-4',
        isRead: true,
        targetRoles: const {UserRole.admin},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-ptg-1',
        title: 'Penugasan Baru dari Operator',
        body:
            'Anda ditugaskan menangani "Jalan berlubang di dekat taman" (prioritas Tinggi).',
        timestamp: DateTime.now().subtract(const Duration(minutes: 45)),
        iconType: 'assignment',
        reportId: 'report-1',
        isRead: false,
        targetRoles: const {UserRole.petugas},
        targetUserIds: const {'user-petugas-1'},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-ptg-2',
        title: 'Permintaan Revisi dari Operator',
        body:
            'Tugas "Saluran air tersumbat sampah plastik" dikembalikan: Foto bukti terlalu jauh dan gelap.',
        timestamp: DateTime.now().subtract(const Duration(hours: 1)),
        iconType: 'revision',
        reportId: 'report-6',
        isRead: false,
        targetRoles: const {UserRole.petugas},
        targetUserIds: const {'user-petugas-1'},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-ptg-3',
        title: 'Penugasan Aktif Lapangan',
        body:
            'Tugas "Penutup manhole jalan amblas dan bergeser" sedang dalam progres lapangan Anda.',
        timestamp: DateTime.now().subtract(const Duration(hours: 12)),
        iconType: 'assignment',
        reportId: 'report-12',
        isRead: false,
        targetRoles: const {UserRole.petugas},
        targetUserIds: const {'user-petugas-2'},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-ptg-4',
        title: 'Penugasan Aktif Lapangan',
        body:
            'Anda menerima tugas "Tumpukan karung puing dibuang di trotoar Braga" (prioritas Rendah).',
        timestamp: DateTime.now().subtract(const Duration(hours: 4)),
        iconType: 'assignment',
        reportId: 'report-15',
        isRead: false,
        targetRoles: const {UserRole.petugas},
        targetUserIds: const {'user-petugas-3'},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-1',
        title: 'Komentar Baru',
        body: 'Rizky mengomentari laporan "Jalan berlubang di dekat taman"',
        timestamp: DateTime.now().subtract(const Duration(minutes: 20)),
        iconType: 'comment',
        reportId: 'report-1',
        isRead: false,
        targetRoles: const {UserRole.warga},
        targetUserIds: const {'user-warga-1'},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-2',
        title: 'Laporan Sedang Diproses',
        body:
            'Laporan "Jalan berlubang di dekat taman" kini sedang diproses oleh Dimas Wijaya.',
        timestamp: DateTime.now().subtract(const Duration(minutes: 45)),
        iconType: 'assignment',
        reportId: 'report-1',
        isRead: false,
        targetRoles: const {UserRole.warga},
        targetUserIds: const {'user-warga-1'},
        isDemoSeed: true,
      ),
      AppNotification(
        id: 'notif-3',
        title: 'Laporan Selesai',
        body: 'Laporan "Lampu jalan tidak menyala" telah selesai diverifikasi oleh Operator.',
        timestamp: DateTime.now().subtract(const Duration(days: 1)),
        iconType: 'verification',
        reportId: 'report-4',
        isRead: true,
        targetRoles: const {UserRole.warga},
        targetUserIds: const {'user-warga-5'},
        isDemoSeed: true,
      ),
    ];
  }

  static List<ContentFlag> _buildInitialFlags() {
    return [
      ContentFlag(
        id: 'flag-1',
        reportId: 'report-8',
        reportTitle: 'Aspal mengelupas di tanjakan Cihampelas',
        reportCategory: 'Jalan',
        contentPreview:
            'Lapisan aspal selebar 2 meter terkelupas dan berkerikil tajam sehingga ban motor sering selip saat hujan turun.',
        reason: 'Duplikat',
        reportedById: 'user-warga-3',
        reportedByName: 'Siti Rahmawati',
        createdAt: DateTime.now().subtract(const Duration(minutes: 50)),
        status: FlagStatus.pending,
        classification: FlagClassification.duplicate,
      ),
      ContentFlag(
        id: 'flag-2',
        reportId: 'report-2',
        reportTitle: 'Sampah menumpuk di taman kota',
        reportCategory: 'Sampah',
        contentPreview:
            'Tempat sampah di area taman sudah penuh dan sampah mulai berserakan di sekitar bangku.',
        reason: 'Spam',
        reportedById: 'user-warga-4',
        reportedByName: 'Hendra Kusuma',
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        status: FlagStatus.pending,
        classification: FlagClassification.spam,
      ),
      ContentFlag(
        id: 'flag-3',
        reportId: 'report-14',
        reportTitle: 'Tiga tiang lampu PJU berkedip dan padam di Pasteur',
        reportCategory: 'Lampu Jalan',
        contentPreview:
            'Penerangan jalan umum di jalur menuju gerbang tol berkedip-kedip lalu padam total setelah pukul 20.00 WIB.',
        reason: 'Hoaks',
        reportedById: 'user-warga-5',
        reportedByName: 'Nadia Putri',
        createdAt: DateTime.now().subtract(const Duration(hours: 5)),
        status: FlagStatus.pending,
        classification: FlagClassification.hoax,
      ),
      ContentFlag(
        id: 'flag-4',
        reportId: 'report-15',
        reportTitle: 'Tumpukan karung puing dibuang di trotoar Braga',
        reportCategory: 'Sampah',
        contentPreview:
            'Beberapa karung berisi puing bangunan diletakkan sembarangan di tepi trotoar sehingga menghalangi pejalan kaki.',
        reason: 'Tidak pantas',
        reportedById: 'user-warga-2',
        reportedByName: 'Agus Setiawan',
        createdAt: DateTime.now().subtract(const Duration(hours: 7)),
        status: FlagStatus.escalatedToAdmin,
        classification: FlagClassification.inappropriate,
        operatorNote:
            'Laporan memuat kalimat kurang sopan pada bagian deskripsi, diteruskan ke Admin untuk evaluasi moderasi.',
        reviewedByName: 'Budi Santoso',
        reviewedAt: DateTime.now().subtract(const Duration(hours: 6)),
      ),
    ];
  }

  static List<AssignmentLog> _buildInitialAssignmentLogs(
    List<CityReport> initialReports,
  ) {
    final logs = <AssignmentLog>[];
    for (final report in initialReports) {
      final a = report.assignment;
      if (a == null) continue;
      if (a.status == AssignmentStatus.verified ||
          a.status == AssignmentStatus.awaitingVerification ||
          a.status == AssignmentStatus.needsRevision) {
        final isVerified = a.status == AssignmentStatus.verified;
        logs.add(
          AssignmentLog(
            id: 'log-seed-${report.id}',
            reportId: report.id,
            reportTitle: report.title,
            reportAddress: report.address,
            officerId: a.officerId,
            officerName: a.officerName,
            outcome: a.outcome ?? OfficerWorkOutcome.resolved,
            officerNote: a.officerNote.isNotEmpty
                ? a.officerNote
                : 'Penanganan lapangan dicatat oleh ${a.officerName}.',
            evidencePhotoPaths: a.evidencePhotoPaths,
            assignmentStatus: a.status,
            submittedAt: a.submittedAt ?? a.assignedAt,
            verificationNote: isVerified
                ? 'Terverifikasi oleh ${a.assignedByName} dengan status publik ${report.status.label}.'
                : (a.revisionNote.isNotEmpty ? a.revisionNote : null),
            verifiedAt: isVerified
                ? (a.submittedAt ?? a.assignedAt).add(const Duration(hours: 2))
                : null,
          ),
        );
      }
    }
    return logs;
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ownedGeminiChatService?.dispose();
    _ownedGeminiChatService = null;
    _cancelLiveSubscriptions();
    super.dispose();
  }
}
