import 'package:flutter/foundation.dart';

import '../data/demo_accounts.dart';
import '../models/app_user.dart';
import '../security/password_hasher.dart';

enum AuthStatus {
  success,
  invalidCredentials,
  accountSuspended,
  lockedOut,
  validationError,
  emailAlreadyExists,
}

class AuthResult {
  const AuthResult._({
    required this.status,
    required this.message,
    this.user,
    this.remainingLockoutSeconds = 0,
  });

  factory AuthResult.success(AppUser user, {String message = 'Berhasil masuk.'}) {
    return AuthResult._(
      status: AuthStatus.success,
      message: message,
      user: user,
    );
  }

  factory AuthResult.failure(
    AuthStatus status,
    String message, {
    int remainingLockoutSeconds = 0,
  }) {
    return AuthResult._(
      status: status,
      message: message,
      remainingLockoutSeconds: remainingLockoutSeconds,
    );
  }

  final AuthStatus status;
  final String message;
  final AppUser? user;
  final int remainingLockoutSeconds;

  bool get isSuccess => status == AuthStatus.success;
}

class AuthStore extends ChangeNotifier {
  AuthStore({
    DateTime Function()? clock,
    int hashIterations = PasswordHasher.defaultIterations,
  }) : _clock = clock ?? DateTime.now,
       _hashIterations = hashIterations,
       _accounts = createDemoAuthRecords(hashIterations: hashIterations),
       _dummySalt = PasswordHasher.generateSalt() {
    _dummyHash = PasswordHasher.hashPassword(
      password: 'dummy-verification-placeholder',
      salt: _dummySalt,
      iterations: _hashIterations,
    );
  }

  static const int maxFailedAttempts = 5;
  static const Duration lockoutDuration = Duration(seconds: 30);

  final DateTime Function() _clock;
  final int _hashIterations;
  final Map<String, AuthAccountRecord> _accounts;
  final String _dummySalt;
  late final String _dummyHash;

  AppUser? _currentUser;
  int _failedAttempts = 0;
  DateTime? _lockoutUntil;

  AppUser? get currentUser => _currentUser;

  bool get isAuthenticated =>
      _currentUser != null && !_currentUser!.isSuspended;

  int get failedAttempts => _failedAttempts;

  int get remainingAttempts =>
      (maxFailedAttempts - _failedAttempts).clamp(0, maxFailedAttempts);

  bool get isLockedOut => remainingLockoutSeconds > 0;

  int get remainingLockoutSeconds {
    final until = _lockoutUntil;
    if (until == null) return 0;
    final diff = until.difference(_clock());
    if (diff <= Duration.zero) {
      return 0;
    }
    return (diff.inMilliseconds / 1000).ceil();
  }

  /// Exposes sanitized user profiles (never password hashes or salts) for the
  /// Admin account overview.
  List<AppUser> get allUsers =>
      List.unmodifiable(_accounts.values.map((record) => record.user));

  AuthResult login({
    required String email,
    required String password,
  }) {
    final lockoutSecs = remainingLockoutSeconds;
    if (lockoutSecs > 0) {
      return AuthResult.failure(
        AuthStatus.lockedOut,
        'Terlalu banyak percobaan gagal. Coba lagi dalam $lockoutSecs detik.',
        remainingLockoutSeconds: lockoutSecs,
      );
    }

    if (_lockoutUntil != null) {
      _lockoutUntil = null;
      _failedAttempts = 0;
    }

    final emailError = AuthValidator.validateEmail(email);
    if (emailError != null) {
      return AuthResult.failure(AuthStatus.validationError, emailError);
    }

    final passwordError = AuthValidator.validateLoginPassword(password);
    if (passwordError != null) {
      return AuthResult.failure(AuthStatus.validationError, passwordError);
    }

    final normalizedEmail = AuthValidator.normalizeEmail(email);
    final record = _accounts[normalizedEmail];

    if (record == null) {
      // Perform dummy PBKDF2 verification to equalize timing and prevent
      // account enumeration via response latency.
      PasswordHasher.verifyPassword(
        password: password,
        salt: _dummySalt,
        expectedHash: _dummyHash,
        iterations: _hashIterations,
      );
      return _recordFailedAttempt();
    }

    final passwordMatches = PasswordHasher.verifyPassword(
      password: password,
      salt: record.salt,
      expectedHash: record.passwordHash,
      iterations: _hashIterations,
    );

    if (!passwordMatches) {
      return _recordFailedAttempt();
    }

    if (record.user.isSuspended) {
      _failedAttempts = 0;
      _lockoutUntil = null;
      notifyListeners();
      return AuthResult.failure(
        AuthStatus.accountSuspended,
        record.user.suspendedReason ??
            'Akun Anda sedang dinonaktifkan (suspended) oleh Admin.',
      );
    }

    _failedAttempts = 0;
    _lockoutUntil = null;
    _currentUser = record.user;
    notifyListeners();
    return AuthResult.success(record.user);
  }

  /// Registers a new account. Per Specification 5.1, self-registered accounts
  /// are always assigned [UserRole.warga] with zero privileges to self-elevate.
  AuthResult registerCitizen({
    required String name,
    required String email,
    required String password,
  }) {
    final nameError = AuthValidator.validateName(name);
    if (nameError != null) {
      return AuthResult.failure(AuthStatus.validationError, nameError);
    }

    final emailError = AuthValidator.validateEmail(email);
    if (emailError != null) {
      return AuthResult.failure(AuthStatus.validationError, emailError);
    }

    final passwordError = AuthValidator.validateRegistrationPassword(
      password,
      name: name,
      email: email,
    );
    if (passwordError != null) {
      return AuthResult.failure(AuthStatus.validationError, passwordError);
    }

    final normalizedEmail = AuthValidator.normalizeEmail(email);
    if (_accounts.containsKey(normalizedEmail)) {
      return AuthResult.failure(
        AuthStatus.emailAlreadyExists,
        'Email sudah terdaftar. Silakan masuk atau gunakan email lain.',
      );
    }

    final sanitizedName = AuthValidator.sanitizeName(name);
    final newUser = AppUser(
      id: 'user-warga-${_clock().microsecondsSinceEpoch}',
      name: sanitizedName,
      email: normalizedEmail,
      role: UserRole.warga,
    );
    final salt = PasswordHasher.generateSalt();
    final hash = PasswordHasher.hashPassword(
      password: password,
      salt: salt,
      iterations: _hashIterations,
    );

    _accounts[normalizedEmail] = AuthAccountRecord(
      user: newUser,
      salt: salt,
      passwordHash: hash,
    );
    _failedAttempts = 0;
    _lockoutUntil = null;
    _currentUser = newUser;
    notifyListeners();

    return AuthResult.success(
      newUser,
      message: 'Pendaftaran berhasil sebagai Warga.',
    );
  }

  /// Neutral password-reset response that never leaks whether an email exists.
  String? requestPasswordReset(String email) {
    final emailError = AuthValidator.validateEmail(email);
    if (emailError != null) return emailError;
    return null;
  }

  static const String passwordResetNeutralMessage =
      'Jika alamat email tersebut terdaftar di KotaKu Lapor, tautan '
      'pengaturan ulang kata sandi telah dikirim ke kotak masuk Anda.';

  void logout() {
    if (_currentUser == null) return;
    _currentUser = null;
    notifyListeners();
  }

  AuthResult _recordFailedAttempt() {
    _failedAttempts++;
    if (_failedAttempts >= maxFailedAttempts) {
      _lockoutUntil = _clock().add(lockoutDuration);
      notifyListeners();
      return AuthResult.failure(
        AuthStatus.lockedOut,
        'Terlalu banyak percobaan login gagal. Form dikunci selama '
        '${lockoutDuration.inSeconds} detik demi keamanan.',
        remainingLockoutSeconds: lockoutDuration.inSeconds,
      );
    }

    notifyListeners();
    return AuthResult.failure(
      AuthStatus.invalidCredentials,
      'Email atau kata sandi tidak valid. '
      'Sisa percobaan: $remainingAttempts kali.',
    );
  }
}
