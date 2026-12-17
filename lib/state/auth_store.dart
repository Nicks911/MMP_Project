import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../data/demo_accounts.dart';
import '../models/app_user.dart';
import '../security/password_hasher.dart';
import '../services/firestore_repository.dart';
import '../services/google_auth_service.dart';

enum AuthStatus {
  success,
  invalidCredentials,
  accountSuspended,
  lockedOut,
  validationError,
  emailAlreadyExists,
  cancelled,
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

  factory AuthResult.ok(String message) {
    return AuthResult._(
      status: AuthStatus.success,
      message: message,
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
    int? hashIterations,
    bool useFirebase = false,
    FirebaseAuth? firebaseAuth,
    FirestoreRepository? repository,
    GoogleAuthService? googleAuthService,
    @visibleForTesting this._googleSignInOverride,
  }) : _clock = clock ?? DateTime.now,
       _hashIterations =
           hashIterations ??
           (kIsWeb ? 1000 : PasswordHasher.defaultIterations),
       _useFirebase = useFirebase,
       _firebaseAuth = useFirebase ? (firebaseAuth ?? FirebaseAuth.instance) : null,
       _repository = useFirebase ? (repository ?? FirestoreRepository()) : null,
       _googleAuthService = googleAuthService ?? GoogleAuthService(),
       _dummySalt = PasswordHasher.generateSalt() {
    if (_hashIterations <= 500) {
      _accounts.addAll(
        createDemoAuthRecords(hashIterations: _hashIterations),
      );
      _dummyHash = PasswordHasher.hashPassword(
        password: 'dummy-verification-placeholder',
        salt: _dummySalt,
        iterations: _hashIterations,
      );
      _localInitDone = true;
    }
  }

  static const int maxFailedAttempts = 5;
  static const Duration lockoutDuration = Duration(seconds: 30);
  static const Duration firebaseTimeout = Duration(seconds: 10);
  static const Duration googleProfileTimeout = Duration(seconds: 30);

  final DateTime Function() _clock;
  final int _hashIterations;
  final bool _useFirebase;
  final FirebaseAuth? _firebaseAuth;
  final FirestoreRepository? _repository;
  final GoogleAuthService _googleAuthService;
  final Future<AuthResult> Function()? _googleSignInOverride;
  final Map<String, AuthAccountRecord> _accounts = {};
  final String _dummySalt;
  String? _dummyHash;
  bool _localInitDone = false;
  Future<void>? _localInitFuture;

  AppUser? _currentUser;
  bool _isFirebaseSession = false;
  List<AppUser> _firestoreUsers = const [];
  StreamSubscription<List<AppUser>>? _usersSub;
  int _failedAttempts = 0;
  DateTime? _lockoutUntil;

  AppUser? get currentUser => _currentUser;

  bool get isFirebaseSession => _isFirebaseSession;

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
  List<AppUser> get allUsers {
    if (_isFirebaseSession && _firestoreUsers.isNotEmpty) {
      return List.unmodifiable(_firestoreUsers);
    }
    if (_accounts.isEmpty) {
      return demoAccountUsers;
    }
    return List.unmodifiable(_accounts.values.map((record) => record.user));
  }

  /// Active field officers ([UserRole.petugas] and not suspended) available
  /// for Operator assignment.
  List<AppUser> get activeOfficers {
    final officers = allUsers
        .where((user) => user.role == UserRole.petugas && !user.isSuspended)
        .toList();
    if (officers.isEmpty && _isFirebaseSession) {
      return List.unmodifiable(
        demoAccountUsers.where(
          (user) => user.role == UserRole.petugas && !user.isSuspended,
        ),
      );
    }
    return List.unmodifiable(officers);
  }

  Future<void> _ensureLocalAccountsReady() {
    if (_localInitDone) {
      return SynchronousFuture<void>(null);
    }
    return _localInitFuture ??= _initLocalAccountsAsync();
  }

  Future<void> _initLocalAccountsAsync() async {
    final records = await createDemoAuthRecordsAsync(
      hashIterations: _hashIterations,
    );
    for (final entry in records.entries) {
      _accounts.putIfAbsent(entry.key, () => entry.value);
    }
    _dummyHash ??= await PasswordHasher.hashPasswordAsync(
      password: 'dummy-verification-placeholder',
      salt: _dummySalt,
      iterations: _hashIterations,
    );
    _localInitDone = true;
  }

  void _ensureLocalAccountsSync() {
    if (_localInitDone) return;
    final records = createDemoAuthRecords(hashIterations: _hashIterations);
    for (final entry in records.entries) {
      _accounts.putIfAbsent(entry.key, () => entry.value);
    }
    _dummyHash ??= PasswordHasher.hashPassword(
      password: 'dummy-verification-placeholder',
      salt: _dummySalt,
      iterations: _hashIterations,
    );
    _localInitDone = true;
  }

  Future<void> restoreSession() async {
    if (!_useFirebase || _firebaseAuth == null || _repository == null) return;
    final fbUser = _firebaseAuth.currentUser;
    if (fbUser == null) return;

    try {
      var profile = await _repository
          .fetchUserProfile(fbUser.uid)
          .timeout(firebaseTimeout);
      if (profile == null) {
        final normalizedEmail = AuthValidator.normalizeEmail(
          fbUser.email ?? '',
        );
        profile = AppUser(
          id: fbUser.uid,
          name: _resolveGoogleDisplayName(fbUser.displayName, normalizedEmail),
          email: normalizedEmail,
          role: UserRole.warga,
          photoUrl: fbUser.photoURL,
        );
        if (AuthValidator.validateEmail(normalizedEmail) == null) {
          await _repository.createUserProfile(profile).timeout(firebaseTimeout);
        }
      } else if ((profile.photoUrl == null || profile.photoUrl!.isEmpty) &&
          (fbUser.photoURL?.isNotEmpty ?? false)) {
        profile = profile.copyWith(photoUrl: fbUser.photoURL);
      }
      if (profile.isSuspended) {
        await _firebaseAuth.signOut();
        return;
      }
      _currentUser = profile;
      _isFirebaseSession = true;
      _bindUsersStreamIfNeeded(profile);
      notifyListeners();
    } catch (error) {
      debugPrint('AuthStore.restoreSession error: $error');
    }
  }

  Future<AuthResult> loginAsync({
    required String email,
    required String password,
  }) async {
    if (!_useFirebase || _firebaseAuth == null || _repository == null) {
      return _loginLocalAsync(email: email, password: password);
    }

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

    try {
      final credential = await _firebaseAuth
          .signInWithEmailAndPassword(
            email: normalizedEmail,
            password: password,
          )
          .timeout(firebaseTimeout);
      final fbUser = credential.user;
      if (fbUser == null) {
        return _recordFailedAttempt();
      }

      var profile = await _repository
          .fetchUserProfile(fbUser.uid)
          .timeout(firebaseTimeout);
      if (profile == null) {
        profile = AppUser(
          id: fbUser.uid,
          name: (fbUser.displayName?.trim().isNotEmpty ?? false)
              ? fbUser.displayName!.trim()
              : normalizedEmail.split('@').first,
          email: fbUser.email ?? normalizedEmail,
          role: UserRole.warga,
          photoUrl: fbUser.photoURL,
        );
        await _repository.createUserProfile(profile).timeout(firebaseTimeout);
      } else if ((profile.photoUrl == null || profile.photoUrl!.isEmpty) &&
          (fbUser.photoURL?.isNotEmpty ?? false)) {
        profile = profile.copyWith(photoUrl: fbUser.photoURL);
      }

      if (profile.isSuspended) {
        await _firebaseAuth.signOut();
        _failedAttempts = 0;
        _lockoutUntil = null;
        notifyListeners();
        return AuthResult.failure(
          AuthStatus.accountSuspended,
          profile.suspendedReason ??
              'Akun Anda sedang dinonaktifkan oleh Admin.',
        );
      }

      _failedAttempts = 0;
      _lockoutUntil = null;
      _currentUser = profile;
      _isFirebaseSession = true;
      _bindUsersStreamIfNeeded(profile);
      notifyListeners();
      return AuthResult.success(profile);
    } on FirebaseAuthException catch (e) {
      // If Email/Password provider isn't enabled yet or demo accounts haven't
      // been provisioned in Firebase Auth, fall back to local demo accounts in debug mode.
      if (e.code == 'operation-not-allowed' ||
          e.code == 'configuration-not-found' ||
          (kDebugMode &&
              e.code == 'user-not-found' &&
              demoAccountUsers.any(
                (u) => AuthValidator.normalizeEmail(u.email) == normalizedEmail,
              ))) {
        final fallback = await _loginLocalAsync(email: email, password: password);
        _isFirebaseSession = false;
        return fallback;
      }
      if (e.code == 'too-many-requests') {
        return AuthResult.failure(
          AuthStatus.lockedOut,
          'Terlalu banyak percobaan login gagal. Coba beberapa saat lagi.',
          remainingLockoutSeconds: lockoutDuration.inSeconds,
        );
      }
      if (e.code == 'network-request-failed') {
        if (kDebugMode &&
            demoAccountUsers.any(
              (u) => AuthValidator.normalizeEmail(u.email) == normalizedEmail,
            )) {
          return _loginLocalAsync(email: email, password: password);
        }
        return AuthResult.failure(
          AuthStatus.validationError,
          'Koneksi internet bermasalah. Gagal menghubungi server autentikasi.',
        );
      }
      if (kDebugMode &&
          e.code == 'invalid-credential' &&
          demoAccountUsers.any(
            (u) => AuthValidator.normalizeEmail(u.email) == normalizedEmail,
          )) {
        await _ensureLocalAccountsReady();
        final record = _accounts[normalizedEmail];
        if (record != null) {
          final matchesDemo = await PasswordHasher.verifyPasswordAsync(
            password: password,
            salt: record.salt,
            expectedHash: record.passwordHash,
            iterations: _hashIterations,
          );
          if (matchesDemo) {
            return _loginSuccessLocal(record.user);
          }
        }
      }
      return _recordFailedAttempt();
    } on TimeoutException {
      if (kDebugMode &&
          demoAccountUsers.any(
            (u) => AuthValidator.normalizeEmail(u.email) == normalizedEmail,
          )) {
        return _loginLocalAsync(email: email, password: password);
      }
      return AuthResult.failure(
        AuthStatus.validationError,
        'Waktu koneksi ke server habis. Periksa internet Anda dan coba lagi.',
      );
    } catch (error) {
      debugPrint('AuthStore.loginAsync error: $error');
      return _recordFailedAttempt();
    }
  }

  /// Signs in (or self-registers as [UserRole.warga] on first login) using
  /// Google OAuth + Firebase Authentication.
  Future<AuthResult> signInWithGoogleAsync() async {
    final lockoutSecs = remainingLockoutSeconds;
    if (lockoutSecs > 0) {
      return AuthResult.failure(
        AuthStatus.lockedOut,
        'Terlalu banyak percobaan gagal. Coba lagi dalam $lockoutSecs detik.',
        remainingLockoutSeconds: lockoutSecs,
      );
    }

    if (_googleSignInOverride != null) {
      final result = await _googleSignInOverride();
      if (result.isSuccess && result.user != null) {
        final user = result.user!;
        if (user.isSuspended) {
          return AuthResult.failure(
            AuthStatus.accountSuspended,
            user.suspendedReason ??
                'Akun Anda sedang dinonaktifkan oleh Admin.',
          );
        }
        _failedAttempts = 0;
        _lockoutUntil = null;
        _currentUser = user;
        _isFirebaseSession = false;
        notifyListeners();
      }
      return result;
    }

    if (!_useFirebase || _firebaseAuth == null || _repository == null) {
      return AuthResult.failure(
        AuthStatus.validationError,
        'Layanan masuk dengan Google sedang tidak tersedia saat ini.',
      );
    }

    try {
      final credential = await _googleAuthService.signInWithFirebase(
        _firebaseAuth,
      );
      final fbUser = credential.user;
      if (fbUser == null) {
        return AuthResult.failure(
          AuthStatus.validationError,
          'Data akun Google tidak dapat dimuat. Silakan coba lagi.',
        );
      }

      var profile = await _repository
          .fetchUserProfile(fbUser.uid)
          .timeout(googleProfileTimeout);

      if (profile == null) {
        final normalizedEmail = AuthValidator.normalizeEmail(
          fbUser.email ?? '',
        );
        final displayName = _resolveGoogleDisplayName(
          fbUser.displayName,
          normalizedEmail,
        );
        profile = AppUser(
          id: fbUser.uid,
          name: displayName,
          email: normalizedEmail,
          role: UserRole.warga,
          photoUrl: fbUser.photoURL,
        );
        await _repository
            .createUserProfile(profile)
            .timeout(googleProfileTimeout);
      } else if ((profile.photoUrl == null || profile.photoUrl!.isEmpty) &&
          (fbUser.photoURL?.isNotEmpty ?? false)) {
        profile = profile.copyWith(photoUrl: fbUser.photoURL);
      }

      if (profile.isSuspended) {
        await _firebaseAuth.signOut();
        await _googleAuthService.signOut();
        _failedAttempts = 0;
        _lockoutUntil = null;
        notifyListeners();
        return AuthResult.failure(
          AuthStatus.accountSuspended,
          profile.suspendedReason ??
              'Akun Anda sedang dinonaktifkan oleh Admin.',
        );
      }

      _failedAttempts = 0;
      _lockoutUntil = null;
      _currentUser = profile;
      _isFirebaseSession = true;
      _bindUsersStreamIfNeeded(profile);
      notifyListeners();
      return AuthResult.success(
        profile,
        message: 'Berhasil masuk dengan Google.',
      );
    } on GoogleAuthFailure catch (e) {
      if (e.kind == GoogleAuthFailureKind.cancelled) {
        return AuthResult.failure(AuthStatus.cancelled, e.message);
      }
      return AuthResult.failure(AuthStatus.validationError, e.message);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' ||
          e.code == 'cancelled-popup-request') {
        return AuthResult.failure(
          AuthStatus.cancelled,
          'Masuk dengan Google dibatalkan.',
        );
      }
      if (e.code == 'account-exists-with-different-credential') {
        return AuthResult.failure(
          AuthStatus.emailAlreadyExists,
          'Email ini sudah terdaftar dengan metode masuk lain. '
          'Silakan masuk menggunakan email dan kata sandi.',
        );
      }
      if (e.code == 'operation-not-allowed' ||
          e.code == 'configuration-not-found') {
        return AuthResult.failure(
          AuthStatus.validationError,
          'Layanan masuk dengan Google sedang tidak tersedia saat ini. '
          'Silakan masuk menggunakan email dan kata sandi.',
        );
      }
      if (e.code == 'user-disabled') {
        return AuthResult.failure(
          AuthStatus.accountSuspended,
          'Akun ini telah dinonaktifkan oleh administrator.',
        );
      }
      if (e.code == 'network-request-failed') {
        return AuthResult.failure(
          AuthStatus.validationError,
          'Koneksi internet bermasalah. Gagal menghubungi server autentikasi.',
        );
      }
      debugPrint(
        'AuthStore.signInWithGoogleAsync FirebaseAuthException: '
        '${e.code} ${e.message}',
      );
      return AuthResult.failure(
        AuthStatus.validationError,
        'Gagal masuk dengan Google. Silakan coba lagi.',
      );
    } on TimeoutException catch (e) {
      debugPrint('AuthStore.signInWithGoogleAsync timeout: $e');
      return AuthResult.failure(
        AuthStatus.validationError,
        'Waktu koneksi ke server habis. Periksa internet Anda dan coba lagi.',
      );
    } catch (error) {
      debugPrint('AuthStore.signInWithGoogleAsync error: $error');
      return AuthResult.failure(
        AuthStatus.validationError,
        'Gagal masuk dengan Google. Silakan coba lagi.',
      );
    }
  }

  /// Ensures the profile display name always satisfies `firestore.rules`
  /// (`2..60` characters).
  String _resolveGoogleDisplayName(String? rawName, String email) {
    var candidate = AuthValidator.sanitizeName(rawName ?? '');
    if (candidate.length < 2) {
      candidate = AuthValidator.sanitizeName(email.split('@').first);
    }
    if (candidate.length < 2) {
      candidate = 'Warga Kota';
    }
    if (candidate.length > AuthValidator.maxNameLength) {
      candidate = candidate.substring(0, AuthValidator.maxNameLength).trim();
    }
    return candidate;
  }

  Future<AuthResult> _loginLocalAsync({
    required String email,
    required String password,
  }) async {
    await _ensureLocalAccountsReady();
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
      await PasswordHasher.verifyPasswordAsync(
        password: password,
        salt: _dummySalt,
        expectedHash: _dummyHash!,
        iterations: _hashIterations,
      );
      return _recordFailedAttempt();
    }

    final passwordMatches = await PasswordHasher.verifyPasswordAsync(
      password: password,
      salt: record.salt,
      expectedHash: record.passwordHash,
      iterations: _hashIterations,
    );

    if (!passwordMatches) {
      return _recordFailedAttempt();
    }

    return _loginSuccessLocal(record.user);
  }

  AuthResult _loginSuccessLocal(AppUser user) {
    if (user.isSuspended) {
      _failedAttempts = 0;
      _lockoutUntil = null;
      notifyListeners();
      return AuthResult.failure(
        AuthStatus.accountSuspended,
        user.suspendedReason ??
            'Akun Anda sedang dinonaktifkan (suspended) oleh Admin.',
      );
    }

    _failedAttempts = 0;
    _lockoutUntil = null;
    _currentUser = user;
    _isFirebaseSession = false;
    notifyListeners();
    return AuthResult.success(user);
  }

  Future<AuthResult> registerCitizenAsync({
    required String name,
    required String email,
    required String password,
  }) async {
    if (!_useFirebase || _firebaseAuth == null || _repository == null) {
      return _registerCitizenLocalAsync(
        name: name,
        email: email,
        password: password,
      );
    }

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
    final sanitizedName = AuthValidator.sanitizeName(name);

    try {
      final credential = await _firebaseAuth
          .createUserWithEmailAndPassword(
            email: normalizedEmail,
            password: password,
          )
          .timeout(firebaseTimeout);
      final fbUser = credential.user;
      if (fbUser == null) {
        return AuthResult.failure(
          AuthStatus.validationError,
          'Gagal membuat akun. Silakan coba lagi.',
        );
      }
      await fbUser.updateDisplayName(sanitizedName).timeout(firebaseTimeout);

      final newUser = AppUser(
        id: fbUser.uid,
        name: sanitizedName,
        email: normalizedEmail,
        role: UserRole.warga,
      );
      await _repository.createUserProfile(newUser).timeout(firebaseTimeout);

      _failedAttempts = 0;
      _lockoutUntil = null;
      _currentUser = newUser;
      _isFirebaseSession = true;
      notifyListeners();

      return AuthResult.success(
        newUser,
        message: 'Pendaftaran berhasil sebagai Warga.',
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        return AuthResult.failure(
          AuthStatus.emailAlreadyExists,
          'Email sudah terdaftar. Silakan masuk atau gunakan email lain.',
        );
      }
      if (e.code == 'operation-not-allowed' ||
          e.code == 'configuration-not-found') {
        return _registerCitizenLocalAsync(
          name: name,
          email: email,
          password: password,
        );
      }
      if (e.code == 'weak-password') {
        return AuthResult.failure(
          AuthStatus.validationError,
          'Kata sandi terlalu lemah.',
        );
      }
      if (e.code == 'network-request-failed') {
        return AuthResult.failure(
          AuthStatus.validationError,
          'Koneksi internet bermasalah. Gagal terhubung ke server autentikasi.',
        );
      }
      debugPrint(
        'AuthStore.registerCitizenAsync FirebaseAuthException: '
        '${e.code} ${e.message}',
      );
      return AuthResult.failure(
        AuthStatus.validationError,
        'Pendaftaran gagal. Silakan periksa data Anda dan coba lagi.',
      );
    } on TimeoutException {
      return AuthResult.failure(
        AuthStatus.validationError,
        'Waktu koneksi ke server habis. Periksa internet Anda dan coba lagi.',
      );
    } catch (error) {
      debugPrint('AuthStore.registerCitizenAsync error: $error');
      return AuthResult.failure(
        AuthStatus.validationError,
        'Gagal terhubung ke server. Periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }

  Future<AuthResult> _registerCitizenLocalAsync({
    required String name,
    required String email,
    required String password,
  }) async {
    await _ensureLocalAccountsReady();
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
    final hash = await PasswordHasher.hashPasswordAsync(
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
    _isFirebaseSession = false;
    notifyListeners();

    return AuthResult.success(
      newUser,
      message: 'Pendaftaran berhasil sebagai Warga.',
    );
  }

  AuthResult login({
    required String email,
    required String password,
  }) {
    _ensureLocalAccountsSync();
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
        expectedHash: _dummyHash!,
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
    _isFirebaseSession = false;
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
    _ensureLocalAccountsSync();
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
    _isFirebaseSession = false;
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
    if (_useFirebase && _firebaseAuth != null) {
      unawaited(
        _firebaseAuth
            .sendPasswordResetEmail(
              email: AuthValidator.normalizeEmail(email),
            )
            .catchError((_) {}),
      );
    }
    return null;
  }

  static const String passwordResetNeutralMessage =
      'Jika alamat email tersebut terdaftar di KotaKu Lapor, tautan '
      'pengaturan ulang kata sandi telah dikirim ke kotak masuk Anda.';

  /// Async password-reset request with connection/rate-limit error feedback
  /// while preserving neutral response when an email is unknown.
  Future<AuthResult> requestPasswordResetAsync(String email) async {
    final emailError = AuthValidator.validateEmail(email);
    if (emailError != null) {
      return AuthResult.failure(AuthStatus.validationError, emailError);
    }

    if (_useFirebase && _firebaseAuth != null) {
      try {
        await _firebaseAuth
            .sendPasswordResetEmail(
              email: AuthValidator.normalizeEmail(email),
            )
            .timeout(firebaseTimeout);
      } on FirebaseAuthException catch (e) {
        if (e.code == 'user-not-found' || e.code == 'invalid-email') {
          return AuthResult.ok(passwordResetNeutralMessage);
        }
        return AuthResult.failure(
          AuthStatus.validationError,
          switch (e.code) {
            'too-many-requests' =>
              'Terlalu banyak permintaan. Tunggu beberapa saat lalu coba lagi.',
            'network-request-failed' =>
              'Koneksi internet bermasalah. Periksa jaringan Anda lalu coba lagi.',
            _ =>
              'Gagal mengirim tautan pengaturan ulang. Silakan coba lagi.',
          },
        );
      } on TimeoutException {
        return AuthResult.failure(
          AuthStatus.validationError,
          'Waktu koneksi habis. Periksa internet Anda lalu coba lagi.',
        );
      } catch (e) {
        debugPrint('requestPasswordResetAsync error: $e');
        return AuthResult.failure(
          AuthStatus.validationError,
          'Gagal mengirim tautan pengaturan ulang. Silakan coba lagi.',
        );
      }
    }

    return AuthResult.ok(passwordResetNeutralMessage);
  }

  Future<AuthResult> updateUserProfileAsync({
    required String name,
    String? photoUrl,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.length < 2) {
      return AuthResult.failure(
        AuthStatus.validationError,
        'Nama pengguna minimal 2 karakter.',
      );
    }
    if (trimmedName.length > 60) {
      return AuthResult.failure(
        AuthStatus.validationError,
        'Nama pengguna maksimal 60 karakter.',
      );
    }

    final user = _currentUser;
    if (user == null) {
      return AuthResult.failure(
        AuthStatus.validationError,
        'Sesi pengguna tidak ditemukan.',
      );
    }

    final cleanPhotoUrl = photoUrl?.trim();
    final hasPhoto = cleanPhotoUrl != null && cleanPhotoUrl.isNotEmpty;
    final updatedUser = user.copyWith(
      name: trimmedName,
      photoUrl: hasPhoto ? cleanPhotoUrl : null,
      clearPhotoUrl: !hasPhoto,
    );

    if (_isFirebaseSession && _firebaseAuth != null && _repository != null) {
      try {
        final fbUser = _firebaseAuth.currentUser;
        if (fbUser != null) {
          await fbUser.updateDisplayName(trimmedName).timeout(firebaseTimeout);
          if (cleanPhotoUrl != null &&
              (cleanPhotoUrl.startsWith('http://') ||
                  cleanPhotoUrl.startsWith('https://'))) {
            await fbUser.updatePhotoURL(cleanPhotoUrl).timeout(firebaseTimeout);
          }
        }
        await _repository.updateUserProfile(updatedUser).timeout(firebaseTimeout);
      } on FirebaseException catch (e) {
        debugPrint('updateUserProfileAsync FirebaseException: ${e.code} ${e.message}');
        return AuthResult.failure(
          AuthStatus.validationError,
          'Gagal menyimpan perubahan profil. Silakan coba lagi.',
        );
      } on TimeoutException {
        return AuthResult.failure(
          AuthStatus.validationError,
          'Waktu koneksi habis saat memperbarui profil. Periksa internet Anda dan coba lagi.',
        );
      } catch (e) {
        debugPrint('updateUserProfileAsync error: $e');
        return AuthResult.failure(
          AuthStatus.validationError,
          'Gagal memperbarui profil. Silakan coba lagi.',
        );
      }
    }

    _currentUser = updatedUser;
    final recordKey = _accounts.keys.firstWhere(
      (k) => _accounts[k]?.user.id == user.id,
      orElse: () => '',
    );
    if (recordKey.isNotEmpty) {
      final oldRecord = _accounts[recordKey]!;
      _accounts[recordKey] = AuthAccountRecord(
        user: updatedUser,
        passwordHash: oldRecord.passwordHash,
        salt: oldRecord.salt,
      );
    }
    notifyListeners();

    return AuthResult.success(
      updatedUser,
      message: 'Profil berhasil diperbarui.',
    );
  }

  /// Admin-only action: updates a user's [role], suspension flag [isSuspended],
  /// and optional [suspendedReason]. Prevents admins from demoting or
  /// suspending their own account.
  Future<AuthResult> updateUserByAdminAsync({
    required String userId,
    required UserRole role,
    required bool isSuspended,
    String? suspendedReason,
  }) async {
    final admin = _currentUser;
    if (admin == null || admin.role != UserRole.admin || admin.isSuspended) {
      return AuthResult.failure(
        AuthStatus.validationError,
        'Hanya Admin aktif yang dapat memperbarui status akun.',
      );
    }

    if (userId == admin.id && (role != UserRole.admin || isSuspended)) {
      return AuthResult.failure(
        AuthStatus.validationError,
        'Anda tidak dapat menurunkan peran atau menonaktifkan akun Anda sendiri.',
      );
    }

    final cleanReason = suspendedReason?.trim() ?? '';
    if (isSuspended && cleanReason.length > 300) {
      return AuthResult.failure(
        AuthStatus.validationError,
        'Alasan penonaktifan maksimal 300 karakter.',
      );
    }

    await _ensureLocalAccountsReady();

    AppUser? targetUser;
    if (_isFirebaseSession && _firestoreUsers.isNotEmpty) {
      for (final u in _firestoreUsers) {
        if (u.id == userId) {
          targetUser = u;
          break;
        }
      }
    }
    if (targetUser == null) {
      for (final record in _accounts.values) {
        if (record.user.id == userId) {
          targetUser = record.user;
          break;
        }
      }
    }
    if (targetUser == null) {
      return AuthResult.failure(
        AuthStatus.validationError,
        'Akun pengguna tidak ditemukan.',
      );
    }

    final effectiveReason =
        isSuspended && cleanReason.isNotEmpty ? cleanReason : null;
    final updatedUser = AppUser(
      id: targetUser.id,
      name: targetUser.name,
      email: targetUser.email,
      role: role,
      photoUrl: targetUser.photoUrl,
      isSuspended: isSuspended,
      suspendedReason: effectiveReason,
      points: targetUser.points,
      badgesCount: targetUser.badgesCount,
    );

    if (_isFirebaseSession && _repository != null) {
      try {
        await _repository
            .updateUserByAdmin(
              userId: userId,
              role: role,
              isSuspended: isSuspended,
              suspendedReason: effectiveReason,
            )
            .timeout(firebaseTimeout);
      } on FirebaseException catch (e) {
        debugPrint(
          'updateUserByAdminAsync FirebaseException: ${e.code} ${e.message}',
        );
        return AuthResult.failure(
          AuthStatus.validationError,
          'Gagal memperbarui data akun. Silakan coba lagi.',
        );
      } on TimeoutException {
        return AuthResult.failure(
          AuthStatus.validationError,
          'Waktu koneksi habis saat memperbarui akun. Periksa internet Anda dan coba lagi.',
        );
      } catch (e) {
        debugPrint('updateUserByAdminAsync error: $e');
        return AuthResult.failure(
          AuthStatus.validationError,
          'Gagal memperbarui akun. Silakan coba lagi.',
        );
      }
    }

    final recordKey = _accounts.keys.firstWhere(
      (k) => _accounts[k]?.user.id == userId,
      orElse: () => '',
    );
    if (recordKey.isNotEmpty) {
      final oldRecord = _accounts[recordKey]!;
      _accounts[recordKey] = AuthAccountRecord(
        user: updatedUser,
        passwordHash: oldRecord.passwordHash,
        salt: oldRecord.salt,
      );
    }
    if (_firestoreUsers.isNotEmpty) {
      _firestoreUsers = [
        for (final u in _firestoreUsers)
          if (u.id == userId) updatedUser else u,
      ];
    }
    if (_currentUser?.id == userId) {
      _currentUser = updatedUser;
    }
    notifyListeners();

    return AuthResult.success(
      updatedUser,
      message: 'Status akun berhasil diperbarui.',
    );
  }

  void logout() {
    _usersSub?.cancel();
    _usersSub = null;
    _firestoreUsers = const [];
    final wasFirebase = _isFirebaseSession;
    _isFirebaseSession = false;
    if (_currentUser != null) {
      _currentUser = null;
      notifyListeners();
    }
    if (wasFirebase && _firebaseAuth != null) {
      unawaited(_firebaseAuth.signOut());
      unawaited(_googleAuthService.signOut());
    }
  }

  void _bindUsersStreamIfNeeded(AppUser user) {
    _usersSub?.cancel();
    _usersSub = null;
    if ((user.role != UserRole.admin && user.role != UserRole.operator) ||
        _repository == null) {
      return;
    }
    try {
      _usersSub = _repository.watchAllUsers().listen(
        (users) {
          _firestoreUsers = users;
          notifyListeners();
        },
        onError: (Object error) {
          debugPrint('AuthStore.watchAllUsers error: $error');
        },
      );
    } catch (error) {
      debugPrint('AuthStore._bindUsersStreamIfNeeded note: $error');
    }
  }

  @override
  void dispose() {
    _usersSub?.cancel();
    super.dispose();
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
