import 'package:flutter/foundation.dart';

import '../data/demo_reports.dart';
import '../models/city_report.dart';

class CitizenStore extends ChangeNotifier {
  CitizenStore({String activeUserName = 'Rina Pratama'})
    : _reports = List.of(demoReports) {
    _activeUserName = activeUserName;
  }

  final List<CityReport> _reports;
  late String _activeUserName;

  String get activeUserName => _activeUserName;

  void setActiveUserName(String name) {
    if (_activeUserName == name) return;
    _activeUserName = name;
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

    _reports[index] = report.copyWith(
      assignment: assignment.copyWith(
        status: AssignmentStatus.accepted,
        acceptedAt: DateTime.now(),
      ),
    );
    notifyListeners();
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

    _reports[index] = report.copyWith(
      assignment: assignment.copyWith(
        status: AssignmentStatus.inProgress,
        startedAt: DateTime.now(),
      ),
    );
    notifyListeners();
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
    _reports.insert(
      0,
      CityReport(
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
      ),
    );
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
}
