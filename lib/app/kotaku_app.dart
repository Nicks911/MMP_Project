import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../screens/citizen_shell.dart';
import '../screens/login_page.dart';
import '../screens/role_dashboard_shell.dart';
import '../services/local_preferences_service.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';
import 'design_tokens.dart';

// Light-mode token aliases kept for convenience across the codebase.
const teal = Color(0xFF0F6E6E);
const ink = Color(0xFF0F172A);
const muted = Color(0xFF64748B);
const canvas = Color(0xFFF7F9FB);
const border = Color(0xFFD8E0E8);

class KotaKuApp extends StatefulWidget {
  const KotaKuApp({
    super.key,
    this.authStore,
    this.citizenStore,
    this.useFirebase,
  });

  final AuthStore? authStore;
  final CitizenStore? citizenStore;
  final bool? useFirebase;

  @override
  State<KotaKuApp> createState() => _KotaKuAppState();
}

class _KotaKuAppState extends State<KotaKuApp> {
  late AuthStore _authStore;
  late bool _ownsAuthStore;
  late CitizenStore _citizenStore;
  late bool _ownsCitizenStore;
  final LocalPreferencesService _localPrefs = LocalPreferencesService();
  ThemeMode _themeMode = ThemeMode.system;
  bool _showingLogin = false;

  bool get _firebaseEnabled => widget.useFirebase ?? Firebase.apps.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _ownsAuthStore = widget.authStore == null;
    _authStore =
        widget.authStore ?? AuthStore(useFirebase: _firebaseEnabled);
    _ownsCitizenStore = widget.citizenStore == null;
    _citizenStore =
        widget.citizenStore ??
        CitizenStore(
          useFirebase: _firebaseEnabled,
          localPreferences: _localPrefs,
        );
    _authStore.addListener(_syncActiveUser);
    _syncActiveUser();
    unawaited(_hydrateLocalPreferences());
    if (_firebaseEnabled && widget.authStore == null) {
      unawaited(_authStore.restoreSession());
    }
  }

  Future<void> _hydrateLocalPreferences() async {
    final savedTheme = await _localPrefs.loadThemeMode();
    if (savedTheme != null && mounted && _themeMode != savedTheme) {
      setState(() => _themeMode = savedTheme);
    }
    await _citizenStore.hydrateLocalState();
  }

  @override
  void didUpdateWidget(covariant KotaKuApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    var needsSync = false;
    if (oldWidget.authStore != widget.authStore) {
      _authStore.removeListener(_syncActiveUser);
      if (_ownsAuthStore) {
        _authStore.dispose();
      }
      _ownsAuthStore = widget.authStore == null;
      _authStore =
          widget.authStore ?? AuthStore(useFirebase: _firebaseEnabled);
      _authStore.addListener(_syncActiveUser);
      needsSync = true;
    }
    if (oldWidget.citizenStore != widget.citizenStore) {
      if (_ownsCitizenStore) {
        _citizenStore.dispose();
      }
      _ownsCitizenStore = widget.citizenStore == null;
      _citizenStore =
          widget.citizenStore ??
          CitizenStore(
            useFirebase: _firebaseEnabled,
            localPreferences: _localPrefs,
          );
      needsSync = true;
    }
    if (needsSync) {
      _syncActiveUser();
    }
  }

  @override
  void dispose() {
    _authStore.removeListener(_syncActiveUser);
    if (_ownsAuthStore) {
      _authStore.dispose();
    }
    if (_ownsCitizenStore) {
      _citizenStore.dispose();
    }
    super.dispose();
  }

  void _syncActiveUser() {
    final user = _authStore.currentUser;
    if (user != null && !user.isSuspended) {
      _showingLogin = false;
      _citizenStore.syncSession(
        userId: user.id,
        userName: user.name,
        userPhotoUrl: user.photoUrl,
        userRole: user.role,
        firebaseSession: _authStore.isFirebaseSession,
        isGuest: false,
      );
    } else {
      _citizenStore.syncSession(
        userId: '',
        userName: AppUser.guest.name,
        userPhotoUrl: null,
        userRole: null,
        firebaseSession: false,
        isGuest: true,
      );
    }
  }

  void _openLogin() {
    if (_showingLogin) return;
    setState(() => _showingLogin = true);
  }

  void _continueAsGuest() {
    if (!_showingLogin) return;
    setState(() => _showingLogin = false);
  }

  void _handleLogout() {
    _authStore.logout();
    if (!_showingLogin) {
      setState(() => _showingLogin = true);
    }
  }

  void _setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    setState(() => _themeMode = mode);
    unawaited(_localPrefs.saveThemeMode(mode));
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KotaKu Lapor',
      debugShowCheckedModeBanner: false,
      theme: buildKotaKuTheme(Brightness.light),
      darkTheme: buildKotaKuTheme(Brightness.dark),
      themeMode: _themeMode,
      home: ListenableBuilder(
        listenable: _authStore,
        builder: (context, _) {
          final user = _authStore.currentUser;
          if (user == null || user.isSuspended) {
            if (_showingLogin || (user?.isSuspended ?? false)) {
              return LoginPage(
                authStore: _authStore,
                onContinueAsGuest: _continueAsGuest,
              );
            }
            return CitizenShell(
              key: const ValueKey('citizen-shell-guest'),
              store: _citizenStore,
              user: AppUser.guest,
              authStore: _authStore,
              themeMode: _themeMode,
              onThemeModeChanged: _setThemeMode,
              onLogout: _handleLogout,
              onRequestLogin: _openLogin,
            );
          }

          if (user.role == UserRole.warga) {
            return CitizenShell(
              key: ValueKey('citizen-shell-${user.id}'),
              store: _citizenStore,
              user: user,
              authStore: _authStore,
              themeMode: _themeMode,
              onThemeModeChanged: _setThemeMode,
              onLogout: _handleLogout,
              onRequestLogin: _openLogin,
            );
          }

          return RoleDashboardShell(
            key: ValueKey('role-shell-${user.id}'),
            user: user,
            authStore: _authStore,
            reportStore: _citizenStore,
            themeMode: _themeMode,
            onThemeModeChanged: _setThemeMode,
            onLogout: _handleLogout,
          );
        },
      ),
    );
  }
}
