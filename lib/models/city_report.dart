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
