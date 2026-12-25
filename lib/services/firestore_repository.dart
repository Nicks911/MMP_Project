import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/city_report.dart';

/// Repository wrapping all Cloud Firestore reads/writes for KotaKu Lapor.
/// Keeps every operation aligned with `firestore.rules` and `firestore.indexes.json`.
class FirestoreRepository {
  FirestoreRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _reports =>
      _db.collection('reports');
  CollectionReference<Map<String, dynamic>> get _assignmentLogs =>
      _db.collection('assignment_logs');
  CollectionReference<Map<String, dynamic>> get _flags =>
      _db.collection('content_flags');

  Future<AppUser?> fetchUserProfile(String uid) async {
    final doc = await _users.doc(uid).get();
    final data = doc.data();
    if (!doc.exists || data == null) return null;
    return AppUser.fromFirestore(data, id: doc.id);
  }

  Future<void> createUserProfile(AppUser user) async {
    await _users
        .doc(user.id)
        .set(user.toFirestore(includeCreatedAt: true));
  }

  Future<void> updateUserProfile(AppUser user) async {
    final sanitizedPhoto = sanitizeAvatarPhoto(user.photoUrl);
    final data = <String, dynamic>{
      'name': user.name,
      'updatedAt': Timestamp.now(),
    };
    if (sanitizedPhoto != null) {
      data['photoUrl'] = sanitizedPhoto;
    } else {
      data['photoUrl'] = FieldValue.delete();
    }
    await _users.doc(user.id).update(data);
  }

  /// Admin: updates a user's `role`, `isSuspended`, `suspendedReason`, and
  /// `updatedAt`. Matches `isAdmin() && isValidUser(...) && areImmutableFieldsUnchanged(['id', 'createdAt'])`
  /// in `firestore.rules`.
  Future<void> updateUserByAdmin({
    required String userId,
    required UserRole role,
    required bool isSuspended,
    String? suspendedReason,
  }) async {
    final cleanReason = suspendedReason?.trim();
    final data = <String, dynamic>{
      'role': role.name,
      'isSuspended': isSuspended,
      'updatedAt': Timestamp.now(),
    };
    if (isSuspended && cleanReason != null && cleanReason.isNotEmpty) {
      data['suspendedReason'] = _clampText(cleanReason, 300);
    } else {
      data['suspendedReason'] = FieldValue.delete();
    }
    await _users.doc(userId).update(data);
  }

  Future<({int users, int reports})> seedDemoDataToFirestore({
    required List<AppUser> users,
    required List<CityReport> reports,
    String? currentUserId,
    bool isAdmin = false,
  }) async {
    int seededUsers = 0;
    int seededReports = 0;

    final targetUserId = currentUserId?.trim();
    if (!isAdmin && (targetUserId == null || targetUserId.isEmpty)) {
      return (users: 0, reports: 0);
    }

    for (final user in users) {
      if (!isAdmin && user.id != targetUserId) {
        continue;
      }
      try {
        final doc = await _users
            .doc(user.id)
            .get()
            .timeout(const Duration(seconds: 4));
        if (!doc.exists) {
          await _users
              .doc(user.id)
              .set(user.toFirestore(includeCreatedAt: true))
              .timeout(const Duration(seconds: 5));
          seededUsers++;
        }
      } catch (e) {
        debugPrint('seedDemoDataToFirestore user note (${user.id}): $e');
      }
    }

    for (final report in reports) {
      if (!isAdmin && report.authorId != targetUserId) {
        continue;
      }
      try {
        final doc = await _reports
            .doc(report.id)
            .get()
            .timeout(const Duration(seconds: 4));
        if (!doc.exists) {
          final sanitizedPhoto = sanitizeReportPhoto(report.photoPath);
          final toSave = CityReport(
            id: report.id,
            authorId: report.authorId,
            authorName: _clampText(
              report.isAnonymous ? 'Warga Anonim' : report.authorName,
              80,
            ),
            authorPhotoUrl: report.isAnonymous
                ? null
                : sanitizeAvatarPhoto(report.authorPhotoUrl),
            title: _clampText(report.title, 120),
            description: _clampText(report.description, 2000),
            category: report.category,
            address: _clampText(report.address, 300),
            latitude: report.latitude.clamp(-90.0, 90.0),
            longitude: report.longitude.clamp(-180.0, 180.0),
            createdAt: report.createdAt,
            updatedAt: report.updatedAt ?? report.createdAt,
            votes: 0,
            comments: const [],
            commentsCount: 0,
            status: ReportStatus.reported,
            isMine: true,
            isAnonymous: report.isAnonymous,
            isPinned: false,
            isDeleted: false,
            photoPath: sanitizedPhoto,
            severity: report.severity.clamp(1, 5),
          );
          await _reports
              .doc(report.id)
              .set(toSave.toFirestore())
              .timeout(const Duration(seconds: 5));
          seededReports++;
        }
      } catch (e) {
        debugPrint('seedDemoDataToFirestore report note (${report.id}): $e');
      }
    }

    return (users: seededUsers, reports: seededReports);
  }

  Stream<List<AppUser>> watchAllUsers() {
    return _users.snapshots().map((snapshot) {
      final users = snapshot.docs
          .map((doc) => AppUser.fromFirestore(doc.data(), id: doc.id))
          .toList();
      users.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return users;
    });
  }

  List<CityReport> _mapReportSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    String? currentUserId,
  ) {
    return snapshot.docs
        .map(
          (doc) => CityReport.fromFirestore(
            doc.data(),
            id: doc.id,
            currentUserId: currentUserId,
          ),
        )
        .toList();
  }

  Stream<List<CityReport>> watchReports({String? currentUserId}) {
    return _reports
        .orderBy('isPinned', descending: true)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => _mapReportSnapshot(snapshot, currentUserId));
  }

  Future<List<CityReport>> fetchReports({String? currentUserId}) async {
    final snapshot = await _reports
        .orderBy('isPinned', descending: true)
        .orderBy('createdAt', descending: true)
        .get();
    return _mapReportSnapshot(snapshot, currentUserId);
  }

  Future<Set<String>> fetchUpvotedReportIds({
    required List<String> reportIds,
    required String userId,
  }) async {
    if (reportIds.isEmpty || userId.isEmpty) return const {};
    final checks = await Future.wait(
      reportIds.map((reportId) async {
        try {
          final snap = await _reports
              .doc(reportId)
              .collection('upvotes')
              .doc(userId)
              .get();
          return snap.exists ? reportId : null;
        } catch (_) {
          return null;
        }
      }),
    );
    return checks.whereType<String>().toSet();
  }

  Future<List<ReportComment>> fetchComments(String reportId) async {
    final snapshot = await _reports
        .doc(reportId)
        .collection('comments')
        .orderBy('createdAt')
        .get();
    return snapshot.docs
        .map((doc) => ReportComment.fromFirestore(doc.data(), id: doc.id))
        .toList();
  }

  Stream<List<ReportComment>> watchComments(String reportId) {
    return _reports
        .doc(reportId)
        .collection('comments')
        .orderBy('createdAt')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) => ReportComment.fromFirestore(doc.data(), id: doc.id),
              )
              .toList(),
        );
  }

  String newReportId() => _reports.doc().id;

  static final RegExp _dataImageUriPattern = RegExp(
    r'^data:image/(jpeg|jpg|png|webp);base64,[A-Za-z0-9+/=]+$',
  );

  static String? sanitizeReportPhoto(String? rawPhoto) {
    final trimmed = rawPhoto?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.length <= 1000) return trimmed;
    if (trimmed.length <= 250000 && _dataImageUriPattern.hasMatch(trimmed)) {
      return trimmed;
    }
    return null;
  }

  static String? sanitizeAvatarPhoto(String? rawPhoto) {
    final trimmed = rawPhoto?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.length <= 1000 &&
        (trimmed.startsWith('https://') || trimmed.startsWith('http://'))) {
      return trimmed;
    }
    if (trimmed.length <= 250000 && _dataImageUriPattern.hasMatch(trimmed)) {
      return trimmed;
    }
    return null;
  }

  static String _clampText(String value, int maxLen) {
    final trimmed = value.trim();
    if (trimmed.length <= maxLen) return trimmed;
    return trimmed.substring(0, maxLen);
  }

  Future<String> createReport(CityReport report) async {
    final docRef = report.id.isEmpty ? _reports.doc() : _reports.doc(report.id);
    final sanitizedPhoto = sanitizeReportPhoto(report.photoPath);
    final authorNameClean = report.isAnonymous
        ? 'Warga Anonim'
        : (report.authorName.trim().isEmpty ? 'Warga Kota' : report.authorName);
    final toSave = CityReport(
      id: docRef.id,
      authorId: report.authorId,
      authorName: _clampText(authorNameClean, 80),
      authorPhotoUrl: report.isAnonymous
          ? null
          : sanitizeAvatarPhoto(report.authorPhotoUrl),
      title: _clampText(report.title, 120),
      description: _clampText(report.description, 2000),
      category: report.category,
      address: _clampText(report.address, 300),
      latitude: report.latitude.clamp(-90.0, 90.0),
      longitude: report.longitude.clamp(-180.0, 180.0),
      createdAt: report.createdAt,
      updatedAt: report.updatedAt ?? report.createdAt,
      votes: 0,
      comments: const [],
      commentsCount: 0,
      status: ReportStatus.reported,
      isMine: true,
      isAnonymous: report.isAnonymous,
      isPinned: false,
      isDeleted: false,
      photoPath: sanitizedPhoto,
      severity: report.severity.clamp(1, 5),
    );
    await docRef.set(toSave.toFirestore());
    return docRef.id;
  }

  Future<void> toggleUpvote({
    required String reportId,
    required String userId,
    required bool currentlyUpvoted,
  }) async {
    final reportRef = _reports.doc(reportId);
    final upvoteRef = reportRef.collection('upvotes').doc(userId);
    final batch = _db.batch();

    if (currentlyUpvoted) {
      batch.delete(upvoteRef);
      batch.update(reportRef, {'votes': FieldValue.increment(-1)});
    } else {
      batch.set(upvoteRef, {
        'userId': userId,
        'createdAt': Timestamp.now(),
      });
      batch.update(reportRef, {'votes': FieldValue.increment(1)});
    }

    await batch.commit();
  }

  Future<void> addComment({
    required String reportId,
    required String authorId,
    required String authorName,
    required String message,
  }) async {
    final reportRef = _reports.doc(reportId);
    final commentRef = reportRef.collection('comments').doc();
    final comment = ReportComment(
      id: commentRef.id,
      authorId: authorId,
      author: authorName,
      message: message,
      createdAt: DateTime.now(),
    );

    final batch = _db.batch();
    batch.set(commentRef, comment.toFirestore());
    batch.update(reportRef, {
      'commentsCount': FieldValue.increment(1),
      'lastCommentId': commentRef.id,
    });
    await batch.commit();
  }

  Future<void> deleteReport(String reportId) async {
    await _reports.doc(reportId).delete();
  }

  /// Petugas Stage 1 / Stage 2: updates only `assignment` and `updatedAt`.
  /// Public `status` is never touched.
  Future<void> updateOfficerAssignment({
    required String reportId,
    required OfficerAssignment assignment,
  }) async {
    await _reports.doc(reportId).update({
      'assignment': assignment.toFirestore(),
      'updatedAt': Timestamp.now(),
    });
  }

  /// Petugas Stage 3: atomically updates `assignment` (without touching public
  /// `status`) and writes a detailed submission log to `assignment_logs`.
  Future<void> submitOfficerReport({
    required CityReport report,
    required OfficerAssignment assignment,
  }) async {
    final reportRef = _reports.doc(report.id);
    final logRef = _assignmentLogs.doc();
    final sanitizedPhotos = assignment.evidencePhotoPaths
        .map(sanitizeReportPhoto)
        .whereType<String>()
        .toList(growable: false);
    final sanitizedAssignment = assignment.copyWith(
      evidencePhotoPaths: sanitizedPhotos,
    );
    final log = AssignmentLog(
      id: logRef.id,
      reportId: report.id,
      reportTitle: report.title,
      reportAddress: report.address,
      officerId: sanitizedAssignment.officerId,
      officerName: sanitizedAssignment.officerName,
      outcome: sanitizedAssignment.outcome ?? OfficerWorkOutcome.resolved,
      officerNote: sanitizedAssignment.officerNote,
      evidencePhotoPaths: sanitizedPhotos,
      assignmentStatus: sanitizedAssignment.status,
      submittedAt: sanitizedAssignment.submittedAt ?? DateTime.now(),
    );

    final batch = _db.batch();
    batch.update(reportRef, {
      'assignment': sanitizedAssignment.toFirestore(),
      'updatedAt': Timestamp.now(),
    });
    batch.set(logRef, log.toFirestore());
    await batch.commit();
  }

  /// Operator: updates `status`, `assignment`, and `updatedAt` when assigning
  /// a report to Petugas, approving verification, or requesting revision.
  /// Matches `isValidOperatorReportUpdate()` in `firestore.rules`.
  Future<void> updateReportByOperator({
    required String reportId,
    required ReportStatus status,
    required OfficerAssignment assignment,
  }) async {
    await _reports.doc(reportId).update({
      'status': status.name,
      'assignment': assignment.toFirestore(),
      'updatedAt': Timestamp.now(),
    });
  }

  /// Admin: updates `isPinned` and `updatedAt` on a report.
  /// Matches `isValidAdminReportUpdate()` in `firestore.rules`.
  Future<void> updateReportPinByAdmin({
    required String reportId,
    required bool isPinned,
  }) async {
    await _reports.doc(reportId).update({
      'isPinned': isPinned,
      'updatedAt': Timestamp.now(),
    });
  }

  /// Operator / Admin: updates the latest `assignment_logs` document for
  /// [reportId] with verification status, optional note, and verification
  /// timestamp so verified results are forwarded to Admin oversight.
  /// Matches `isValidAssignmentLogUpdate()` in `firestore.rules`.
  Future<void> updateLatestAssignmentLog({
    required String reportId,
    required AssignmentStatus assignmentStatus,
    String? verificationNote,
    DateTime? verifiedAt,
  }) async {
    final snapshot = await _assignmentLogs
        .where('reportId', isEqualTo: reportId)
        .orderBy('submittedAt', descending: true)
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return;
    final cleanNote = verificationNote?.trim();
    final updates = <String, dynamic>{
      'assignmentStatus': assignmentStatus.name,
      if (cleanNote != null && cleanNote.isNotEmpty)
        'verificationNote': _clampText(cleanNote, 500),
      if (verifiedAt != null) 'verifiedAt': Timestamp.fromDate(verifiedAt),
    };
    await snapshot.docs.first.reference.update(updates);
  }

  Stream<List<AssignmentLog>> watchOfficerLogs(String officerId) {
    return _assignmentLogs
        .where('officerId', isEqualTo: officerId)
        .snapshots()
        .map((snapshot) {
          final logs = snapshot.docs
              .map((doc) => AssignmentLog.fromFirestore(doc.data(), id: doc.id))
              .toList();
          logs.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
          return logs;
        });
  }

  Stream<List<AssignmentLog>> watchVerifiedLogs() {
    return _assignmentLogs
        .where('assignmentStatus', isEqualTo: AssignmentStatus.verified.name)
        .snapshots()
        .map((snapshot) {
          final logs = snapshot.docs
              .map((doc) => AssignmentLog.fromFirestore(doc.data(), id: doc.id))
              .toList();
          logs.sort((a, b) {
            final aTime = a.verifiedAt ?? a.submittedAt;
            final bTime = b.verifiedAt ?? b.submittedAt;
            return bTime.compareTo(aTime);
          });
          return logs;
        });
  }

  String newFlagId() => _flags.doc().id;

  Future<String> createFlag(ContentFlag flag) async {
    final docRef = flag.id.isEmpty ? _flags.doc() : _flags.doc(flag.id);
    final sanitized = ContentFlag(
      id: docRef.id,
      reportId: _clampText(flag.reportId, 128),
      reportTitle: _clampText(
        flag.reportTitle.trim().isEmpty ? 'Laporan' : flag.reportTitle,
        150,
      ),
      reportCategory: _clampText(
        flag.reportCategory.trim().isEmpty ? 'Lainnya' : flag.reportCategory,
        60,
      ),
      reason: _clampText(
        flag.reason.trim().isEmpty ? 'Spam' : flag.reason,
        120,
      ),
      reportedById: _clampText(flag.reportedById, 128),
      reportedByName: _clampText(
        flag.reportedByName.trim().isEmpty ? 'Warga Kota' : flag.reportedByName,
        80,
      ),
      createdAt: flag.createdAt,
      targetType: flag.targetType == 'comment' ? 'comment' : 'report',
      commentId: flag.commentId == null || flag.commentId!.trim().isEmpty
          ? null
          : _clampText(flag.commentId!, 128),
      contentPreview: _clampText(flag.contentPreview, 500),
      status: FlagStatus.pending,
      classification: flag.classification,
      operatorNote: _clampText(flag.operatorNote, 500),
    );
    await docRef.set(sanitized.toFirestore());
    return docRef.id;
  }

  Future<void> updateFlagReview({
    required String flagId,
    required FlagStatus status,
    FlagClassification? classification,
    String? operatorNote,
    String? reviewedByName,
    DateTime? reviewedAt,
  }) async {
    final cleanNote = operatorNote?.trim();
    final cleanReviewer = reviewedByName?.trim();
    final updates = <String, dynamic>{
      'status': status.name,
      if (classification != null) 'classification': classification.name,
      if (cleanNote != null) 'operatorNote': _clampText(cleanNote, 500),
      if (cleanReviewer != null && cleanReviewer.isNotEmpty)
        'reviewedByName': _clampText(cleanReviewer, 80),
      if (reviewedAt != null) 'reviewedAt': Timestamp.fromDate(reviewedAt),
    };
    await _flags.doc(flagId).update(updates);
  }

  Stream<List<ContentFlag>> watchFlags() {
    return _flags.snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => ContentFlag.fromFirestore(doc.data(), id: doc.id))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// Admin-only moderation: soft-deletes a report with `<telah dihapus admin>`.
  Future<void> softDeleteReportByAdmin({required String reportId}) async {
    await _reports.doc(reportId).update({
      'title': '<telah dihapus admin>',
      'description': '<telah dihapus admin>',
      'isDeleted': true,
      'updatedAt': Timestamp.now(),
    });
  }

  /// Admin-only moderation: soft-deletes a comment with `<telah dihapus admin>`.
  Future<void> softDeleteCommentByAdmin({
    required String reportId,
    required String commentId,
  }) async {
    await _reports
        .doc(reportId)
        .collection('comments')
        .doc(commentId)
        .update({
          'isDeleted': true,
          'message': '<telah dihapus admin>',
        });
  }

  /// Author self-edit on an unassigned `reported` report.
  Future<void> updateReportByAuthor({
    required String reportId,
    required String title,
    required String description,
    required String category,
    required String address,
    required double latitude,
    required double longitude,
    required int severity,
  }) async {
    await _reports.doc(reportId).update({
      'title': _clampText(title, 120),
      'description': _clampText(description, 2000),
      'category': category,
      'address': _clampText(address, 300),
      'latitude': latitude.clamp(-90.0, 90.0),
      'longitude': longitude.clamp(-180.0, 180.0),
      'severity': severity.clamp(1, 5),
      'updatedAt': Timestamp.now(),
    });
  }
}
