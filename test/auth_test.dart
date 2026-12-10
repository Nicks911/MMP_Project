import 'package:flutter_test/flutter_test.dart';

import 'package:mmp_project/models/app_user.dart';
import 'package:mmp_project/security/password_hasher.dart';
import 'package:mmp_project/state/auth_store.dart';

void main() {
  group('PasswordHasher', () {
    test('hashes and verifies salted PBKDF2 passwords correctly', () {
      final salt = PasswordHasher.generateSalt();
      final hash = PasswordHasher.hashPassword(
        password: 'TestPassword#2026',
        salt: salt,
        iterations: 200,
      );

      expect(hash, isNot('TestPassword#2026'));
      expect(
        PasswordHasher.verifyPassword(
          password: 'TestPassword#2026',
          salt: salt,
          expectedHash: hash,
          iterations: 200,
        ),
        isTrue,
      );
      expect(
        PasswordHasher.verifyPassword(
          password: 'WrongPassword#2026',
          salt: salt,
          expectedHash: hash,
          iterations: 200,
        ),
        isFalse,
      );
    });

    test('constantTimeEquals validates equal and unequal strings', () {
      expect(PasswordHasher.constantTimeEquals('abc123', 'abc123'), isTrue);
      expect(PasswordHasher.constantTimeEquals('abc123', 'abc124'), isFalse);
      expect(PasswordHasher.constantTimeEquals('abc123', 'abc1234'), isFalse);
    });
  });

  group('AuthStore security & 4-role behavior', () {
    test('logs in all 4 active roles with correct role assignment', () {
      final credentials = <(String, String, UserRole)>[
        ('warga@kotaku.id', 'Warga#2026', UserRole.warga),
        ('operator@kotaku.id', 'Operator#2026', UserRole.operator),
        ('petugas@kotaku.id', 'Petugas#2026', UserRole.petugas),
        ('admin@kotaku.id', 'Admin#2026', UserRole.admin),
      ];

      for (final (email, password, expectedRole) in credentials) {
        final store = AuthStore(hashIterations: 100);
        final result = store.login(email: email, password: password);

        expect(result.isSuccess, isTrue);
        expect(store.isAuthenticated, isTrue);
        expect(store.currentUser?.role, expectedRole);

        store.logout();
        expect(store.isAuthenticated, isFalse);
        expect(store.currentUser, isNull);
        store.dispose();
      }
    });

    test('blocks suspended account at login', () {
      final store = AuthStore(hashIterations: 100);
      final result = store.login(
        email: 'suspended@kotaku.id',
        password: 'Warga#2026',
      );

      expect(result.isSuccess, isFalse);
      expect(result.status, AuthStatus.accountSuspended);
      expect(store.isAuthenticated, isFalse);
      expect(store.currentUser, isNull);
      store.dispose();
    });

    test('locks out after 5 consecutive failed attempts and unlocks after cooldown', () {
      var now = DateTime(2026, 11, 30, 10, 0, 0);
      final store = AuthStore(clock: () => now, hashIterations: 100);

      for (var i = 1; i < AuthStore.maxFailedAttempts; i++) {
        final result = store.login(
          email: 'warga@kotaku.id',
          password: 'WrongPassword1',
        );
        expect(result.status, AuthStatus.invalidCredentials);
        expect(result.message, contains('Email atau kata sandi tidak valid'));
      }

      final fifth = store.login(
        email: 'warga@kotaku.id',
        password: 'WrongPassword1',
      );
      expect(fifth.status, AuthStatus.lockedOut);
      expect(store.isLockedOut, isTrue);

      // Even valid credentials are rejected while locked out.
      final blocked = store.login(
        email: 'warga@kotaku.id',
        password: 'Warga#2026',
      );
      expect(blocked.status, AuthStatus.lockedOut);
      expect(store.isAuthenticated, isFalse);

      // Advance clock past lockout duration.
      now = now.add(AuthStore.lockoutDuration + const Duration(seconds: 1));
      expect(store.isLockedOut, isFalse);

      final recovered = store.login(
        email: 'warga@kotaku.id',
        password: 'Warga#2026',
      );
      expect(recovered.isSuccess, isTrue);
      expect(store.currentUser?.role, UserRole.warga);
      store.dispose();
    });

    test('self-registration enforces password rules and always assigns Warga role', () {
      final store = AuthStore(hashIterations: 100);

      final weak = store.registerCitizen(
        name: 'Bima',
        email: 'bima@kotaku.id',
        password: 'password',
      );
      expect(weak.isSuccess, isFalse);
      expect(weak.status, AuthStatus.validationError);

      final valid = store.registerCitizen(
        name: '  Bima   Nugraha  ',
        email: 'BIMA@KOTAKU.ID',
        password: 'Password123',
      );
      expect(valid.isSuccess, isTrue);
      expect(store.currentUser?.name, 'Bima Nugraha');
      expect(store.currentUser?.email, 'bima@kotaku.id');
      expect(store.currentUser?.role, UserRole.warga);
      expect(store.currentUser?.isSuspended, isFalse);
      store.dispose();
    });

    test('registration rejects passwords containing the name or email', () {
      final store = AuthStore(hashIterations: 100);

      final withName = store.registerCitizen(
        name: 'Bima Nugraha',
        email: 'warga.baru@kotaku.id',
        password: 'Nugraha2026',
      );
      expect(withName.status, AuthStatus.validationError);

      final withEmail = store.registerCitizen(
        name: 'Bima Nugraha',
        email: 'kotaku99@kotaku.id',
        password: 'Kotaku99Aman',
      );
      expect(withEmail.status, AuthStatus.validationError);
      expect(store.currentUser, isNull);
      store.dispose();
    });

    test('signInWithGoogleAsync fails cleanly when Firebase is disabled', () async {
      final store = AuthStore(hashIterations: 100);

      final result = await store.signInWithGoogleAsync();
      expect(result.isSuccess, isFalse);
      expect(result.status, AuthStatus.validationError);
      expect(store.isAuthenticated, isFalse);
      expect(store.failedAttempts, 0);
      store.dispose();
    });

    test('signInWithGoogleAsync signs in Warga, blocks suspended, and handles cancel', () async {
      // 1. Success -> authenticated as Warga
      final successStore = AuthStore(
        hashIterations: 100,
        googleSignInOverride: () async => AuthResult.success(
          const AppUser(
            id: 'google-uid-1',
            name: 'Siti Google',
            email: 'siti@gmail.com',
            role: UserRole.warga,
          ),
        ),
      );
      final ok = await successStore.signInWithGoogleAsync();
      expect(ok.isSuccess, isTrue);
      expect(successStore.currentUser?.id, 'google-uid-1');
      expect(successStore.currentUser?.role, UserRole.warga);
      successStore.dispose();

      // 2. Cancelled -> no error penalty or failedAttempts increment
      final cancelStore = AuthStore(
        hashIterations: 100,
        googleSignInOverride: () async => AuthResult.failure(
          AuthStatus.cancelled,
          'Masuk dengan Google dibatalkan.',
        ),
      );
      final cancelled = await cancelStore.signInWithGoogleAsync();
      expect(cancelled.status, AuthStatus.cancelled);
      expect(cancelStore.failedAttempts, 0);
      expect(cancelStore.isAuthenticated, isFalse);
      cancelStore.dispose();

      // 3. Suspended account -> blocked
      final suspendedStore = AuthStore(
        hashIterations: 100,
        googleSignInOverride: () async => AuthResult.success(
          const AppUser(
            id: 'google-uid-2',
            name: 'Akun Diblokir',
            email: 'blocked@gmail.com',
            role: UserRole.warga,
            isSuspended: true,
            suspendedReason: 'Melanggar ketentuan.',
          ),
        ),
      );
      final blocked = await suspendedStore.signInWithGoogleAsync();
      expect(blocked.status, AuthStatus.accountSuspended);
      expect(suspendedStore.isAuthenticated, isFalse);
      suspendedStore.dispose();
    });

    test('updateUserProfileAsync updates username and photoUrl for logged-in user', () async {
      final store = AuthStore(hashIterations: 100);
      store.login(email: 'warga@kotaku.id', password: 'Warga#2026');

      expect(store.currentUser?.name, 'Rina Pratama');
      expect(store.currentUser?.photoUrl, isNull);

      final result = await store.updateUserProfileAsync(
        name: 'Rina Pratama Updated',
        photoUrl: 'https://example.com/avatar.jpg',
      );

      expect(result.isSuccess, isTrue);
      expect(store.currentUser?.name, 'Rina Pratama Updated');
      expect(store.currentUser?.photoUrl, 'https://example.com/avatar.jpg');
      store.dispose();
    });
  });
}
