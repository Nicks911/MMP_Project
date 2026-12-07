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
    this.isMine = false,
    this.isAnonymous = false,
    this.isPinned = false,
    this.isUpvoted = false,
    this.photoPath,
    this.severity = 3,
    this.assignment,
  });

  final String id;
  final String title;
  final String description;
  final String category;
  final String address;
  final double latitude;
  final double longitude;
  final DateTime createdAt;
  final int votes;
  final List<ReportComment> comments;
  final ReportStatus status;
  final bool isMine;
  final bool isAnonymous;
  final bool isPinned;
  final bool isUpvoted;
  final String? photoPath;
  final int severity;
  final OfficerAssignment? assignment;

  CityReport copyWith({
    int? votes,
    List<ReportComment>? comments,
    ReportStatus? status,
    bool? isMine,
    bool? isAnonymous,
    bool? isPinned,
    bool? isUpvoted,
    String? photoPath,
    int? severity,
    OfficerAssignment? assignment,
  }) {
    return CityReport(
      id: id,
      title: title,
      description: description,
      category: category,
      address: address,
      latitude: latitude,
      longitude: longitude,
      createdAt: createdAt,
      votes: votes ?? this.votes,
      comments: comments ?? this.comments,
      status: status ?? this.status,
      isMine: isMine ?? this.isMine,
      isAnonymous: isAnonymous ?? this.isAnonymous,
      isPinned: isPinned ?? this.isPinned,
      isUpvoted: isUpvoted ?? this.isUpvoted,
      photoPath: photoPath ?? this.photoPath,
      severity: severity ?? this.severity,
      assignment: assignment ?? this.assignment,
    );
  }
}

class ReportComment {
  const ReportComment({
    required this.author,
    required this.message,
    required this.createdAt,
  });

  final String author;
  final String message;
  final DateTime createdAt;
}

enum ReportStatus {
  reported('Dilaporkan'),
  inProgress('Diproses'),
  done('Selesai'),
  cannotResolve('Tidak Dapat Diselesaikan');

  const ReportStatus(this.label);

  final String label;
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
}

enum AssignmentPriority {
  low('Rendah'),
  medium('Sedang'),
  high('Tinggi');

  const AssignmentPriority(this.label);

  final String label;
}

enum OfficerWorkOutcome {
  resolved('Selesai Ditangani'),
  constrained('Kendala di Lapangan');

  const OfficerWorkOutcome(this.label);

  final String label;
}

class OfficerAssignment {
  const OfficerAssignment({
    required this.officerId,
    required this.officerName,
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

  final String officerId;
  final String officerName;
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
}
