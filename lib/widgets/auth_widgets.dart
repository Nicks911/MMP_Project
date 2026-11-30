import 'package:flutter/material.dart';

import '../app/kotaku_app.dart';
import '../security/password_hasher.dart';

/// App logo, name, and tagline shown at the top of Login and Register pages.
class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key, this.subtitle});

  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: const Color(0xFFD8F1EB),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: teal.withValues(alpha: 0.25)),
          ),
          child: const Icon(
            Icons.location_city_rounded,
            size: 34,
            color: teal,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'KotaKu Lapor',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: ink,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle ?? 'Forum Pelaporan Masalah Kota · SDG 11',
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted, fontSize: 13),
        ),
      ],
    );
  }
}

/// Inline banner for auth errors, lockouts, and notices.
class AuthStatusBanner extends StatelessWidget {
  const AuthStatusBanner({
    super.key,
    required this.icon,
    required this.color,
    required this.backgroundColor,
    required this.message,
  });

  const AuthStatusBanner.error({super.key, required this.message, IconData? icon})
    : icon = icon ?? Icons.error_outline_rounded,
      color = const Color(0xFFB91C1C),
      backgroundColor = const Color(0xFFFEE2E2);

  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Explains that self-registered accounts always start with the Warga role.
class RoleInfoNotice extends StatelessWidget {
  const RoleInfoNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: teal.withValues(alpha: 0.25)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, color: teal, size: 18),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Akun baru otomatis terdaftar sebagai Warga. Peran Operator, '
              'Petugas, atau Admin hanya dapat diberikan oleh Admin.',
              style: TextStyle(color: ink, fontSize: 12, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class PasswordStrengthMeter extends StatelessWidget {
  const PasswordStrengthMeter({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final score = AuthValidator.passwordStrengthScore(password);
    final (label, color) = switch (score) {
      0 => ('Belum diisi', muted),
      1 => ('Lemah', const Color(0xFFDC2626)),
      2 => ('Cukup', const Color(0xFFD97706)),
      3 => ('Baik', const Color(0xFF2563EB)),
      _ => ('Kuat', teal),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(4, (index) {
            final active = index < score;
            return Expanded(
              child: Container(
                height: 5,
                margin: EdgeInsets.only(right: index < 3 ? 6 : 0),
                decoration: BoxDecoration(
                  color: active ? color : border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              'Kekuatan: $label',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Text(
              '· Min. 8 karakter, huruf besar, huruf kecil, angka',
              style: TextStyle(color: muted, fontSize: 11),
            ),
          ],
        ),
      ],
    );
  }
}

class AuthSecurityFooter extends StatelessWidget {
  const AuthSecurityFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.verified_user_outlined, size: 15, color: muted),
        SizedBox(width: 6),
        Flexible(
          child: Text(
            'Proteksi hash PBKDF2, pembatasan percobaan & guard 4 peran aktif.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, fontSize: 11.5),
          ),
        ),
      ],
    );
  }
}
