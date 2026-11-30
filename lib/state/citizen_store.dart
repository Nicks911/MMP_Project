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
