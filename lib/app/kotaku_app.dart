import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../screens/citizen_shell.dart';
import '../screens/login_page.dart';
import '../screens/role_dashboard_shell.dart';
import '../state/auth_store.dart';
import '../state/citizen_store.dart';

const teal = Color(0xFF0F9D8A);
const ink = Color(0xFF1F2933);
const muted = Color(0xFF6B7785);
const canvas = Color(0xFFF7F9FA);
const border = Color(0xFFE4E8EC);

class KotaKuApp extends StatefulWidget {
  const KotaKuApp({super.key, this.authStore});

  final AuthStore? authStore;

  @override
  State<KotaKuApp> createState() => _KotaKuAppState();
}

class _KotaKuAppState extends State<KotaKuApp> {
  late AuthStore _authStore;
  late bool _ownsAuthStore;
  late final CitizenStore _citizenStore;

  @override
  void initState() {
    super.initState();
    _ownsAuthStore = widget.authStore == null;
    _authStore = widget.authStore ?? AuthStore();
    _citizenStore = CitizenStore();
    _authStore.addListener(_syncActiveUser);
    _syncActiveUser();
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
      _authStore = widget.authStore ?? AuthStore();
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
      _citizenStore.setActiveUserName(user.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KotaKu Lapor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: teal,
          primary: teal,
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: canvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: canvas,
          foregroundColor: ink,
          centerTitle: false,
          surfaceTintColor: Colors.transparent,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: border),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: teal, width: 1.5),
          ),
        ),
      ),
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
              onLogout: _authStore.logout,
            );
          }

          return RoleDashboardShell(
            key: ValueKey('role-shell-${user.id}'),
            user: user,
            authStore: _authStore,
            reportStore: _citizenStore,
            onLogout: _authStore.logout,
          );
        },
      ),
    );
  }
}
