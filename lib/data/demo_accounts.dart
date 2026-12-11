import '../models/app_user.dart';
import '../security/password_hasher.dart';

/// Auth record kept only inside [AuthStore]. Passwords are stored exclusively
/// as salted PBKDF2-HMAC-SHA256 hashes.
class AuthAccountRecord {
  const AuthAccountRecord({
    required this.user,
    required this.salt,
    required this.passwordHash,
  });

  final AppUser user;
  final String salt;
  final String passwordHash;
}

/// Temporary credential preview shown on the login screen during development
/// testing (Spec Section 6 #10: Mode Demo Quick-Login).
class DemoCredentialPreview {
  const DemoCredentialPreview({
    required this.role,
    required this.name,
    required this.email,
    required this.password,
    required this.note,
    this.isSuspended = false,
  });

  final UserRole role;
  final String name;
  final String email;
  final String password;
  final String note;
  final bool isSuspended;
}

const _demoSeeds = <({
  AppUser user,
  String password,
  String note,
})>[
  // --- WARGA (CITIZENS) ---
  (
    user: AppUser(
      id: 'user-warga-1',
      name: 'Rina Pratama',
      email: 'warga@kotaku.id',
      role: UserRole.warga,
      points: 120,
      badgesCount: 2,
    ),
    password: 'Warga#2026',
    note: 'Warga Aktif · Pelapor jalan berlubang Jl. Merdeka',
  ),
  (
    user: AppUser(
      id: 'user-warga-2',
      name: 'Agus Setiawan',
      email: 'agus.warga@kotaku.id',
      role: UserRole.warga,
      points: 85,
      badgesCount: 1,
    ),
    password: 'Warga#2026',
    note: 'Warga · Pelapor drainase tersumbat Jl. Braga',
  ),
  (
    user: AppUser(
      id: 'user-warga-3',
      name: 'Siti Rahmawati',
      email: 'siti.warga@kotaku.id',
      role: UserRole.warga,
      points: 45,
      badgesCount: 1,
    ),
    password: 'Warga#2026',
    note: 'Warga · Pelapor sampah Taman Cempaka',
  ),
  (
    user: AppUser(
      id: 'user-warga-4',
      name: 'Hendra Kusuma',
      email: 'hendra.warga@kotaku.id',
      role: UserRole.warga,
      points: 150,
      badgesCount: 3,
    ),
    password: 'Warga#2026',
    note: 'Warga Contributor · Pelapor genangan air persimpangan',
  ),
  (
    user: AppUser(
      id: 'user-warga-5',
      name: 'Nadia Putri',
      email: 'nadia.warga@kotaku.id',
      role: UserRole.warga,
      points: 60,
      badgesCount: 1,
    ),
    password: 'Warga#2026',
    note: 'Warga · Pelapor PJU mati di halte Sukajadi',
  ),
  (
    user: AppUser(
      id: 'user-warga-6',
      name: 'Bima Nugraha',
      email: 'bima.warga@kotaku.id',
      role: UserRole.warga,
      points: 30,
      badgesCount: 0,
    ),
    password: 'Warga#2026',
    note: 'Warga · Pelapor trotoar terangkat Asia Afrika',
  ),
  (
    user: AppUser(
      id: 'user-warga-7',
      name: 'Maya Indah',
      email: 'maya.warga@kotaku.id',
      role: UserRole.warga,
      points: 95,
      badgesCount: 2,
    ),
    password: 'Warga#2026',
    note: 'Warga · Pelapor dahan pohon rawan tumbang Dago',
  ),
  (
    user: AppUser(
      id: 'user-warga-8',
      name: 'Eko Prasetyo',
      email: 'eko.warga@kotaku.id',
      role: UserRole.warga,
      points: 110,
      badgesCount: 2,
    ),
    password: 'Warga#2026',
    note: 'Warga · Pelapor PJU padam Kebon Pisang',
  ),
  (
    user: AppUser(
      id: 'user-warga-9',
      name: 'Dewi Lestari',
      email: 'dewi.warga@kotaku.id',
      role: UserRole.warga,
      points: 40,
      badgesCount: 1,
    ),
    password: 'Warga#2026',
    note: 'Warga · Aktif memberikan tanggapan & diskusi',
  ),

  // --- OPERATOR ---
  (
    user: AppUser(
      id: 'user-operator-1',
      name: 'Budi Santoso',
      email: 'operator@kotaku.id',
      role: UserRole.operator,
    ),
    password: 'Operator#2026',
    note: 'Operator Utama · Disposisi & verifikasi pekerjaan',
  ),
  (
    user: AppUser(
      id: 'user-operator-2',
      name: 'Maya Kartika',
      email: 'operator2@kotaku.id',
      role: UserRole.operator,
    ),
    password: 'Operator#2026',
    note: 'Operator Shift Malam · Penugasan laporan darurat',
  ),

  // --- PETUGAS (FIELD OFFICERS) ---
  (
    user: AppUser(
      id: 'user-petugas-1',
      name: 'Dimas Wijaya',
      email: 'petugas@kotaku.id',
      role: UserRole.petugas,
    ),
    password: 'Petugas#2026',
    note: 'Petugas Lapangan 1 · Spesialis Jalan & Fasilitas',
  ),
  (
    user: AppUser(
      id: 'user-petugas-2',
      name: 'Farhan Saputra',
      email: 'petugas2@kotaku.id',
      role: UserRole.petugas,
    ),
    password: 'Petugas#2026',
    note: 'Petugas Lapangan 2 · Spesialis PJU & Kelistrikan',
  ),
  (
    user: AppUser(
      id: 'user-petugas-3',
      name: 'Rizky Ramadhan',
      email: 'petugas3@kotaku.id',
      role: UserRole.petugas,
    ),
    password: 'Petugas#2026',
    note: 'Petugas Lapangan 3 · Spesialis Drainase & Kebersihan',
  ),

  // --- ADMIN ---
  (
    user: AppUser(
      id: 'user-admin-1',
      name: 'Andi Kusuma',
      email: 'admin@kotaku.id',
      role: UserRole.admin,
    ),
    password: 'Admin#2026',
    note: 'Admin Utama · Manajemen akun, role & statistik',
  ),
  (
    user: AppUser(
      id: 'user-admin-2',
      name: 'Tri Handoko',
      email: 'admin2@kotaku.id',
      role: UserRole.admin,
    ),
    password: 'Admin#2026',
    note: 'Admin Sistem · Moderasi konten & audit log',
  ),

  // --- SUSPENDED ACCOUNT (FOR TESTING) ---
  (
    user: AppUser(
      id: 'user-warga-suspended',
      name: 'Siti Rahma',
      email: 'suspended@kotaku.id',
      role: UserRole.warga,
      isSuspended: true,
      suspendedReason:
          'Akun dinonaktifkan sementara oleh Admin karena pelanggaran aturan forum.',
    ),
    password: 'Warga#2026',
    note: 'Akun Suspended · Uji coba blokir login',
  ),
];

/// Display list for the temporary testing panel on LoginPage.
final List<DemoCredentialPreview> demoCredentialPreviews = List.unmodifiable(
  _demoSeeds.map(
    (seed) => DemoCredentialPreview(
      role: seed.user.role,
      name: seed.user.name,
      email: seed.user.email,
      password: seed.password,
      note: seed.note,
      isSuspended: seed.user.isSuspended,
    ),
  ),
);

/// Sanitized user list for Admin account overview before async PBKDF2 hashing
/// completes.
final List<AppUser> demoAccountUsers = List.unmodifiable(
  _demoSeeds.map((seed) => seed.user),
);

/// Builds the initial hardcoded account registry with unique CSPRNG salts and
/// PBKDF2-HMAC-SHA256 hashes (no plaintext passwords retained in the store).
Map<String, AuthAccountRecord> createDemoAuthRecords({
  int hashIterations = PasswordHasher.defaultIterations,
}) {
  final records = <String, AuthAccountRecord>{};
  for (final seed in _demoSeeds) {
    final normalizedEmail = AuthValidator.normalizeEmail(seed.user.email);
    final salt = PasswordHasher.generateSalt();
    final hash = PasswordHasher.hashPassword(
      password: seed.password,
      salt: salt,
      iterations: hashIterations,
    );
    records[normalizedEmail] = AuthAccountRecord(
      user: seed.user,
      salt: salt,
      passwordHash: hash,
    );
  }
  return records;
}

/// Asynchronous version of [createDemoAuthRecords] that offloads PBKDF2
/// hashing to a background isolate on native platforms so startup never janks.
Future<Map<String, AuthAccountRecord>> createDemoAuthRecordsAsync({
  int hashIterations = PasswordHasher.defaultIterations,
}) async {
  final records = <String, AuthAccountRecord>{};
  for (final seed in _demoSeeds) {
    final normalizedEmail = AuthValidator.normalizeEmail(seed.user.email);
    final salt = PasswordHasher.generateSalt();
    final hash = await PasswordHasher.hashPasswordAsync(
      password: seed.password,
      salt: salt,
      iterations: hashIterations,
    );
    records[normalizedEmail] = AuthAccountRecord(
      user: seed.user,
      salt: salt,
      passwordHash: hash,
    );
  }
  return records;
}
