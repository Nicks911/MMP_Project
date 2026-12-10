import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../security/password_hasher.dart';

/// Compact header shown at the top of Login and Register pages (`design.md` 6.1 #2):
/// 36 dp logo icon + application name + concise action title.
class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key, this.title, this.subtitle});

  final String? title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.primarySoft,
                borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
                border: Border.all(color: c.primary.withValues(alpha: 0.25)),
              ),
              child: Icon(
                Icons.location_city_rounded,
                size: 20,
                color: c.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'KotaKu Lapor',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
        if (title != null || subtitle != null) const SizedBox(height: 12),
        if (title != null)
          Text(
            title!,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(
            subtitle!,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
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
  }) : _useThemeDanger = false;

  const AuthStatusBanner.error({super.key, required this.message, IconData? icon})
    : icon = icon ?? Icons.error_outline_rounded,
      color = const Color(0xFFB91C1C),
      backgroundColor = const Color(0xFFFEE2E2),
      _useThemeDanger = true;

  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final String message;
  final bool _useThemeDanger;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final fg = _useThemeDanger ? c.danger : color;
    final bg = _useThemeDanger ? c.dangerSoft : backgroundColor;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: fg, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w500,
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
    final c = KotaKuColors.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.primarySoft,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        border: Border.all(color: c.primary.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, color: c.primary, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Akun baru terdaftar sebagai Warga. Peran Operator, Petugas, '
              'atau Admin hanya dapat ditetapkan oleh Admin.',
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 12,
                height: 1.4,
              ),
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
    final c = KotaKuColors.of(context);
    final score = AuthValidator.passwordStrengthScore(password);
    final (label, color) = switch (score) {
      0 => ('Belum diisi', c.textMuted),
      1 => ('Lemah', c.danger),
      2 => ('Cukup', c.warningFg),
      3 => ('Baik', const Color(0xFF075985)),
      _ => ('Kuat', c.primary),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(4, (index) {
            final active = index < score;
            return Expanded(
              child: Container(
                height: 4,
                margin: EdgeInsets.only(right: index < 3 ? 6 : 0),
                decoration: BoxDecoration(
                  color: active ? color : c.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          children: [
            Text(
              'Kekuatan: $label',
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '· Min. 8 karakter, huruf besar, huruf kecil, angka',
              style: TextStyle(color: c.textMuted, fontSize: 12),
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
    final c = KotaKuColors.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.verified_user_outlined, size: 15, color: c.textMuted),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Hash PBKDF2, batas percobaan & kontrol 4 peran aktif.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.textMuted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

/// "Masuk / Daftar dengan Google" divider and outlined button aligned with
/// `design.md` (48 dp height, 10 dp radius, 1 px border).
class GoogleAuthSection extends StatelessWidget {
  const GoogleAuthSection({
    super.key,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Divider(color: c.border, height: 1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'atau',
                style: TextStyle(color: c.textMuted, fontSize: 12),
              ),
            ),
            Expanded(child: Divider(color: c.border, height: 1)),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          key: buttonKey,
          onPressed: isLoading ? null : onPressed,
          style: OutlinedButton.styleFrom(
            backgroundColor: c.surface,
            foregroundColor: c.textPrimary,
            side: BorderSide(color: c.border, width: 1),
          ),
          child: isLoading
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: c.primary,
                  ),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const _GoogleMark(size: 18),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: const _GoogleMarkPainter(),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  const _GoogleMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.21;
    final radius = (size.width - strokeWidth) / 2;
    final center = Offset(size.width / 2, size.height / 2);
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    const pi = 3.141592653589793;
    // Red top arc
    canvas.drawArc(rect, -pi * 0.78, pi * 0.56, false, arcPaint(const Color(0xFFEA4335)));
    // Yellow left arc
    canvas.drawArc(rect, pi * 0.78, pi * 0.44, false, arcPaint(const Color(0xFFFBBC05)));
    // Green bottom arc
    canvas.drawArc(rect, pi * 0.20, pi * 0.58, false, arcPaint(const Color(0xFF34A853)));
    // Blue right-lower arc
    canvas.drawArc(rect, -pi * 0.04, pi * 0.26, false, arcPaint(const Color(0xFF4285F4)));

    // Horizontal blue bar of the "G"
    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..style = PaintingStyle.fill;
    canvas.drawRect(
      Rect.fromLTWH(
        center.dx,
        center.dy - strokeWidth / 2,
        size.width / 2,
        strokeWidth,
      ),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
