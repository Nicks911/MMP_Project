/**
 * Seed initial Firebase Auth users and Cloud Firestore documents for KotaKu Lapor
 * (project: mmpkotaku, database: (default)).
 *
 * Usage:
 *   1. Download a Service Account key JSON from Firebase Console:
 *      Project Settings -> Service accounts -> Generate new private key
 *   2. Save it outside git (e.g. ./service-account.json) and run:
 *      npm install firebase-admin --no-save
 *      set GOOGLE_APPLICATION_CREDENTIALS=service-account.json
 *      node tool/seed_firestore.mjs
 */

import { initializeApp, applicationDefault } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';

initializeApp({
  credential: applicationDefault(),
  projectId: 'mmpkotaku',
});

const auth = getAuth();
const db = getFirestore();

const now = Date.now();
const minutesAgo = (m) => Timestamp.fromMillis(now - m * 60 * 1000);
const hoursAgo = (h) => Timestamp.fromMillis(now - h * 3600 * 1000);
const daysAgo = (d) => Timestamp.fromMillis(now - d * 86400 * 1000);

const demoUsers = [
  {
    uid: 'user-warga-1',
    name: 'Rina Pratama',
    email: 'warga@kotaku.id',
    password: 'Warga#2026',
    role: 'warga',
    isSuspended: false,
    suspendedReason: null,
    points: 120,
    badgesCount: 2,
  },
  {
    uid: 'user-operator-1',
    name: 'Budi Santoso',
    email: 'operator@kotaku.id',
    password: 'Operator#2026',
    role: 'operator',
    isSuspended: false,
    suspendedReason: null,
    points: 0,
    badgesCount: 0,
  },
  {
    uid: 'user-petugas-1',
    name: 'Dimas Wijaya',
    email: 'petugas@kotaku.id',
    password: 'Petugas#2026',
    role: 'petugas',
    isSuspended: false,
    suspendedReason: null,
    points: 0,
    badgesCount: 0,
  },
  {
    uid: 'user-admin-1',
    name: 'Andi Kusuma',
    email: 'admin@kotaku.id',
    password: 'Admin#2026',
    role: 'admin',
    isSuspended: false,
    suspendedReason: null,
    points: 0,
    badgesCount: 0,
  },
  {
    uid: 'user-warga-suspended',
    name: 'Siti Rahma',
    email: 'suspended@kotaku.id',
    password: 'Warga#2026',
    role: 'warga',
    isSuspended: true,
    suspendedReason:
      'Akun dinonaktifkan sementara oleh Admin karena pelanggaran aturan forum.',
    points: 0,
    badgesCount: 0,
  },
];

async function upsertAuthUser(u) {
  try {
    await auth.getUser(u.uid);
    await auth.updateUser(u.uid, {
      email: u.email,
      password: u.password,
      displayName: u.name,
      disabled: false,
    });
  } catch (err) {
    if (err.code === 'auth/user-not-found') {
      await auth.createUser({
        uid: u.uid,
        email: u.email,
        password: u.password,
        displayName: u.name,
        emailVerified: true,
      });
    } else {
      throw err;
    }
  }
}

async function seed() {
  console.log('Seeding Firebase Auth & Firestore users...');
  for (const u of demoUsers) {
    await upsertAuthUser(u);
    await db.collection('users').doc(u.uid).set({
      id: u.uid,
      name: u.name,
      email: u.email,
      role: u.role,
      isSuspended: u.isSuspended,
      suspendedReason: u.suspendedReason,
      points: u.points,
      badgesCount: u.badgesCount,
      createdAt: daysAgo(7),
      updatedAt: Timestamp.now(),
    });
  }

  console.log('Seeding Firestore reports, comments & assignment_logs...');
  const reports = [
    {
      id: 'report-1',
      authorId: 'user-warga-1',
      authorName: 'Rina Pratama',
      title: 'Jalan berlubang di dekat taman',
      description:
        'Ada beberapa lubang cukup dalam di sisi jalan. Pengendara motor sering menghindar mendadak, terutama saat malam hari.',
      category: 'Jalan',
      address: 'Jl. Merdeka, Bandung',
      latitude: -6.9148,
      longitude: 107.6098,
      severity: 4,
      status: 'inProgress',
      isAnonymous: false,
      isPinned: false,
      isDeleted: false,
      votes: 24,
      commentsCount: 2,
      createdAt: hoursAgo(2),
      updatedAt: minutesAgo(45),
      assignment: {
        officerId: 'user-petugas-1',
        officerName: 'Dimas Wijaya',
        assignedById: 'user-operator-1',
        assignedByName: 'Budi Santoso',
        assignedAt: minutesAgo(45),
        priority: 'high',
        status: 'pendingAcceptance',
        operatorInstruction:
          'Periksa kedalaman lubang di Jl. Merdeka dekat taman, pasang pembatas aman sementara dan lakukan penambalan aspal.',
        acceptedAt: null,
        startedAt: null,
        submittedAt: null,
        outcome: null,
        officerNote: '',
        evidencePhotoPaths: [],
        revisionNote: '',
      },
      comments: [
        {
          id: 'comment-1',
          authorId: 'user-warga-1',
          authorName: 'Dewi',
          message: 'Saya juga melihat ini tadi pagi.',
          isDeleted: false,
          createdAt: minutesAgo(50),
        },
        {
          id: 'comment-2',
          authorId: 'user-warga-1',
          authorName: 'Rizky',
          message: 'Semoga cepat diperbaiki.',
          isDeleted: false,
          createdAt: minutesAgo(20),
        },
      ],
    },
    {
      id: 'report-6',
      authorId: 'user-warga-1',
      authorName: 'Warga Kota',
      title: 'Saluran air tersumbat sampah plastik',
      description:
        'Mulut drainase di pinggir jalan tertutup tumpukan plastik dan daun kering sehingga air mulai meluap saat hujan ringan.',
      category: 'Banjir & Drainase',
      address: 'Jl. Braga, Bandung',
      latitude: -6.9175,
      longitude: 107.6092,
      severity: 4,
      status: 'inProgress',
      isAnonymous: false,
      isPinned: false,
      isDeleted: false,
      votes: 15,
      commentsCount: 0,
      createdAt: hoursAgo(6),
      updatedAt: minutesAgo(90),
      assignment: {
        officerId: 'user-petugas-1',
        officerName: 'Dimas Wijaya',
        assignedById: 'user-operator-1',
        assignedByName: 'Budi Santoso',
        assignedAt: hoursAgo(4),
        acceptedAt: minutesAgo(220),
        startedAt: hoursAgo(3),
        submittedAt: minutesAgo(90),
        priority: 'high',
        status: 'needsRevision',
        operatorInstruction:
          'Bersihkan sumbatan pada mulut gorong-gorong dan pastikan aliran air lancar.',
        outcome: 'resolved',
        officerNote:
          'Sampah plastik dan endapan lumpur di mulut saluran telah diangkat.',
        evidencePhotoPaths: [],
        revisionNote:
          'Foto bukti terlalu jauh dan gelap. Mohon unggah foto jarak dekat yang memperlihatkan aliran saluran setelah dibersihkan.',
      },
      comments: [],
    },
    {
      id: 'report-2',
      authorId: 'user-warga-1',
      authorName: 'Warga Kota',
      title: 'Sampah menumpuk di taman kota',
      description:
        'Tempat sampah di area taman sudah penuh dan sampah mulai berserakan di sekitar bangku.',
      category: 'Sampah',
      address: 'Taman Cempaka, Bandung',
      latitude: -6.9118,
      longitude: 107.6138,
      severity: 2,
      status: 'reported',
      isAnonymous: false,
      isPinned: false,
      isDeleted: false,
      votes: 18,
      commentsCount: 0,
      createdAt: hoursAgo(5),
      updatedAt: hoursAgo(5),
      comments: [],
    },
    {
      id: 'report-3',
      authorId: 'user-warga-1',
      authorName: 'Warga Kota',
      title: 'Genangan air setelah hujan',
      description:
        'Air menggenang di persimpangan dan menutup sebagian jalur pejalan kaki. Mohon diperiksa saluran airnya.',
      category: 'Banjir & Drainase',
      address: 'Jl. Anggrek, Bandung',
      latitude: -6.9181,
      longitude: 107.6068,
      severity: 5,
      status: 'reported',
      isAnonymous: false,
      isPinned: true,
      isDeleted: false,
      votes: 31,
      commentsCount: 0,
      createdAt: daysAgo(1),
      updatedAt: daysAgo(1),
      comments: [],
    },
    {
      id: 'report-4',
      authorId: 'user-warga-1',
      authorName: 'Warga Kota',
      title: 'Lampu jalan tidak menyala',
      description:
        'Dua lampu jalan di dekat halte mati sejak beberapa hari lalu, membuat area cukup gelap pada malam hari.',
      category: 'Lampu Jalan',
      address: 'Halte Sukajadi, Bandung',
      latitude: -6.9079,
      longitude: 107.6152,
      severity: 3,
      status: 'done',
      isAnonymous: false,
      isPinned: false,
      isDeleted: false,
      votes: 12,
      commentsCount: 0,
      createdAt: daysAgo(2),
      updatedAt: hoursAgo(42),
      assignment: {
        officerId: 'user-petugas-1',
        officerName: 'Dimas Wijaya',
        assignedById: 'user-operator-1',
        assignedByName: 'Budi Santoso',
        assignedAt: daysAgo(2),
        acceptedAt: hoursAgo(46),
        startedAt: hoursAgo(44),
        submittedAt: hoursAgo(42),
        priority: 'medium',
        status: 'verified',
        operatorInstruction:
          'Cek panel listrik dan ganti lampu PJU yang padam di area halte.',
        outcome: 'resolved',
        officerNote:
          'Dua unit lampu PJU diganti modul LED baru dan diuji menyala normal.',
        evidencePhotoPaths: ['https://example.com/evidence/pju-sukajadi.jpg'],
        revisionNote: '',
      },
      comments: [],
    },
    {
      id: 'report-5',
      authorId: 'user-warga-1',
      authorName: 'Warga Kota',
      title: 'Trotoar rusak dan sulit dilewati',
      description:
        'Permukaan trotoar terangkat di beberapa bagian sehingga sulit dilewati kursi roda dan stroller.',
      category: 'Fasilitas Umum',
      address: 'Jl. Asia Afrika, Bandung',
      latitude: -6.9215,
      longitude: 107.6071,
      severity: 3,
      status: 'cannotResolve',
      isAnonymous: false,
      isPinned: false,
      isDeleted: false,
      votes: 9,
      commentsCount: 0,
      createdAt: daysAgo(3),
      updatedAt: hoursAgo(63),
      assignment: {
        officerId: 'user-petugas-1',
        officerName: 'Dimas Wijaya',
        assignedById: 'user-operator-1',
        assignedByName: 'Budi Santoso',
        assignedAt: daysAgo(3),
        acceptedAt: hoursAgo(68),
        startedAt: hoursAgo(66),
        submittedAt: hoursAgo(63),
        priority: 'low',
        status: 'verified',
        operatorInstruction: 'Periksa kerusakan struktur trotoar di lokasi.',
        outcome: 'constrained',
        officerNote:
          'Kerusakan dipicu galian utilitas bawah tanah berizin; perbaikan permanen menunggu kontraktor utilitas selesai bekerja.',
        evidencePhotoPaths: ['https://example.com/evidence/trotoar-asia-afrika.jpg'],
        revisionNote: '',
      },
      comments: [],
    },
  ];

  for (const r of reports) {
    const { comments, ...reportDoc } = r;
    await db.collection('reports').doc(r.id).set(reportDoc);
    for (const c of comments) {
      await db
        .collection('reports')
        .doc(r.id)
        .collection('comments')
        .doc(c.id)
        .set(c);
    }
  }

  const logs = [
    {
      id: 'log-report-4',
      reportId: 'report-4',
      reportTitle: 'Lampu jalan tidak menyala',
      reportAddress: 'Halte Sukajadi, Bandung',
      officerId: 'user-petugas-1',
      officerName: 'Dimas Wijaya',
      outcome: 'resolved',
      officerNote:
        'Dua unit lampu PJU diganti modul LED baru dan diuji menyala normal.',
      evidencePhotoPaths: ['https://example.com/evidence/pju-sukajadi.jpg'],
      assignmentStatus: 'verified',
      submittedAt: hoursAgo(42),
      verifiedAt: hoursAgo(40),
    },
    {
      id: 'log-report-5',
      reportId: 'report-5',
      reportTitle: 'Trotoar rusak dan sulit dilewati',
      reportAddress: 'Jl. Asia Afrika, Bandung',
      officerId: 'user-petugas-1',
      officerName: 'Dimas Wijaya',
      outcome: 'constrained',
      officerNote:
        'Kerusakan dipicu galian utilitas bawah tanah berizin; perbaikan permanen menunggu kontraktor utilitas selesai bekerja.',
      evidencePhotoPaths: ['https://example.com/evidence/trotoar-asia-afrika.jpg'],
      assignmentStatus: 'verified',
      submittedAt: hoursAgo(63),
      verifiedAt: hoursAgo(60),
    },
  ];

  for (const log of logs) {
    await db.collection('assignment_logs').doc(log.id).set(log);
  }

  console.log('Firestore seeding complete!');
}

seed().catch((err) => {
  console.error('Failed to seed Firestore:', err);
  process.exit(1);
});
