import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../screens/citizen_shell.dart';
import '../screens/login_page.dart';
import '../screens/role_dashboard_shell.dart';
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
  const KotaKuApp({super.key, this.authStore, this.useFirebase});

  final AuthStore? authStore;
  final bool? useFirebase;

  @override
  State<KotaKuApp> createState() => _KotaKuAppState();
}

class _KotaKuAppState extends State<KotaKuApp> {
  late AuthStore _authStore;
  late bool _ownsAuthStore;
  late final CitizenStore _citizenStore;
  ThemeMode _themeMode = ThemeMode.system;

  bool get _firebaseEnabled => widget.useFirebase ?? Firebase.apps.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _ownsAuthStore = widget.authStore == null;
    _authStore =
        widget.authStore ?? AuthStore(useFirebase: _firebaseEnabled);
    _citizenStore = CitizenStore(useFirebase: _firebaseEnabled);
    _authStore.addListener(_syncActiveUser);
    _syncActiveUser();
    if (_firebaseEnabled && widget.authStore == null) {
      unawaited(_authStore.restoreSession());
    }
  }

  @override
  void didUpdateWidget(covariant KotaKuApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authStore != widget.authStore) {
      _authStore.removeListener(_syncActiveUser);
      if (_ownsAuthStore) {
        _authStore.dispose();
      }
      _ownsAuthStore = widget.authStore == null;
      _authStore =
          widget.authStore ?? AuthStore(useFirebase: _firebaseEnabled);
      _authStore.addListener(_syncActiveUser);
      _syncActiveUser();
    }
  }

  @override
  void dispose() {
    _authStore.removeListener(_syncActiveUser);
    if (_ownsAuthStore) {
      _authStore.dispose();
    }
    _citizenStore.dispose();
    super.dispose();
  }

  void _syncActiveUser() {
    final user = _authStore.currentUser;
    if (user != null) {
      _citizenStore.syncSession(
        userId: user.id,
        userName: user.name,
        userPhotoUrl: user.photoUrl,
        firebaseSession: _authStore.isFirebaseSession,
      );
    } else {
      _citizenStore.syncSession(
        userId: '',
        userName: 'Rina Pratama',
        userPhotoUrl: null,
        firebaseSession: false,
      );
    }
  }

  void _setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    setState(() => _themeMode = mode);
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
            return LoginPage(authStore: _authStore);
          }

          if (user.role == UserRole.warga) {
            return CitizenShell(
              key: ValueKey('citizen-shell-${user.id}'),
              store: _citizenStore,
              user: user,
              authStore: _authStore,
              themeMode: _themeMode,
              onThemeModeChanged: _setThemeMode,
              onLogout: _authStore.logout,
            );
          }

          return RoleDashboardShell(
            key: ValueKey('role-shell-${user.id}'),
            user: user,
            authStore: _authStore,
            reportStore: _citizenStore,
            themeMode: _themeMode,
            onThemeModeChanged: _setThemeMode,
            onLogout: _authStore.logout,
          );
        },
      ),
    );
  }
}
