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

const _demoSeeds =
    <({AppUser user, String password, String note, bool showInLoginPreview})>[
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
        note: 'Unggah laporan, peta, upvote & diskusi',
        showInLoginPreview: true,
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
        note: 'Penugasan Petugas & verifikasi bukti',
        showInLoginPreview: true,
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
        note: 'Penanganan lapangan & unggah bukti kerja',
        showInLoginPreview: true,
      ),
      (
        user: AppUser(
          id: 'user-petugas-2',
          name: 'Fajar Nugroho',
          email: 'petugas2@kotaku.id',
          role: UserRole.petugas,
        ),
        password: 'Petugas#2026',
        note: 'Petugas lapangan tim drainase & kebersihan',
        showInLoginPreview: false,
      ),
      (
        user: AppUser(
          id: 'user-petugas-3',
          name: 'Sari Wulandari',
          email: 'petugas3@kotaku.id',
          role: UserRole.petugas,
        ),
        password: 'Petugas#2026',
        note: 'Petugas lapangan tim jalan & PJU',
        showInLoginPreview: false,
      ),
      (
        user: AppUser(
          id: 'user-warga-7',
          name: 'Bambang Hermawan',
          email: 'bambang@kotaku.id',
          role: UserRole.warga,
          points: 85,
          badgesCount: 1,
        ),
        password: 'Warga#2026',
        note: 'Akun warga kontributor tambahan',
        showInLoginPreview: false,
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
        note: 'Kelola role/suspend, moderasi & statistik',
        showInLoginPreview: true,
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
        showInLoginPreview: false,
      ),

      // --- SUSPENDED ACCOUNT (FOR TESTING) ---
      (
        user: AppUser(
          id: 'user-warga-suspended',
          name: 'Siti Rahma',
          email: 'suspended@kotaku.id',
          role: UserRole.warga,
          isSuspended: true,
          suspendedReason: 'Akun dinonaktifkan sementara oleh Admin karena pelanggaran aturan forum.',
        ),
        password: 'Warga#2026',
        note: 'Uji blokir akun berstatus suspended',
        showInLoginPreview: true,
      ),
    ];

/// Display list for the temporary testing panel on LoginPage.
final List<DemoCredentialPreview> demoCredentialPreviews = List.unmodifiable(
  _demoSeeds
      .where((seed) => seed.showInLoginPreview)
      .map(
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
