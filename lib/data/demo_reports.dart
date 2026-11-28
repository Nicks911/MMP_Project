import '../models/city_report.dart';

final demoReports = <CityReport>[
  CityReport(
    id: 'report-1',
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
    id: 'report-2',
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
    comments: const [],
  ),
  CityReport(
    id: 'report-5',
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
    comments: const [],
  ),
];
