import 'package:flutter/material.dart';

import '../models/city_report.dart';

/// Shared visual styling for public report statuses (chips, map markers, legends).
extension ReportStatusStyle on ReportStatus {
  Color get color => switch (this) {
    ReportStatus.reported => const Color(0xFF64748B),
    ReportStatus.inProgress => const Color(0xFFF59E0B),
    ReportStatus.done => const Color(0xFF16A34A),
    ReportStatus.cannotResolve => const Color(0xFFDC2626),
  };
}

/// Icon used for a report category on cards and map markers.
IconData reportCategoryIcon(String category) {
  return switch (category) {
    'Jalan' => Icons.add_road_rounded,
    'Sampah' => Icons.delete_outline_rounded,
    'Banjir & Drainase' => Icons.water_drop_outlined,
    'Lampu Jalan' => Icons.lightbulb_outline_rounded,
    'Fasilitas Umum' => Icons.apartment_rounded,
    'Pohon Tumbang' => Icons.park_outlined,
    _ => Icons.report_problem_outlined,
  };
}
