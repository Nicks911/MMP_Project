import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/models/city_report.dart';

void main() {
  group('Firestore model serialization', () {
    test('AppUser serializes to and from Firestore map cleanly', () {
      const user = AppUser(
        id: 'user-petugas-1',
        name: 'Dimas Wijaya',
        email: 'petugas@kotaku.id',
        role: UserRole.petugas,
        isSuspended: false,
        points: 40,
        badgesCount: 1,
      );

      final map = user.toFirestore(includeCreatedAt: true);
      expect(map['id'], 'user-petugas-1');
      expect(map['role'], 'petugas');
      expect(map['createdAt'], isA<Timestamp>());
      expect(map['updatedAt'], isA<Timestamp>());

      final decoded = AppUser.fromFirestore(map, id: 'user-petugas-1');
      expect(decoded.id, user.id);
      expect(decoded.name, user.name);
      expect(decoded.email, user.email);
      expect(decoded.role, UserRole.petugas);
      expect(decoded.isSuspended, isFalse);
      expect(decoded.points, 40);
      expect(decoded.badgesCount, 1);
    });

    test('CityReport and OfficerAssignment roundtrip through Firestore map', () {
      final now = DateTime(2026, 12, 7, 16, 0);
      final assignment = OfficerAssignment(
        officerId: 'user-petugas-1',
        officerName: 'Dimas Wijaya',
        assignedById: 'user-operator-1',
        assignedByName: 'Budi Santoso',
        assignedAt: now,
        priority: AssignmentPriority.high,
        status: AssignmentStatus.awaitingVerification,
        operatorInstruction: 'Periksa drainase.',
        acceptedAt: now.add(const Duration(minutes: 5)),
        startedAt: now.add(const Duration(minutes: 10)),
        submittedAt: now.add(const Duration(minutes: 45)),
        outcome: OfficerWorkOutcome.resolved,
        officerNote: 'Saluran sudah dibersihkan.',
        evidencePhotoPaths: const ['https://example.com/foto1.jpg'],
      );

      final report = CityReport(
        id: 'report-100',
        authorId: 'user-warga-1',
        authorName: 'Rina Pratama',
        title: 'Drainase tersumbat',
        description: 'Air meluap saat hujan.',
        category: 'Banjir & Drainase',
        address: 'Jl. Merdeka, Bandung',
        latitude: -6.9148,
        longitude: 107.6098,
        createdAt: now,
        updatedAt: now,
        votes: 5,
        comments: const [],
        commentsCount: 3,
        status: ReportStatus.inProgress,
        assignment: assignment,
      );

      final map = report.toFirestore();
      expect(map['status'], 'inProgress');
      expect(map['commentsCount'], 3);
      expect(map['assignment'], isA<Map<String, dynamic>>());

      final decoded = CityReport.fromFirestore(
        map,
        id: 'report-100',
        currentUserId: 'user-warga-1',
        isUpvoted: false,
      );
      expect(decoded.id, 'report-100');
      expect(decoded.isMine, isTrue);
      expect(decoded.status, ReportStatus.inProgress);
      expect(decoded.effectiveCommentsCount, 3);
      expect(decoded.assignment?.status, AssignmentStatus.awaitingVerification);
      expect(decoded.assignment?.outcome, OfficerWorkOutcome.resolved);
      expect(
        decoded.assignment?.evidencePhotoPaths,
        ['https://example.com/foto1.jpg'],
      );
    });

    test('AssignmentLog serializes and deserializes all required log fields', () {
      final submittedAt = DateTime(2026, 12, 7, 16, 15);
      final log = AssignmentLog(
        id: 'log-1',
        reportId: 'report-1',
        reportTitle: 'Jalan berlubang',
        reportAddress: 'Jl. Merdeka, Bandung',
        officerId: 'user-petugas-1',
        officerName: 'Dimas Wijaya',
        outcome: OfficerWorkOutcome.constrained,
        officerNote: 'Terkendala pipa PDAM.',
        evidencePhotoPaths: const ['/mock/photo.jpg'],
        assignmentStatus: AssignmentStatus.awaitingVerification,
        submittedAt: submittedAt,
      );

      final map = log.toFirestore();
      final decoded = AssignmentLog.fromFirestore(map, id: 'log-1');
      expect(decoded.reportTitle, 'Jalan berlubang');
      expect(decoded.reportAddress, 'Jl. Merdeka, Bandung');
      expect(decoded.officerName, 'Dimas Wijaya');
      expect(decoded.outcome, OfficerWorkOutcome.constrained);
      expect(decoded.officerNote, 'Terkendala pipa PDAM.');
      expect(decoded.evidencePhotoPaths, ['/mock/photo.jpg']);
      expect(decoded.submittedAt, submittedAt);
    });
  });
}
