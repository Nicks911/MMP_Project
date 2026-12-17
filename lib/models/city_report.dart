import 'package:cloud_firestore/cloud_firestore.dart';

DateTime parseFirestoreDateTime(dynamic value, {DateTime? fallback}) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) {
    final parsed = DateTime.tryParse(value);
    if (parsed != null) return parsed;
  }
  if (value is int) {
    return DateTime.fromMillisecondsSinceEpoch(value);
  }
  return fallback ?? DateTime.now();
}

Timestamp? toNullableTimestamp(DateTime? value) =>
    value == null ? null : Timestamp.fromDate(value);

class CityReport {
  const CityReport({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.createdAt,
    required this.votes,
    required this.comments,
    required this.status,
    this.authorId = '',
    this.authorName = 'Warga Kota',
    this.authorUsername,
    this.authorPhotoUrl,
    this.isMine = false,
    this.isAnonymous = false,
    this.isPinned = false,
    this.isDeleted = false,
    this.isUpvoted = false,
    this.photoPath,
    this.severity = 3,
    this.commentsCount,
    this.updatedAt,
    this.assignment,
  });

  factory CityReport.fromFirestore(
    Map<String, dynamic> data, {
    String? id,
    String? currentUserId,
    bool isUpvoted = false,
    List<ReportComment> comments = const [],
  }) {
    final docId = (data['id'] as String?) ?? id ?? '';
    final authorId = (data['authorId'] as String?) ?? '';
    final rawAssignment = data['assignment'];
    return CityReport(
      id: docId,
      authorId: authorId,
      authorName: (data['authorName'] as String?) ?? 'Warga Kota',
      authorUsername: data['authorUsername'] as String?,
      authorPhotoUrl: data['authorPhotoUrl'] as String?,
      title: (data['title'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      category: (data['category'] as String?) ?? 'Jalan',
      address: (data['address'] as String?) ?? '',
      latitude: (data['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (data['longitude'] as num?)?.toDouble() ?? 0.0,
      createdAt: parseFirestoreDateTime(data['createdAt']),
      updatedAt: data['updatedAt'] == null
          ? null
          : parseFirestoreDateTime(data['updatedAt']),
      votes: (data['votes'] as num?)?.toInt() ?? 0,
      comments: comments,
      commentsCount: (data['commentsCount'] as num?)?.toInt(),
      status: ReportStatus.fromName(data['status'] as String?),
      isMine: currentUserId != null &&
          currentUserId.isNotEmpty &&
          authorId == currentUserId,
      isAnonymous: (data['isAnonymous'] as bool?) ?? false,
      isPinned: (data['isPinned'] as bool?) ?? false,
      isDeleted: (data['isDeleted'] as bool?) ?? false,
      isUpvoted: isUpvoted,
      photoPath: data['photoPath'] as String?,
      severity: (data['severity'] as num?)?.toInt() ?? 3,
      assignment: rawAssignment is Map<String, dynamic>
          ? OfficerAssignment.fromFirestore(rawAssignment)
          : null,
    );
  }

  final String id;
  final String authorId;
  final String authorName;
  final String? authorUsername;
  final String? authorPhotoUrl;
  final String title;
  final String description;
  final String category;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final int votes;
  final List<ReportComment> comments;
  final int? commentsCount;
  final ReportStatus status;
  final bool isMine;
  final bool isAnonymous;
  final bool isPinned;
  final bool isDeleted;
  final bool isUpvoted;
  final String? photoPath;
  final int severity;
  final OfficerAssignment? assignment;

  int get effectiveCommentsCount =>
      comments.isNotEmpty ? comments.length : (commentsCount ?? 0);

  String get displayAuthorName {
    if (isAnonymous) return 'Warga Anonim';
    final trimmed = authorName.trim();
    return trimmed.isNotEmpty ? trimmed : 'Warga Kota';
  }

  String get authorHandle {
    if (isAnonymous) return '@anonim';
    final explicit = authorUsername?.trim();
    if (explicit != null && explicit.isNotEmpty) {
      return explicit.startsWith('@') ? explicit : '@$explicit';
    }
    final normalized = displayAuthorName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '.');
    return normalized.isEmpty ? '@warga.kota' : '@$normalized';
  }

  String get authorInitials {
    if (isAnonymous) return '?';
    final parts = displayAuthorName
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'W';
    if (parts.length == 1) {
      final word = parts.first;
      return word.substring(0, word.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  String get shortCode {
    final trimmed = id.trim();
    if (trimmed.isEmpty) return '#LPR';
    final reportMatch = RegExp(r'^report-(\d+)$').firstMatch(trimmed);
    if (reportMatch != null) {
      final numPart = reportMatch.group(1)!.padLeft(3, '0');
      return '#LPR-$numPart';
    }
    final cleaned = trimmed.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
    if (cleaned.length <= 4) return '#LPR-$cleaned';
    return '#LPR-${cleaned.substring(cleaned.length - 4)}';
  }

  static String severityLabelOf(int severity) => switch (severity) {
    <= 1 => 'Ringan',
    2 => 'Rendah',
    3 => 'Sedang',
    4 => 'Tinggi',
    _ => 'Darurat',
  };

  String get severityLabel => severityLabelOf(severity);

  CityReport copyWith({
    String? authorId,
    String? authorName,
    String? authorUsername,
    String? authorPhotoUrl,
    String? title,
    String? description,
    String? category,
    String? address,
    double? latitude,
    double? longitude,
    int? votes,
    List<ReportComment>? comments,
    int? commentsCount,
    ReportStatus? status,
    bool? isMine,
    bool? isAnonymous,
    bool? isPinned,
    bool? isDeleted,
    bool? isUpvoted,
    String? photoPath,
    int? severity,
    DateTime? updatedAt,
    OfficerAssignment? assignment,
  }) {
    return CityReport(
      id: id,
      authorId: authorId ?? this.authorId,
      authorName: authorName ?? this.authorName,
      authorUsername: authorUsername ?? this.authorUsername,
      authorPhotoUrl: authorPhotoUrl ?? this.authorPhotoUrl,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      votes: votes ?? this.votes,
      comments: comments ?? this.comments,
      commentsCount: commentsCount ?? this.commentsCount,
      status: status ?? this.status,
      isMine: isMine ?? this.isMine,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      isPinned: isPinned ?? this.isPinned,
      isDeleted: isDeleted ?? this.isDeleted,
      isUpvoted: isUpvoted ?? this.isUpvoted,
      photoPath: photoPath ?? this.photoPath,
      severity: severity ?? this.severity,
      assignment: assignment ?? this.assignment,
    );
  }

  Map<String, dynamic> toFirestore({DateTime? now}) {
    final updated = now ?? updatedAt ?? DateTime.now();
    final cleanPhotoUrl = isAnonymous ? null : authorPhotoUrl?.trim();
    final hasValidAuthorPhoto = cleanPhotoUrl != null &&
        cleanPhotoUrl.isNotEmpty &&
        (((cleanPhotoUrl.startsWith('https://') ||
                    cleanPhotoUrl.startsWith('http://')) &&
                cleanPhotoUrl.length <= 1000) ||
            (cleanPhotoUrl.length <= 250000 &&
                RegExp(
                  r'^data:image/(jpeg|jpg|png|webp);base64,[A-Za-z0-9+/=]+$',
                ).hasMatch(cleanPhotoUrl)));
    return {
      'id': id,
      'authorId': authorId,
      'authorName': authorName,
      if (hasValidAuthorPhoto) 'authorPhotoUrl': cleanPhotoUrl,
      'title': title,
      'description': description,
      'category': category,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'severity': severity,
      'status': status.name,
      'isAnonymous': isAnonymous,
      'isPinned': isPinned,
      'isDeleted': isDeleted,
      'votes': votes,
      'commentsCount': effectiveCommentsCount,
      if (photoPath != null && photoPath!.isNotEmpty) 'photoPath': photoPath,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updated),
      if (assignment != null) 'assignment': assignment!.toFirestore(),
    };
  }
}

class ReportComment {
  const ReportComment({
    this.id = '',
    this.authorId = '',
    required this.author,
    required this.message,
    required this.createdAt,
    this.isDeleted = false,
  });

  factory ReportComment.fromFirestore(
    Map<String, dynamic> data, {
    String? id,
  }) {
    return ReportComment(
      id: (data['id'] as String?) ?? id ?? '',
      authorId: (data['authorId'] as String?) ?? '',
      author: (data['authorName'] as String?) ??
          (data['author'] as String?) ??
          'Warga',
      message: (data['message'] as String?) ?? '',
      isDeleted: (data['isDeleted'] as bool?) ?? false,
      createdAt: parseFirestoreDateTime(data['createdAt']),
    );
  }

  final String id;
  final String authorId;
  final String author;
  final String message;
  final bool isDeleted;
  final DateTime createdAt;

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'authorId': authorId,
      'authorName': author,
      'message': message,
      'isDeleted': isDeleted,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

enum ReportStatus {
  reported('Dilaporkan'),
  inProgress('Diproses'),
  done('Selesai'),
  cannotResolve('Tidak Dapat Diselesaikan');

  const ReportStatus(this.label);

  final String label;

  static ReportStatus fromName(String? value) {
    for (final item in ReportStatus.values) {
      if (item.name == value) return item;
    }
    return ReportStatus.reported;
  }
}

/// Internal field-assignment status managed by Petugas and Operator.
/// Petugas never changes the public [ReportStatus] directly.
enum AssignmentStatus {
  pendingAcceptance('Menunggu Diterima'),
  accepted('Diterima'),
  inProgress('Dalam Pengerjaan'),
  awaitingVerification('Menunggu Verifikasi'),
  needsRevision('Perlu Revisi'),
  verified('Terverifikasi');

  const AssignmentStatus(this.label);

  final String label;

  static AssignmentStatus fromName(String? value) {
    for (final item in AssignmentStatus.values) {
      if (item.name == value) return item;
    }
    return AssignmentStatus.pendingAcceptance;
  }
}

enum AssignmentPriority {
  low('Rendah'),
  medium('Sedang'),
  high('Tinggi');

  const AssignmentPriority(this.label);

  final String label;

  static AssignmentPriority fromName(String? value) {
    for (final item in AssignmentPriority.values) {
      if (item.name == value) return item;
    }
    return AssignmentPriority.medium;
  }
}

enum OfficerWorkOutcome {
  resolved('Selesai Ditangani'),
  constrained('Kendala di Lapangan');

  const OfficerWorkOutcome(this.label);

  final String label;

  static OfficerWorkOutcome? fromName(String? value) {
    if (value == null) return null;
    for (final item in OfficerWorkOutcome.values) {
      if (item.name == value) return item;
    }
    return null;
  }
}

class OfficerAssignment {
  const OfficerAssignment({
    required this.officerId,
    required this.officerName,
    this.assignedById = '',
    required this.assignedByName,
    required this.assignedAt,
    required this.priority,
    required this.status,
    this.operatorInstruction = '',
    this.acceptedAt,
    this.startedAt,
    this.submittedAt,
    this.outcome,
    this.officerNote = '',
    this.evidencePhotoPaths = const [],
    this.revisionNote = '',
  });

  factory OfficerAssignment.fromFirestore(Map<String, dynamic> data) {
    final rawPhotos = data['evidencePhotoPaths'];
    final photoPaths = rawPhotos is List
        ? rawPhotos.whereType<String>().toList(growable: false)
        : const <String>[];
    return OfficerAssignment(
      officerId: (data['officerId'] as String?) ?? '',
      officerName: (data['officerName'] as String?) ?? 'Petugas',
      assignedById: (data['assignedById'] as String?) ?? '',
      assignedByName: (data['assignedByName'] as String?) ?? 'Operator',
      assignedAt: parseFirestoreDateTime(data['assignedAt']),
      priority: AssignmentPriority.fromName(data['priority'] as String?),
      status: AssignmentStatus.fromName(data['status'] as String?),
      operatorInstruction: (data['operatorInstruction'] as String?) ?? '',
      acceptedAt: data['acceptedAt'] == null
          ? null
          : parseFirestoreDateTime(data['acceptedAt']),
      startedAt: data['startedAt'] == null
          ? null
          : parseFirestoreDateTime(data['startedAt']),
      submittedAt: data['submittedAt'] == null
          ? null
          : parseFirestoreDateTime(data['submittedAt']),
      outcome: OfficerWorkOutcome.fromName(data['outcome'] as String?),
      officerNote: (data['officerNote'] as String?) ?? '',
      evidencePhotoPaths: photoPaths,
      revisionNote: (data['revisionNote'] as String?) ?? '',
    );
  }

  final String officerId;
  final String officerName;
  final String assignedById;
  final String assignedByName;
  final DateTime assignedAt;
  final AssignmentPriority priority;
  final AssignmentStatus status;
  final String operatorInstruction;
  final DateTime? acceptedAt;
  final DateTime? startedAt;
  final DateTime? submittedAt;
  final OfficerWorkOutcome? outcome;
  final String officerNote;
  final List<String> evidencePhotoPaths;
  final String revisionNote;

  OfficerAssignment copyWith({
    AssignmentPriority? priority,
    AssignmentStatus? status,
    String? operatorInstruction,
    DateTime? acceptedAt,
    DateTime? startedAt,
    DateTime? submittedAt,
    OfficerWorkOutcome? outcome,
    String? officerNote,
    List<String>? evidencePhotoPaths,
    String? revisionNote,
  }) {
    return OfficerAssignment(
      officerId: officerId,
      officerName: officerName,
      assignedById: assignedById,
      assignedByName: assignedByName,
      assignedAt: assignedAt,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      operatorInstruction: operatorInstruction ?? this.operatorInstruction,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      startedAt: startedAt ?? this.startedAt,
      submittedAt: submittedAt ?? this.submittedAt,
      outcome: outcome ?? this.outcome,
      officerNote: officerNote ?? this.officerNote,
      evidencePhotoPaths: evidencePhotoPaths ?? this.evidencePhotoPaths,
      revisionNote: revisionNote ?? this.revisionNote,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'officerId': officerId,
      'officerName': officerName,
      if (assignedById.isNotEmpty) 'assignedById': assignedById,
      'assignedByName': assignedByName,
      'assignedAt': Timestamp.fromDate(assignedAt),
      'priority': priority.name,
      'status': status.name,
      'operatorInstruction': operatorInstruction,
      'acceptedAt': toNullableTimestamp(acceptedAt),
      'startedAt': toNullableTimestamp(startedAt),
      'submittedAt': toNullableTimestamp(submittedAt),
      'outcome': outcome?.name,
      'officerNote': officerNote,
      'evidencePhotoPaths': List<String>.from(evidencePhotoPaths),
      'revisionNote': revisionNote,
    };
  }
}

/// Persisted log record in `assignment_logs` whenever Petugas submits
/// handling evidence and notes to Operator.
class AssignmentLog {
  const AssignmentLog({
    required this.id,
    required this.reportId,
    required this.reportTitle,
    required this.reportAddress,
    required this.officerId,
    required this.officerName,
    required this.outcome,
    required this.officerNote,
    required this.evidencePhotoPaths,
    required this.assignmentStatus,
    required this.submittedAt,
    this.verificationNote,
    this.verifiedAt,
  });

  factory AssignmentLog.fromFirestore(
    Map<String, dynamic> data, {
    String? id,
  }) {
    final rawPhotos = data['evidencePhotoPaths'];
    return AssignmentLog(
      id: (data['id'] as String?) ?? id ?? '',
      reportId: (data['reportId'] as String?) ?? '',
      reportTitle: (data['reportTitle'] as String?) ?? '',
      reportAddress: (data['reportAddress'] as String?) ?? '',
      officerId: (data['officerId'] as String?) ?? '',
      officerName: (data['officerName'] as String?) ?? 'Petugas',
      outcome:
          OfficerWorkOutcome.fromName(data['outcome'] as String?) ??
          OfficerWorkOutcome.resolved,
      officerNote: (data['officerNote'] as String?) ?? '',
      evidencePhotoPaths: rawPhotos is List
          ? rawPhotos.whereType<String>().toList(growable: false)
          : const <String>[],
      assignmentStatus: AssignmentStatus.fromName(
        data['assignmentStatus'] as String?,
      ),
      submittedAt: parseFirestoreDateTime(data['submittedAt']),
      verificationNote: data['verificationNote'] as String?,
      verifiedAt: data['verifiedAt'] == null
          ? null
          : parseFirestoreDateTime(data['verifiedAt']),
    );
  }

  final String id;
  final String reportId;
  final String reportTitle;
  final String reportAddress;
  final String officerId;
  final String officerName;
  final OfficerWorkOutcome outcome;
  final String officerNote;
  final List<String> evidencePhotoPaths;
  final AssignmentStatus assignmentStatus;
  final DateTime submittedAt;
  final String? verificationNote;
  final DateTime? verifiedAt;

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'reportId': reportId,
      'reportTitle': reportTitle,
      'reportAddress': reportAddress,
      'officerId': officerId,
      'officerName': officerName,
      'outcome': outcome.name,
      'officerNote': officerNote,
      'evidencePhotoPaths': List<String>.from(evidencePhotoPaths),
      'assignmentStatus': assignmentStatus.name,
      'submittedAt': Timestamp.fromDate(submittedAt),
      if (verificationNote != null) 'verificationNote': verificationNote,
      if (verifiedAt != null) 'verifiedAt': Timestamp.fromDate(verifiedAt!),
    };
  }

  AssignmentLog copyWith({
    AssignmentStatus? assignmentStatus,
    String? verificationNote,
    DateTime? verifiedAt,
  }) {
    return AssignmentLog(
      id: id,
      reportId: reportId,
      reportTitle: reportTitle,
      reportAddress: reportAddress,
      officerId: officerId,
      officerName: officerName,
      outcome: outcome,
      officerNote: officerNote,
      evidencePhotoPaths: evidencePhotoPaths,
      assignmentStatus: assignmentStatus ?? this.assignmentStatus,
      submittedAt: submittedAt,
      verificationNote: verificationNote ?? this.verificationNote,
      verifiedAt: verifiedAt ?? this.verifiedAt,
    );
  }
}

/// Lifecycle status of a flagged report or comment in the Moderation Queue.
enum FlagStatus {
  pending('Menunggu Tinjauan'),
  escalatedToAdmin('Dieskalasi ke Admin'),
  dismissed('Diabaikan / Aman'),
  resolved('Ditindak Admin');

  const FlagStatus(this.label);

  final String label;

  static FlagStatus fromName(String? value) {
    for (final item in FlagStatus.values) {
      if (item.name == value) return item;
    }
    return FlagStatus.pending;
  }
}

/// Violation classification assigned by Operator before escalating to Admin.
enum FlagClassification {
  spam('Spam'),
  hoax('Hoaks / Palsu'),
  inappropriate('Konten Tidak Pantas'),
  duplicate('Laporan Duplikat'),
  other('Lainnya');

  const FlagClassification(this.label);

  final String label;

  static FlagClassification fromName(String? value) {
    for (final item in FlagClassification.values) {
      if (item.name == value) return item;
    }
    return FlagClassification.other;
  }

  static FlagClassification fromReason(String reason) {
    final lower = reason.toLowerCase();
    if (lower.contains('spam')) return FlagClassification.spam;
    if (lower.contains('hoaks') || lower.contains('hoax') || lower.contains('palsu')) {
      return FlagClassification.hoax;
    }
    if (lower.contains('pantas') || lower.contains('kasar') || lower.contains('sara')) {
      return FlagClassification.inappropriate;
    }
    if (lower.contains('duplikat') || lower.contains('ganda')) {
      return FlagClassification.duplicate;
    }
    return FlagClassification.other;
  }
}

/// Persisted moderation flag record reviewed by Operator and acted on by Admin.
class ContentFlag {
  const ContentFlag({
    required this.id,
    required this.reportId,
    required this.reportTitle,
    required this.reportCategory,
    required this.reason,
    required this.reportedById,
    required this.reportedByName,
    required this.createdAt,
    this.targetType = 'report',
    this.commentId,
    this.contentPreview = '',
    this.status = FlagStatus.pending,
    this.classification = FlagClassification.other,
    this.operatorNote = '',
    this.reviewedByName,
    this.reviewedAt,
  });

  factory ContentFlag.fromFirestore(
    Map<String, dynamic> data, {
    String? id,
  }) {
    return ContentFlag(
      id: (data['id'] as String?) ?? id ?? '',
      reportId: (data['reportId'] as String?) ?? '',
      reportTitle: (data['reportTitle'] as String?) ?? '',
      reportCategory: (data['reportCategory'] as String?) ?? 'Lainnya',
      reason: (data['reason'] as String?) ?? 'Spam',
      reportedById: (data['reportedById'] as String?) ?? '',
      reportedByName: (data['reportedByName'] as String?) ?? 'Warga Kota',
      createdAt: parseFirestoreDateTime(data['createdAt']),
      targetType: (data['targetType'] as String?) ?? 'report',
      commentId: data['commentId'] as String?,
      contentPreview: (data['contentPreview'] as String?) ?? '',
      status: FlagStatus.fromName(data['status'] as String?),
      classification: FlagClassification.fromName(
        data['classification'] as String?,
      ),
      operatorNote: (data['operatorNote'] as String?) ?? '',
      reviewedByName: data['reviewedByName'] as String?,
      reviewedAt: data['reviewedAt'] == null
          ? null
          : parseFirestoreDateTime(data['reviewedAt']),
    );
  }

  final String id;
  final String reportId;
  final String reportTitle;
  final String reportCategory;
  final String reason;
  final String reportedById;
  final String reportedByName;
  final DateTime createdAt;
  final String targetType;
  final String? commentId;
  final String contentPreview;
  final FlagStatus status;
  final FlagClassification classification;
  final String operatorNote;
  final String? reviewedByName;
  final DateTime? reviewedAt;

  Map<String, dynamic> toFirestore() {
    return {
      'id': id,
      'reportId': reportId,
      'reportTitle': reportTitle,
      'reportCategory': reportCategory,
      'targetType': targetType,
      if (commentId != null && commentId!.isNotEmpty) 'commentId': commentId,
      'contentPreview': contentPreview,
      'reason': reason,
      'reportedById': reportedById,
      'reportedByName': reportedByName,
      'createdAt': Timestamp.fromDate(createdAt),
      'status': status.name,
      'classification': classification.name,
      'operatorNote': operatorNote,
      if (reviewedByName != null && reviewedByName!.isNotEmpty)
        'reviewedByName': reviewedByName,
      if (reviewedAt != null) 'reviewedAt': Timestamp.fromDate(reviewedAt!),
    };
  }

  ContentFlag copyWith({
    FlagStatus? status,
    FlagClassification? classification,
    String? operatorNote,
    String? reviewedByName,
    DateTime? reviewedAt,
  }) {
    return ContentFlag(
      id: id,
      reportId: reportId,
      reportTitle: reportTitle,
      reportCategory: reportCategory,
      reason: reason,
      reportedById: reportedById,
      reportedByName: reportedByName,
      createdAt: createdAt,
      targetType: targetType,
      commentId: commentId,
      contentPreview: contentPreview,
      status: status ?? this.status,
      classification: classification ?? this.classification,
      operatorNote: operatorNote ?? this.operatorNote,
      reviewedByName: reviewedByName ?? this.reviewedByName,
      reviewedAt: reviewedAt ?? this.reviewedAt,
    );
  }
}

