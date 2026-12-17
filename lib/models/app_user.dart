import 'package:cloud_firestore/cloud_firestore.dart';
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

  static UserRole fromName(String? value) {
    for (final role in UserRole.values) {
      if (role.name == value) return role;
    }
    return UserRole.warga;
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.photoUrl,
    this.isSuspended = false,
    this.suspendedReason,
    this.points = 0,
    this.badgesCount = 0,
  });

  factory AppUser.fromFirestore(Map<String, dynamic> data, {String? id}) {
    return AppUser(
      id: (data['id'] as String?) ?? id ?? '',
      name: (data['name'] as String?)?.trim().isNotEmpty == true
          ? (data['name'] as String).trim()
          : 'Pengguna',
      email: (data['email'] as String?) ?? '',
      role: UserRole.fromName(data['role'] as String?),
      photoUrl: data['photoUrl'] as String?,
      isSuspended: (data['isSuspended'] as bool?) ?? false,
      suspendedReason: data['suspendedReason'] as String?,
      points: (data['points'] as num?)?.toInt() ?? 0,
      badgesCount: (data['badgesCount'] as num?)?.toInt() ?? 0,
    );
  }

  static const String guestId = 'guest';

  static const AppUser guest = AppUser(
    id: guestId,
    name: 'Tamu',
    email: '',
    role: UserRole.warga,
  );

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String? photoUrl;
  final bool isSuspended;
  final String? suspendedReason;
  final int points;
  final int badgesCount;

  bool get isGuest => id == guestId;

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? role.label : parts.first;
  }

  String get initials {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return role.label[0].toUpperCase();
    return trimmed[0].toUpperCase();
  }

  AppUser copyWith({
    String? id,
    String? name,
    String? email,
    UserRole? role,
    String? photoUrl,
    bool clearPhotoUrl = false,
    bool? isSuspended,
    String? suspendedReason,
    int? points,
    int? badgesCount,
  }) {
    return AppUser(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      photoUrl: clearPhotoUrl ? null : (photoUrl ?? this.photoUrl),
      isSuspended: isSuspended ?? this.isSuspended,
      suspendedReason: suspendedReason ?? this.suspendedReason,
      points: points ?? this.points,
      badgesCount: badgesCount ?? this.badgesCount,
    );
  }

  Map<String, dynamic> toFirestore({
    bool includeCreatedAt = false,
    DateTime? timestamp,
  }) {
    final ts = Timestamp.fromDate(timestamp ?? DateTime.now());
    final cleanPhotoUrl = photoUrl?.trim();
    final hasValidPhoto = cleanPhotoUrl != null &&
        cleanPhotoUrl.isNotEmpty &&
        (((cleanPhotoUrl.startsWith('https://') ||
                    cleanPhotoUrl.startsWith('http://')) &&
                cleanPhotoUrl.length <= 1000) ||
            (cleanPhotoUrl.length <= 250000 &&
                RegExp(
                  r'^data:image/(jpeg|jpg|png|webp);base64,[A-Za-z0-9+/=]+$',
                ).hasMatch(cleanPhotoUrl)));
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role.name,
      if (hasValidPhoto) 'photoUrl': cleanPhotoUrl,
      'isSuspended': isSuspended,
      'suspendedReason': suspendedReason,
      'points': points,
      'badgesCount': badgesCount,
      if (includeCreatedAt) 'createdAt': ts,
      'updatedAt': ts,
    };
  }
}
