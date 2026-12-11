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
        author: 'Dewi Lestari',
        message: 'Saya juga melihat ini tadi pagi, lubangnya makin parah.',
        createdAt: DateTime.now().subtract(const Duration(minutes: 50)),
      ),
      ReportComment(
        author: 'Rizky Ramadhan',
        message: 'Sudah diteruskan ke tim penambalan jalan.',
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
    comments: [
      ReportComment(
        author: 'Agus Setiawan',
        message: 'Terima kasih, tadi lihat petugas sudah di lokasi.',
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
    ],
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
    title: 'Sampah menumpuk di area Taman Cempaka',
    description:
        'Tempat sampah di area taman sudah penuh dan sampah mulai berserakan '
        'di sekitar bangku pengunjung.',
    category: 'Sampah',
    address: 'Taman Cempaka, Bandung',
    latitude: -6.9118,
    longitude: 107.6138,
    createdAt: DateTime.now().subtract(const Duration(hours: 8)),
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
  CityReport(
<<<<<<< HEAD
    id: 'report-7',
    authorId: 'user-warga-7',
    authorName: 'Maya Indah',
    title: 'Dahan pohon tua rapuh dan rawan tumbang',
    description:
        'Dahan pohon besar di pinggir jalan sudah mengering dan bergoyang saat angin kencang. '
        'Khawatir patah menimpa pengendara.',
    category: 'Pohon Tumbang',
    address: 'Jl. Dago No. 45, Bandung',
    latitude: -6.8912,
    longitude: 107.6105,
    createdAt: DateTime.now().subtract(const Duration(days: 3, hours: 12)),
    votes: 22,
    status: ReportStatus.inProgress,
    severity: 4,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-2',
      officerName: 'Farhan Saputra',
      assignedByName: 'Maya Kartika',
      assignedAt: DateTime.now().subtract(const Duration(days: 3, hours: 10)),
      acceptedAt: DateTime.now().subtract(const Duration(days: 3, hours: 8)),
      startedAt: DateTime.now().subtract(const Duration(days: 3, hours: 6)),
      priority: AssignmentPriority.high,
      status: AssignmentStatus.inProgress,
      operatorInstruction:
          'Lakukan pemangkasan dahan pohon rawan patah bersama tim DKLH.',
    ),
    comments: const [],
  ),
  CityReport(
    id: 'report-8',
    authorId: 'user-warga-8',
    authorName: 'Eko Prasetyo',
    title: 'Lampu PJU padam di gang pemukiman warga',
    description:
        'Lampu jalan di gang sempit padam sejak beberapa hari lalu. Kondisi gang gelap '
        'sehingga warga kurang merasa aman saat pulang malam.',
    category: 'Lampu Jalan',
    address: 'Gang Kebon Pisang, Bandung',
    latitude: -6.9198,
    longitude: 107.6182,
    createdAt: DateTime.now().subtract(const Duration(days: 4)),
    votes: 14,
    status: ReportStatus.reported,
    severity: 2,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-2',
      officerName: 'Farhan Saputra',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(days: 4, hours: 2)),
      priority: AssignmentPriority.medium,
      status: AssignmentStatus.pendingAcceptance,
      operatorInstruction:
          'Periksa jaringan kabel PJU di Gang Kebon Pisang dan ganti bohlam padam.',
    ),
    comments: const [],
  ),
  CityReport(
    id: 'report-9',
    authorId: 'user-warga-9',
    authorName: 'Dewi Lestari',
    title: 'Tumpukan sisa material galian di pinggir jalan',
    description:
        'Sisa galian tanah dan batu dibiarkan di badan jalan tanpa tanda peringatan. '
        'Mempersempit jalan dan memicu kemacetan.',
    category: 'Sampah',
    address: 'Jl. Sunda, Bandung',
    latitude: -6.9162,
    longitude: 107.6145,
    createdAt: DateTime.now().subtract(const Duration(days: 5)),
    votes: 7,
=======
    id: 'report-8',
    authorId: 'user-warga-7',
    authorName: 'Bambang Hermawan',
    title: 'Aspal mengelupas di tanjakan Cihampelas',
    description:
        'Lapisan aspal selebar 2 meter terkelupas dan berkerikil tajam sehingga '
        'ban motor sering selip saat hujan turun.',
    category: 'Jalan',
    address: 'Jl. Cihampelas, Bandung',
    latitude: -6.8935,
    longitude: 107.6050,
    createdAt: DateTime.now().subtract(const Duration(hours: 3)),
    votes: 21,
    status: ReportStatus.reported,
    severity: 4,
    comments: [
      ReportComment(
        author: 'Siti',
        message: 'Hampir terpeleset di titik ini kemarin sore.',
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
      ),
    ],
  ),
  CityReport(
    id: 'report-9',
    authorId: 'user-warga-3',
    authorName: 'Siti Rahmawati',
    title: 'Kontainer sampah pasar meluap ke bahu jalan',
    description:
        'Tumpukan sampah organik di dekat pintu timur pasar meluber hingga '
        'mengganggu arus kendaraan dan menimbulkan bau menyengat.',
    category: 'Sampah',
    address: 'Pasar Kosambi, Jl. Ahmad Yani, Bandung',
    latitude: -6.9204,
    longitude: 107.6216,
    createdAt: DateTime.now().subtract(const Duration(hours: 7)),
    votes: 16,
    status: ReportStatus.inProgress,
    severity: 3,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-2',
      officerName: 'Fajar Nugroho',
      assignedById: 'user-operator-1',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(hours: 6)),
      acceptedAt: DateTime.now().subtract(const Duration(hours: 5, minutes: 30)),
      startedAt: DateTime.now().subtract(const Duration(hours: 5)),
      submittedAt: DateTime.now().subtract(const Duration(hours: 1)),
      priority: AssignmentPriority.high,
      status: AssignmentStatus.awaitingVerification,
      operatorInstruction:
          'Kerahkan armada angkut sampah dan semprot disinfektan di bahu jalan.',
      outcome: OfficerWorkOutcome.resolved,
      officerNote:
          'Seluruh tumpukan sampah sudah diangkut menggunakan truk DLH dan '
          'area bahu jalan telah dibersihkan.',
    ),
    comments: const [],
  ),
  CityReport(
    id: 'report-10',
    authorId: 'user-warga-4',
    authorName: 'Hendra Kusuma',
    title: 'Bangku taman patah dan pagar pembatas miring',
    description:
        'Dua bangku besi di sisi selatan taman patah bagian penyangganya serta '
        'pagar besi miring ke arah jalur pejalan kaki.',
    category: 'Fasilitas Umum',
    address: 'Alun-Alun Bandung, Jl. Asia Afrika',
    latitude: -6.9218,
    longitude: 107.6070,
    createdAt: DateTime.now().subtract(const Duration(hours: 10)),
    votes: 27,
    status: ReportStatus.inProgress,
    severity: 4,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-3',
      officerName: 'Sari Wulandari',
      assignedById: 'user-operator-1',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(hours: 9)),
      acceptedAt: DateTime.now().subtract(const Duration(hours: 8, minutes: 20)),
      startedAt: DateTime.now().subtract(const Duration(hours: 7)),
      submittedAt: DateTime.now().subtract(const Duration(hours: 2)),
      priority: AssignmentPriority.medium,
      status: AssignmentStatus.awaitingVerification,
      operatorInstruction:
          'Periksa kondisi struktur bangku dan pagar, lakukan pengamanan area.',
      outcome: OfficerWorkOutcome.constrained,
      officerNote:
          'Area sudah dipasangi garis pengaman, namun penggantian rangka besi '
          'harus menunggu pengadaan suku cadang dari bidang pertamanan.',
    ),
    comments: const [],
  ),
  CityReport(
    id: 'report-11',
    authorId: 'user-warga-5',
    authorName: 'Nadia Putri',
    title: 'Pohon besar miring rawan tumbang ke jalur utama',
    description:
        'Akar pohon angsana di tepi trotoar terangkat dan batang condong ke '
        'tengah jalan, berisiko tumbang saat angin kencang.',
    category: 'Pohon Tumbang',
    address: 'Jl. Ir. H. Juanda (Dago), Bandung',
    latitude: -6.8986,
    longitude: 107.6129,
    createdAt: DateTime.now().subtract(const Duration(hours: 14)),
    votes: 34,
    status: ReportStatus.reported,
    severity: 5,
    comments: [
      ReportComment(
        author: 'Bambang',
        message: 'Mohon prioritas darurat, lalu lintas Dago sangat padat.',
        createdAt: DateTime.now().subtract(const Duration(hours: 8)),
      ),
    ],
  ),
  CityReport(
    id: 'report-12',
    authorId: 'user-warga-2',
    authorName: 'Agus Setiawan',
    title: 'Penutup manhole jalan amblas dan bergeser',
    description:
        'Penutup besi saluran di tengah lajur kiri turun sekitar 10 cm dan '
        'menimbulkan bunyi keras setiap kali dilindas kendaraan.',
    category: 'Jalan',
    address: 'Jl. Buah Batu No. 88, Bandung',
    latitude: -6.9422,
    longitude: 107.6258,
    createdAt: DateTime.now().subtract(const Duration(hours: 18)),
    votes: 11,
    status: ReportStatus.inProgress,
    severity: 3,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-2',
      officerName: 'Fajar Nugroho',
      assignedById: 'user-operator-1',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(hours: 15)),
      acceptedAt: DateTime.now().subtract(const Duration(hours: 14)),
      startedAt: DateTime.now().subtract(const Duration(hours: 12)),
      priority: AssignmentPriority.medium,
      status: AssignmentStatus.inProgress,
      operatorInstruction:
          'Pasang rambu pengaman dan perbaiki dudukan penutup manhole.',
    ),
    comments: const [],
  ),
  CityReport(
    id: 'report-13',
    authorId: 'user-warga-7',
    authorName: 'Bambang Hermawan',
    title: 'Luapan air selokan di simpang Soekarno-Hatta',
    description:
        'Air selokan meluap ke jalur lambat setiap hujan deras karena endapan '
        'sedimen cukup tebal di gorong-gorong.',
    category: 'Banjir & Drainase',
    address: 'Jl. Soekarno-Hatta, Bandung',
    latitude: -6.9455,
    longitude: 107.6410,
    createdAt: DateTime.now().subtract(const Duration(days: 2, hours: 6)),
    votes: 29,
    status: ReportStatus.done,
    severity: 4,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-3',
      officerName: 'Sari Wulandari',
      assignedById: 'user-operator-1',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(days: 2, hours: 4)),
      acceptedAt: DateTime.now().subtract(const Duration(days: 2, hours: 2)),
      startedAt: DateTime.now().subtract(const Duration(days: 2)),
      submittedAt: DateTime.now().subtract(const Duration(days: 1, hours: 10)),
      priority: AssignmentPriority.high,
      status: AssignmentStatus.verified,
      operatorInstruction:
          'Lakukan pengerukan sedimen dan normalisasi saluran simpang.',
      outcome: OfficerWorkOutcome.resolved,
      officerNote:
          'Sedimen sepanjang 15 meter telah dikeruk dan aliran drainase kembali lancar.',
    ),
    comments: const [],
  ),
  CityReport(
    id: 'report-14',
    authorId: 'user-warga-4',
    authorName: 'Hendra Kusuma',
    title: 'Tiga tiang lampu PJU berkedip dan padam di Pasteur',
    description:
        'Penerangan jalan umum di jalur menuju gerbang tol berkedip-kedip lalu '
        'padam total setelah pukul 20.00 WIB.',
    category: 'Lampu Jalan',
    address: 'Jl. Dr. Djunjunan (Pasteur), Bandung',
    latitude: -6.8950,
    longitude: 107.5890,
    createdAt: DateTime.now().subtract(const Duration(days: 5)),
    votes: 14,
    status: ReportStatus.reported,
    severity: 3,
    comments: const [],
  ),
  CityReport(
    id: 'report-15',
    authorId: 'user-warga-3',
    authorName: 'Siti Rahmawati',
    title: 'Tumpukan karung puing dibuang di trotoar Braga',
    description:
        'Beberapa karung berisi puing bangunan diletakkan sembarangan di tepi '
        'trotoar sehingga menghalangi pejalan kaki.',
    category: 'Sampah',
    address: 'Jl. Braga Selatan, Bandung',
    latitude: -6.9178,
    longitude: 107.6095,
    createdAt: DateTime.now().subtract(const Duration(hours: 9)),
    votes: 8,
>>>>>>> 43d09162e750c9a8edea51f46da30d423c0578f2
    status: ReportStatus.inProgress,
    severity: 3,
    assignment: OfficerAssignment(
      officerId: 'user-petugas-3',
<<<<<<< HEAD
      officerName: 'Rizky Ramadhan',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(days: 5, hours: 2)),
      acceptedAt: DateTime.now().subtract(const Duration(days: 5, hours: 1)),
      priority: AssignmentPriority.medium,
      status: AssignmentStatus.accepted,
      operatorInstruction:
          'Koordinasikan pengangkutan sisa galian tanah dengan pihak pelaksana.',
=======
      officerName: 'Sari Wulandari',
      assignedById: 'user-operator-1',
      assignedByName: 'Budi Santoso',
      assignedAt: DateTime.now().subtract(const Duration(hours: 5)),
      acceptedAt: DateTime.now().subtract(const Duration(hours: 4)),
      priority: AssignmentPriority.low,
      status: AssignmentStatus.accepted,
      operatorInstruction:
          'Koordinasikan pengangkutan puing dan pastikan trotoar bebas hambatan.',
>>>>>>> 43d09162e750c9a8edea51f46da30d423c0578f2
    ),
    comments: const [],
  ),
];
