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

  factory ReportDraft.fromJson(Map<String, dynamic> json) {
    return ReportDraft(
      title: (json['title'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'Jalan',
      address: (json['address'] as String?) ?? '',
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      photoPath: json['photoPath'] as String?,
      severity: ((json['severity'] as num?)?.toInt() ?? 3).clamp(1, 5),
      isAnonymous: (json['isAnonymous'] as bool?) ?? false,
    );
  }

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

  Map<String, dynamic> toJson() => {
    'title': title,
    'description': description,
    'category': category,
    'address': address,
    if (latitude != null) 'latitude': latitude,
    if (longitude != null) 'longitude': longitude,
    if (photoPath != null) 'photoPath': photoPath,
    'severity': severity,
    'isAnonymous': isAnonymous,
  };
}
