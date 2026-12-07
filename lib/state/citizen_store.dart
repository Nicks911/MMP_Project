import 'package:flutter/foundation.dart';

import '../data/demo_reports.dart';
import '../models/city_report.dart';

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
  final String iconType; // 'comment', 'assignment', 'revision', 'verification', 'moderation'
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
  CitizenStore({String activeUserName = 'Rina Pratama'})
      : _reports = List.of(demoReports),
        _notifications = _buildInitialNotifications() {
    _activeUserName = activeUserName;
  }

  final List<CityReport> _reports;
  late String _activeUserName;
  ReportDraft? _currentDraft;
  bool _isOffline = false;
  final List<CityReport> _pendingSyncReports = [];

  final List<ChatMessage> _chatHistory = [];
  final List<AppNotification> _notifications;

  String get activeUserName => _activeUserName;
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
    if (_pendingSyncReports.isNotEmpty) {
      _pendingSyncReports.clear();
      notifyListeners();
    }
  }

  void saveDraft(ReportDraft draft) {
    _currentDraft = draft;
    notifyListeners();
  }

  void clearDraft() {
    _currentDraft = null;
    notifyListeners();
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

  /// Tasks already sent by [officerId] to the Operator.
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

    _reports[index] = report.copyWith(
      assignment: assignment.copyWith(
        status: AssignmentStatus.accepted,
        acceptedAt: DateTime.now(),
      ),
    );
    notifyListeners();
    return true;
  }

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

    _reports[index] = report.copyWith(
      assignment: assignment.copyWith(
        status: AssignmentStatus.inProgress,
        startedAt: DateTime.now(),
      ),
    );
    notifyListeners();
    return true;
  }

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

    _reports[index] = report.copyWith(
      assignment: assignment.copyWith(
        status: AssignmentStatus.awaitingVerification,
        outcome: outcome,
        officerNote: cleanNote,
        evidencePhotoPaths: List.unmodifiable(evidencePhotoPaths),
        submittedAt: DateTime.now(),
      ),
    );
    notifyListeners();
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
    final newReport = CityReport(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      description: description,
      category: category,
      address: address,
      latitude: latitude,
      longitude: longitude,
      createdAt: DateTime.now(),
      votes: 0,
      comments: const [],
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
  }

  void toggleUpvote(String reportId) {
    final index = _reports.indexWhere((report) => report.id == reportId);
    if (index == -1) return;

    final report = _reports[index];
    if (report.isMine) return;
    _reports[index] = report.copyWith(
      votes: report.votes + (report.isUpvoted ? -1 : 1),
      isUpvoted: !report.isUpvoted,
    );
    notifyListeners();
  }

  void addComment(String reportId, String message) {
    final index = _reports.indexWhere((report) => report.id == reportId);
    if (index == -1) return;

    final report = _reports[index];
    _reports[index] = report.copyWith(
      comments: [
        ...report.comments,
        ReportComment(
          author: _activeUserName.split(' ').first,
          message: message,
          createdAt: DateTime.now(),
        ),
      ],
    );
    notifyListeners();
  }

  void removeReport(String reportId) {
    _reports.removeWhere((report) => report.id == reportId && report.isMine);
    notifyListeners();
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
    final userMsg = ChatMessage(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      text: prompt,
      isUser: true,
      timestamp: DateTime.now(),
    );
    _chatHistory.add(userMsg);
    notifyListeners();

    // Generate AI response tailored for KotaKu Lapor
    final aiReplyText = _generateAiResponse(prompt);
    final aiMsg = ChatMessage(
      id: (DateTime.now().microsecondsSinceEpoch + 1).toString(),
      text: aiReplyText,
      isUser: false,
      timestamp: DateTime.now(),
    );

    _chatHistory.add(aiMsg);
    notifyListeners();
  }

  void clearChatHistory() {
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
    for (var i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    notifyListeners();
  }

  void markNotificationAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1) {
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
}
