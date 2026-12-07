import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/demo_reports.dart';
import '../models/city_report.dart';
import '../services/firestore_repository.dart';

/// Draft report structure saved locally when creating a report.
class ReportDraft {
  const ReportDraft({
    this.title = '',
    this.description = '',
    this.category = 'Jalan',
    this.address = '',
    this.latitude,
    this.longitude,
    this.photoPath,
    this.severity = 3,
    this.isAnonymous = false,
  });

  final String title;
  final String description;
  final String category;
  final String address;
  final double? latitude;
  final double? longitude;
  final String? photoPath;
  final int severity;
  final bool isAnonymous;

  bool get isEmpty =>
      title.isEmpty &&
      description.isEmpty &&
      address.isEmpty &&
      photoPath == null;
}

/// AI Assistant Chat Message model.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
  });

  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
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
  });

  final String id;
  final String title;
  final String body;
  final DateTime timestamp;
  final String iconType;
  final String reportId;
  final bool isRead;

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      title: title,
      body: body,
      timestamp: timestamp,
      iconType: iconType,
      reportId: reportId,
      isRead: isRead ?? this.isRead,
    );
  }
}

class CitizenStore extends ChangeNotifier {
  CitizenStore({
    this._activeUserName = 'Rina Pratama',
    this._activeUserId = '',
    bool useFirebase = false,
    FirestoreRepository? repository,
  }) : _reports = List.of(demoReports),
       _notifications = _buildInitialNotifications(),
       _useFirebase = useFirebase,
       _repository = useFirebase ? (repository ?? FirestoreRepository()) : null;

  final List<CityReport> _reports;
  final bool _useFirebase;
  final FirestoreRepository? _repository;
  final Map<String, List<ReportComment>> _commentsByReport = {};
  final Set<String> _upvotedReportIds = {};
  final Set<String> _checkedUpvoteReportIds = {};

  String _activeUserName;
  String _activeUserId;
  bool _firebaseSession = false;
  StreamSubscription<List<CityReport>>? _reportsSub;

  ReportDraft? _currentDraft;
  bool _isOffline = false;
  final List<CityReport> _pendingSyncReports = [];
  final List<ChatMessage> _chatHistory = [];
  final List<AppNotification> _notifications;

  String get activeUserName => _activeUserName;
  String get activeUserId => _activeUserId;
  bool get isFirebaseSession => _firebaseSession;
  bool get isOffline => _isOffline;
  int get pendingSyncCount => _pendingSyncReports.length;
  ReportDraft? get currentDraft => _currentDraft;
  List<ChatMessage> get chatHistory => List.unmodifiable(_chatHistory);
  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;

  void setActiveUserName(String name) {
    if (_activeUserName == name) return;
    _activeUserName = name;
    notifyListeners();
  }

  void toggleOfflineMode() {
    _isOffline = !_isOffline;
    notifyListeners();
  }

  void syncOfflineReports() {
    if (_pendingSyncReports.isEmpty) return;
    final pending = List.of(_pendingSyncReports);
    _pendingSyncReports.clear();
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      for (final report in pending) {
        unawaited(
          _repository.createReport(report).catchError((Object e) {
            debugPrint('syncOfflineReports error: $e');
            return report.id;
          }),
        );
      }
    }
  }

  void saveDraft(ReportDraft draft, {bool notify = true}) {
    _currentDraft = draft;
    if (notify) notifyListeners();
  }

  void clearDraft() {
    if (_currentDraft == null) return;
    _currentDraft = null;
    notifyListeners();
  }

  /// Connects or disconnects live Cloud Firestore streams when user auth state
  /// changes. When [firebaseSession] is false (offline demo / unit tests),
  /// keeps in-memory [demoReports].
  void syncSession({
    required String userId,
    required String userName,
    required bool firebaseSession,
  }) {
    final sessionChanged =
        _firebaseSession != firebaseSession || _activeUserId != userId;
    _activeUserId = userId;
    _activeUserName = userName;

    if (!sessionChanged) {
      notifyListeners();
      return;
    }

    _reportsSub?.cancel();
    _reportsSub = null;
    _firebaseSession = firebaseSession && _useFirebase && _repository != null;

    if (!_firebaseSession) {
      _reports
        ..clear()
        ..addAll(demoReports);
      _commentsByReport.clear();
      _upvotedReportIds.clear();
      _checkedUpvoteReportIds.clear();
      notifyListeners();
      return;
    }

    _reportsSub = _repository!
        .watchReports(currentUserId: userId)
        .listen(
          (remoteReports) async {
            final visible = remoteReports.where((r) => !r.isDeleted).toList();
            final uncheckedIds = [
              for (final r in visible)
                if (_checkedUpvoteReportIds.add(r.id)) r.id,
            ];
            if (uncheckedIds.isNotEmpty) {
              final newlyUpvoted = await _repository.fetchUpvotedReportIds(
                reportIds: uncheckedIds,
                userId: userId,
              );
              _upvotedReportIds.addAll(newlyUpvoted);
            }

            _reports
              ..clear()
              ..addAll(
                visible.map(
                  (r) => r.copyWith(
                    isUpvoted: _upvotedReportIds.contains(r.id),
                    comments: _commentsByReport[r.id] ?? r.comments,
                  ),
                ),
              );
            notifyListeners();
          },
          onError: (Object error) {
            debugPrint('CitizenStore.watchReports error: $error');
          },
        );
  }

  Future<void> loadComments(String reportId) async {
    if (!_firebaseSession || _repository == null) return;
    try {
      final fetched = await _repository.fetchComments(reportId);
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

    final updatedAssignment = assignment.copyWith(
      status: AssignmentStatus.awaitingVerification,
      outcome: outcome,
      officerNote: cleanNote,
      evidencePhotoPaths: List.unmodifiable(evidencePhotoPaths),
      submittedAt: DateTime.now(),
    );
    _reports[index] = report.copyWith(assignment: updatedAssignment);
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
    final now = DateTime.now();
    final newReport = CityReport(
      id: now.microsecondsSinceEpoch.toString(),
      authorId: _activeUserId,
      authorName: isAnonymous ? 'Warga Anonim' : _activeUserName,
      title: title,
      description: description,
      category: category,
      address: address,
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
      severity: severity,
    );

    if (_isOffline) {
      _pendingSyncReports.add(newReport);
    }
    _reports.insert(0, newReport);
    _currentDraft = null;
    notifyListeners();

    if (!_isOffline && _firebaseSession && _repository != null) {
      unawaited(
        _repository.createReport(newReport).catchError((Object e) {
          debugPrint('addReport sync error: $e');
          return newReport.id;
        }),
      );
    }
  }

  void toggleUpvote(String reportId) {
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

  // AI Assistant Chat methods
  void sendChatMessage(String prompt) {
    final now = DateTime.now();
    final userMsg = ChatMessage(
      id: now.microsecondsSinceEpoch.toString(),
      text: prompt,
      isUser: true,
      timestamp: now,
    );
    final aiMsg = ChatMessage(
      id: (now.microsecondsSinceEpoch + 1).toString(),
      text: _generateAiResponse(prompt),
      isUser: false,
      timestamp: now,
    );
    _chatHistory
      ..add(userMsg)
      ..add(aiMsg);
    notifyListeners();
  }

  void clearChatHistory() {
    if (_chatHistory.isEmpty) return;
    _chatHistory.clear();
    notifyListeners();
  }

  String _generateAiResponse(String prompt) {
    final p = prompt.toLowerCase();
    if (p.contains('lampu') || p.contains('mati')) {
      return 'Untuk melaporkan lampu jalan mati:\n\n'
          '1. Buka tab "Lapor" (ikon pengeras suara di tengah bilah navigasi).\n'
          '2. Ambil foto lampu jalan yang mati.\n'
          '3. Tentukan titik lokasi GPS pada mini map.\n'
          '4. Pilih kategori "Lampu Jalan".\n'
          '5. Kirim laporan. Operator akan menugaskan petugas teknis PJU untuk melakukan penggantian modul.';
    } else if (p.contains('kategori') || p.contains('masalah')) {
      return 'Kategori masalah kota yang dapat dilaporkan di KotaKu Lapor:\n\n'
          '• Jalan: Jalan berlubang, trotoar rusak, marka jalan pudar.\n'
          '• Sampah: Tumpukan sampah liar, TPS meluap, limbah cair.\n'
          '• Banjir & Drainase: Gorong-gorong tersumbat, genangan air jalan.\n'
          '• Lampu Jalan: PJU padam, tiang penerangan miring/rusak.\n'
          '• Fasilitas Umum: Halte rusak, bangku taman patah, rambu rusak.\n'
          '• Pohon Tumbang: Dahan rimbun membahayakan, pohon miring/tumbang.';
    } else if (p.contains('alur') || p.contains('penanganan')) {
      return 'Alur Penanganan Laporan KotaKu Lapor:\n\n'
          '1. Warga mengirim laporan → Status publik: "Dilaporkan".\n'
          '2. Operator meninjau & menugaskan Petugas → Status publik: "Diproses".\n'
          '3. Petugas menangani di lapangan & unggah foto bukti.\n'
          '4. Operator memverifikasi bukti penanganan:\n'
          '   - Jika sesuai → Status publik: "Selesai".\n'
          '   - Jika ada kendala terjustifikasi → Status publik: "Tidak Dapat Diselesaikan".\n'
          '   - Jika bukti kurang → Operator meminta revisi ke Petugas.';
    }

    return 'Halo! Saya Asisten Kota. Saya siap membantu Anda mengenai panduan pelaporan masalah kota, status penanganan, atau informasi layanan publik. Silakan tanyakan hal yang ingin Anda ketahui!';
  }

  // Notifications methods
  void markAllNotificationsAsRead() {
    var changed = false;
    for (var i = 0; i < _notifications.length; i++) {
      if (!_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  void markNotificationAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1 && !_notifications[index].isRead) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
      notifyListeners();
    }
  }

  static List<AppNotification> _buildInitialNotifications() {
    return [
      AppNotification(
        id: 'notif-1',
        title: 'Komentar Baru',
        body: 'Rizky mengomentari laporan "Jalan berlubang di dekat taman"',
        timestamp: DateTime.now().subtract(const Duration(minutes: 20)),
        iconType: 'comment',
        reportId: 'report-1',
        isRead: false,
      ),
      AppNotification(
        id: 'notif-2',
        title: 'Status Laporan Diperbarui',
        body: 'Laporan "Jalan berlubang di dekat taman" kini sedang Diproses oleh Operator.',
        timestamp: DateTime.now().subtract(const Duration(minutes: 45)),
        iconType: 'assignment',
        reportId: 'report-1',
        isRead: false,
      ),
      AppNotification(
        id: 'notif-3',
        title: 'Laporan Selesai',
        body: 'Laporan "Lampu jalan tidak menyala" telah selesai diverifikasi oleh Operator.',
        timestamp: DateTime.now().subtract(const Duration(days: 1)),
        iconType: 'verification',
        reportId: 'report-4',
        isRead: true,
      ),
    ];
  }

  @override
  void dispose() {
    _reportsSub?.cancel();
    super.dispose();
  }
}
