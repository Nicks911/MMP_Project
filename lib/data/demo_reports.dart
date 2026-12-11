import '../models/city_report.dart';

final demoReports = <CityReport>[
  CityReport(
    id: 'report-1',
    authorId: 'user-warga-1',
    authorName: 'Rina Pratama',
    title: 'Jalan berlubang di dekat taman',
    description:
        'Ada beberapa lubang cukup dalam di sisi jalan. Pengendara motor '
        'sering menghindar mendadak, terutama saat malam hari.',
    category: 'Jalan',
    address: 'Jl. Merdeka, Bandung',
    latitude: -6.9148,
    longitude: 107.6098,
    createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    votes: 24,
    status: ReportStatus.inProgress,
    isMine: true,
    severity: 4,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-1',
      officerName: 'Dimas Wijaya',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(minutes: 45)),
      priority: AssignmentPriority.high,
      status: AssignmentStatus.pendingAcceptance,
      operatorInstruction:
          'Periksa kedalaman lubang di Jl. Merdeka dekat taman, pasang pembatas '
          'aman sementara dan lakukan penambalan aspal.',
    ),
    comments: [
      ReportComment(
        author: 'Dewi',
        message: 'Saya juga melihat ini tadi pagi.',
        createdAt: DateTime.now().subtract(const Duration(minutes: 50)),
      ),
      ReportComment(
        author: 'Rizky',
        message: 'Semoga cepat diperbaiki.',
        createdAt: DateTime.now().subtract(const Duration(minutes: 20)),
      ),
    ],
  ),
  CityReport(
    id: 'report-6',
    authorId: 'user-warga-2',
    authorName: 'Agus Setiawan',
    title: 'Saluran air tersumbat sampah plastik',
    description:
        'Mulut drainase di pinggir jalan tertutup tumpukan plastik dan daun '
        'kering sehingga air mulai meluap saat hujan ringan.',
    category: 'Banjir & Drainase',
    address: 'Jl. Braga, Bandung',
    latitude: -6.9175,
    longitude: 107.6092,
    createdAt: DateTime.now().subtract(const Duration(hours: 6)),
    votes: 15,
    status: ReportStatus.inProgress,
    severity: 4,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-1',
      officerName: 'Dimas Wijaya',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(hours: 4)),
      acceptedAt: DateTime.now().subtract(const Duration(hours: 3, minutes: 40)),
      startedAt: DateTime.now().subtract(const Duration(hours: 3)),
      submittedAt: DateTime.now().subtract(const Duration(hours: 1, minutes: 30)),
      priority: AssignmentPriority.high,
      status: AssignmentStatus.needsRevision,
      operatorInstruction:
          'Bersihkan sumbatan pada mulut gorong-gorong dan pastikan aliran air lancar.',
      outcome: OfficerWorkOutcome.resolved,
      officerNote:
          'Sampah plastik dan endapan lumpur di mulut saluran telah diangkat.',
      revisionNote:
          'Foto bukti terlalu jauh dan gelap. Mohon unggah foto jarak dekat '
          'yang memperlihatkan aliran saluran setelah dibersihkan.',
    ),
    comments: const [],
  ),
  CityReport(
    id: 'report-7',
    authorId: 'user-warga-2',
    authorName: 'Agus Setiawan',
    title: 'Dahan pohon patah menghalangi jalur sepeda',
    description:
        'Dahan pohon besar patah setelah angin kencang dan menutupi sebagian '
        'jalur sepeda serta trotoar di depan gedung perkantoran.',
    category: 'Pohon Tumbang',
    address: 'Jl. Diponegoro, Bandung',
    latitude: -6.9024,
    longitude: 107.6187,
    createdAt: DateTime.now().subtract(const Duration(days: 4)),
    votes: 19,
    status: ReportStatus.inProgress,
    severity: 4,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-1',
      officerName: 'Dimas Wijaya',
      assignedById: 'user-operator-1',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(days: 3, hours: 10)),
      acceptedAt: DateTime.now().subtract(const Duration(days: 3, hours: 8)),
      startedAt: DateTime.now().subtract(const Duration(days: 3, hours: 6)),
      submittedAt: DateTime.now().subtract(const Duration(days: 3, hours: 2)),
      priority: AssignmentPriority.high,
      status: AssignmentStatus.awaitingVerification,
      operatorInstruction:
          'Potong dahan yang patah, bersihkan jalur sepeda, dan kirim foto '
          'bukti lokasi setelah aman dilalui.',
      outcome: OfficerWorkOutcome.resolved,
      officerNote:
          'Dahan pohon sudah dipotong rapi dan diangkut ke truk dinas. Jalur '
          'sepeda serta trotoar sudah bersih dan aman dilalui.',
    ),
    comments: const [],
  ),
  CityReport(
    id: 'report-2',
    authorId: 'user-warga-3',
    authorName: 'Siti Rahmawati',
    title: 'Sampah menumpuk di taman kota',
    description:
        'Tempat sampah di area taman sudah penuh dan sampah mulai berserakan '
        'di sekitar bangku.',
    category: 'Sampah',
    address: 'Taman Cempaka, Bandung',
    latitude: -6.9118,
    longitude: 107.6138,
    createdAt: DateTime.now().subtract(const Duration(hours: 5)),
    votes: 18,
    status: ReportStatus.reported,
    severity: 2,
    comments: const [],
  ),
  CityReport(
    id: 'report-3',
    authorId: 'user-warga-4',
    authorName: 'Hendra Kusuma',
    title: 'Genangan air setelah hujan',
    description:
        'Air menggenang di persimpangan dan menutup sebagian jalur pejalan '
        'kaki. Mohon diperiksa saluran airnya.',
    category: 'Banjir & Drainase',
    address: 'Jl. Anggrek, Bandung',
    latitude: -6.9181,
    longitude: 107.6068,
    createdAt: DateTime.now().subtract(const Duration(days: 1)),
    votes: 31,
    status: ReportStatus.reported,
    isPinned: true,
    severity: 5,
    comments: const [],
  ),
  CityReport(
    id: 'report-4',
    authorId: 'user-warga-5',
    authorName: 'Nadia Putri',
    title: 'Lampu jalan tidak menyala',
    description:
        'Dua lampu jalan di dekat halte mati sejak beberapa hari lalu, '
        'membuat area cukup gelap pada malam hari.',
    category: 'Lampu Jalan',
    address: 'Halte Sukajadi, Bandung',
    latitude: -6.9079,
    longitude: 107.6152,
    createdAt: DateTime.now().subtract(const Duration(days: 2)),
    votes: 12,
    status: ReportStatus.done,
    severity: 3,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-1',
      officerName: 'Dimas Wijaya',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(days: 2)),
      acceptedAt: DateTime.now().subtract(const Duration(days: 1, hours: 22)),
      startedAt: DateTime.now().subtract(const Duration(days: 1, hours: 20)),
      submittedAt: DateTime.now().subtract(const Duration(days: 1, hours: 18)),
      priority: AssignmentPriority.medium,
      status: AssignmentStatus.verified,
      operatorInstruction:
          'Cek panel listrik dan ganti lampu PJU yang padam di area halte.',
      outcome: OfficerWorkOutcome.resolved,
      officerNote:
          'Dua unit lampu PJU diganti modul LED baru dan diuji menyala normal.',
    ),
    comments: const [],
  ),
  CityReport(
    id: 'report-5',
    authorId: 'user-warga-6',
    authorName: 'Warga Anonim',
    isAnonymous: true,
    title: 'Trotoar rusak dan sulit dilewati',
    description:
        'Permukaan trotoar terangkat di beberapa bagian sehingga sulit '
        'dilewati kursi roda dan stroller.',
    category: 'Fasilitas Umum',
    address: 'Jl. Asia Afrika, Bandung',
    latitude: -6.9215,
    longitude: 107.6071,
    createdAt: DateTime.now().subtract(const Duration(days: 3)),
    votes: 9,
    status: ReportStatus.cannotResolve,
    severity: 3,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-1',
      officerName: 'Dimas Wijaya',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(days: 3)),
      acceptedAt: DateTime.now().subtract(const Duration(days: 2, hours: 20)),
      startedAt: DateTime.now().subtract(const Duration(days: 2, hours: 18)),
      submittedAt: DateTime.now().subtract(const Duration(days: 2, hours: 15)),
      priority: AssignmentPriority.low,
      status: AssignmentStatus.verified,
      operatorInstruction: 'Periksa kerusakan struktur trotoar di lokasi.',
      outcome: OfficerWorkOutcome.constrained,
      officerNote:
          'Kerusakan dipicu galian utilitas bawah tanah berizin; perbaikan '
          'permanen menunggu kontraktor utilitas selesai bekerja.',
    ),
    comments: const [],
  ),
];
