import 'package:flutter/material.dart';

enum UserRole {
  warga(
    label: 'Warga',
    subtitle: 'Pelapor & Forum Masyarakat',
    color: Color(0xFF0F6E6E),
    icon: Icons.person_outline_rounded,
  ),
  operator(
    label: 'Operator',
    subtitle: 'Penugasan & Verifikasi Laporan',
    color: Color(0xFF075985),
    icon: Icons.assignment_ind_outlined,
  ),
  petugas(
    label: 'Petugas',
    subtitle: 'Penanganan Lapangan',
    color: Color(0xFF92400E),
    icon: Icons.engineering_outlined,
  ),
  admin(
    label: 'Admin',
    subtitle: 'Moderator & Pengelola Akun',
    color: Color(0xFF5B21B6),
    icon: Icons.admin_panel_settings_outlined,
  );

  const UserRole({
    required this.label,
    required this.subtitle,
    required this.color,
    required this.icon,
  });

  final String label;
  final String subtitle;
  final Color color;
  final IconData icon;
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.isSuspended = false,
    this.suspendedReason,
    this.points = 0,
    this.badgesCount = 0,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final bool isSuspended;
  final String? suspendedReason;
  final int points;
  final int badgesCount;

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? role.label : parts.first;
  }

  String get initials {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return role.label[0].toUpperCase();
    return trimmed[0].toUpperCase();
  }
}
