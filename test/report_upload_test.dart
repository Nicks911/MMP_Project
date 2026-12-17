import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/models/city_report.dart';
import 'package:mmp_project/services/firestore_repository.dart';
import 'package:mmp_project/state/citizen_store.dart';

class _FakeFirestoreRepository implements FirestoreRepository {
  _FakeFirestoreRepository({this.onCreateReport});

  final Future<String> Function(CityReport report)? onCreateReport;
  final List<CityReport> savedReports = [];
  final StreamController<List<CityReport>> _reportsController =
      StreamController<List<CityReport>>.broadcast();
  int _nextId = 1;

  @override
  String newReportId() => 'fs-report-${_nextId++}';

  @override
  Future<String> createReport(CityReport report) async {
    if (onCreateReport != null) {
      return onCreateReport!(report);
    }
    savedReports.add(report);
    _reportsController.add(List.unmodifiable(savedReports));
    return report.id;
  }

  @override
  Stream<List<CityReport>> watchReports({String? currentUserId}) =>
      _reportsController.stream;

  @override
  Future<Set<String>> fetchUpvotedReportIds({
    required List<String> reportIds,
    required String userId,
  }) async =>
      const {};

  @override
  Future<({int reports, int users})> seedDemoDataToFirestore({
    required List<AppUser> users,
    required List<CityReport> reports,
    String? currentUserId,
    bool isAdmin = false,
  }) async =>
      (users: 0, reports: 0);

  Future<void> dispose() => _reportsController.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Firestore report upload flow', () {
    test('uploads report to Firestore with author photo and inline data URI', () async {
      final repo = _FakeFirestoreRepository();
      final store = CitizenStore(useFirebase: true, repository: repo);
      store.syncSession(
        userId: 'uid-rina',
        userName: 'Rina Pratama',
        userPhotoUrl: 'https://lh3.googleusercontent.com/rina.jpg',
        firebaseSession: true,
      );

      final result = await store.submitReportAsync(
        title: 'Jalan amblas di persimpangan',
        description: 'Permukaan jalan turun sekitar 15 cm sejak hujan deras.',
        category: 'Jalan',
        address: 'Jl. Dago No. 12, Bandung',
        latitude: -6.8901,
        longitude: 107.6132,
        photoPath: 'data:image/jpeg;base64,/9j/4AAQSkZJRg==',
        isAnonymous: false,
        severity: 4,
      );

      expect(result.success, isTrue);
      expect(result.syncedToFirestore, isTrue);
      expect(result.savedOffline, isFalse);
      expect(repo.savedReports, hasLength(1));

      final saved = repo.savedReports.single;
      expect(saved.id, 'fs-report-1');
      expect(saved.authorId, 'uid-rina');
      expect(saved.authorName, 'Rina Pratama');
      expect(saved.authorPhotoUrl, 'https://lh3.googleusercontent.com/rina.jpg');
      expect(saved.photoPath, 'data:image/jpeg;base64,/9j/4AAQSkZJRg==');
      expect(saved.status, ReportStatus.reported);
      expect(store.reports.any((r) => r.id == 'fs-report-1'), isTrue);

      final firestoreMap = saved.toFirestore();
      expect(
        firestoreMap['authorPhotoUrl'],
        'https://lh3.googleusercontent.com/rina.jpg',
      );
      expect(
        firestoreMap['photoPath'],
        'data:image/jpeg;base64,/9j/4AAQSkZJRg==',
      );

      store.dispose();
      await repo.dispose();
    });

    test('omits author identity and photoUrl when uploaded anonymously', () async {
      final repo = _FakeFirestoreRepository();
      final store = CitizenStore(useFirebase: true, repository: repo);
      store.syncSession(
        userId: 'uid-rina',
        userName: 'Rina Pratama',
        userPhotoUrl: 'https://lh3.googleusercontent.com/rina.jpg',
        firebaseSession: true,
      );

      final result = await store.submitReportAsync(
        title: 'Lampu PJU mati total',
        description: 'Area jalan gelap total dan rawan kecelakaan malam hari.',
        category: 'Lampu Jalan',
        address: 'Jl. Cipaganti, Bandung',
        latitude: -6.893,
        longitude: 107.603,
        photoPath: '/local/photo.jpg',
        isAnonymous: true,
        severity: 3,
      );

      expect(result.success, isTrue);
      final saved = repo.savedReports.single;
      expect(saved.isAnonymous, isTrue);
      expect(saved.authorName, 'Warga Anonim');
      expect(saved.authorPhotoUrl, isNull);
      expect(saved.toFirestore().containsKey('authorPhotoUrl'), isFalse);

      store.dispose();
      await repo.dispose();
    });

    test('returns clear error and keeps feed clean when Firestore rejects write', () async {
      final repo = _FakeFirestoreRepository(
        onCreateReport: (_) async {
          throw FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
            message: 'Missing or insufficient permissions.',
          );
        },
      );
      final store = CitizenStore(useFirebase: true, repository: repo);
      store.syncSession(
        userId: 'uid-rina',
        userName: 'Rina Pratama',
        firebaseSession: true,
      );

      final result = await store.submitReportAsync(
        title: 'Drainase tersumbat parah',
        description: 'Air meluap ke badan jalan setiap kali hujan turun.',
        category: 'Banjir & Drainase',
        address: 'Jl. Braga, Bandung',
        latitude: -6.9175,
        longitude: 107.6092,
        photoPath: '/local/photo.jpg',
        isAnonymous: false,
        severity: 4,
      );

      expect(result.success, isFalse);
      expect(result.syncedToFirestore, isFalse);
      expect(result.errorMessage, contains('Izin ditolak'));
      expect(result.errorMessage, isNot(contains('Firestore')));
      expect(store.reports.any((r) => r.id == 'fs-report-1'), isFalse);

      store.dispose();
      await repo.dispose();
    });

    test('queues report while offline and syncs to Firestore later', () async {
      final repo = _FakeFirestoreRepository();
      final store = CitizenStore(useFirebase: true, repository: repo);
      store.syncSession(
        userId: 'uid-rina',
        userName: 'Rina Pratama',
        firebaseSession: true,
      );
      store.toggleOfflineMode();

      final result = await store.submitReportAsync(
        title: 'Sampah menumpuk di sudut pasar',
        description: 'Kontainer penuh dan menimbulkan bau menyengat.',
        category: 'Sampah',
        address: 'Pasar Baru, Bandung',
        latitude: -6.917,
        longitude: 107.603,
        photoPath: '/local/offline.jpg',
        isAnonymous: false,
        severity: 3,
      );

      expect(result.success, isTrue);
      expect(result.savedOffline, isTrue);
      expect(store.pendingSyncCount, 1);
      expect(repo.savedReports, isEmpty);

      final synced = await store.syncOfflineReports();
      expect(synced, 1);
      expect(store.pendingSyncCount, 0);
      expect(repo.savedReports, hasLength(1));

      store.dispose();
      await repo.dispose();
    });

    test('sanitizeReportPhoto allows valid data URIs and rejects oversized garbage', () {
      expect(
        FirestoreRepository.sanitizeReportPhoto('data:image/jpeg;base64,ABCD1234='),
        'data:image/jpeg;base64,ABCD1234=',
      );
      expect(
        FirestoreRepository.sanitizeReportPhoto('https://example.com/img.jpg'),
        'https://example.com/img.jpg',
      );
      expect(
        FirestoreRepository.sanitizeReportPhoto('x' * 2000),
        isNull,
      );
      expect(
        FirestoreRepository.sanitizeReportPhoto(
          'data:image/jpeg;base64,${'A' * 260000}',
        ),
        isNull,
      );
    });

    test('AppUser serializes valid http(s) photoUrl cleanly', () {
      const user = AppUser(
        id: 'uid-1',
        name: 'Rina Pratama',
        email: 'rina@example.com',
        role: UserRole.warga,
        photoUrl: 'https://lh3.googleusercontent.com/avatar.jpg',
      );
      final map = user.toFirestore(includeCreatedAt: true);
      expect(map['photoUrl'], 'https://lh3.googleusercontent.com/avatar.jpg');
      final decoded = AppUser.fromFirestore(map, id: 'uid-1');
      expect(decoded.photoUrl, 'https://lh3.googleusercontent.com/avatar.jpg');
    });
  });
}
