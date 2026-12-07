import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/demo_reports.dart';
import '../models/city_report.dart';
import '../services/firestore_repository.dart';

class CitizenStore extends ChangeNotifier {
  CitizenStore({
    this._activeUserName = 'Rina Pratama',
    this._activeUserId = '',
    bool useFirebase = false,
    FirestoreRepository? repository,
  }) : _reports = List.of(demoReports),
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

  String get activeUserName => _activeUserName;
  String get activeUserId => _activeUserId;
  bool get isFirebaseSession => _firebaseSession;

  void setActiveUserName(String name) {
    if (_activeUserName == name) return;
    _activeUserName = name;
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
    _reports.insert(0, newReport);
    notifyListeners();

    if (_firebaseSession && _repository != null) {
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
    notifyListeners();

    if (_firebaseSession && _repository != null) {
      unawaited(
        _repository.deleteReport(reportId).catchError((Object e) {
          debugPrint('removeReport sync error: $e');
        }),
      );
    }
  }

  @override
  void dispose() {
    _reportsSub?.cancel();
    super.dispose();
  }
}
