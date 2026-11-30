import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/design_tokens.dart';
import '../data/demo_accounts.dart';

/// Temporary debug-only panel listing hardcoded test accounts for each role
/// (`design.md` 6.1 #2: debug-only demo quick-login for 4 actors).
class DemoCredentialsCard extends StatelessWidget {
  const DemoCredentialsCard({
    super.key,
    required this.credentials,
    required this.onFill,
    required this.onQuickLogin,
  });

  final List<DemoCredentialPreview> credentials;
  final ValueChanged<DemoCredentialPreview> onFill;
  final ValueChanged<DemoCredentialPreview> onQuickLogin;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(Icons.science_outlined, color: c.primary, size: 18),
                Text(
                  'Akun Demo (Debug)',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: c.warningBg,
                    borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
                  ),
                  child: Text(
                    'Mode Debug',
                    style: TextStyle(
                      color: c.warningFg,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Pilih akun uji untuk 4 peran atau uji blokir akun suspended.',
              style: TextStyle(
                color: c.textSecondary,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            ...credentials.map(
              (credential) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DemoAccountTile(
                  credential: credential,
                  onFill: () => onFill(credential),
                  onQuickLogin: () => onQuickLogin(credential),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoAccountTile extends StatelessWidget {
  const _DemoAccountTile({
    required this.credential,
    required this.onFill,
    required this.onQuickLogin,
  });

  final DemoCredentialPreview credential;
  final VoidCallback onFill;
  final VoidCallback onQuickLogin;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badgeFg = credential.isSuspended
        ? c.danger
        : (isDark ? c.primary : credential.role.color);
    final badgeBg = credential.isSuspended
        ? c.dangerSoft
        : (isDark
            ? c.primarySoft
            : credential.role.color.withValues(alpha: 0.12));

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: BorderRadius.circular(KotaKuLayout.radiusButton),
        border: Border.all(color: c.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      credential.isSuspended
                          ? Icons.block_rounded
                          : credential.role.icon,
                      size: 14,
                      color: badgeFg,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        credential.isSuspended
                            ? '${credential.role.label} · Suspended'
                            : credential.role.label,
                        style: TextStyle(
                          color: badgeFg,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                credential.name,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            credential.note,
            style: TextStyle(color: c.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _CredentialChip(label: 'Email', value: credential.email),
              _CredentialChip(label: 'Sandi', value: credential.password),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                key: ValueKey('fill-login-${credential.email}'),
                onPressed: onFill,
                style: OutlinedButton.styleFrom(
                  backgroundColor: c.surface,
                  minimumSize: const Size(48, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                icon: const Icon(Icons.edit_note_rounded, size: 16),
                label: const Text('Isi Form', style: TextStyle(fontSize: 12)),
              ),
              FilledButton.tonalIcon(
                key: ValueKey('quick-login-${credential.email}'),
                onPressed: onQuickLogin,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(48, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                icon: Icon(
                  credential.isSuspended
                      ? Icons.gpp_bad_outlined
                      : Icons.login_rounded,
                  size: 16,
                ),
                label: Text(
                  credential.isSuspended ? 'Uji Blokir' : 'Masuk Cepat',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CredentialChip extends StatelessWidget {
  const _CredentialChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: value));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text('$label disalin ke clipboard.'),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(KotaKuLayout.radiusChip),
          border: Border.all(color: c.border, width: 1),
        ),
        child: Wrap(
          spacing: 4,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '$label:',
              style: TextStyle(color: c.textMuted, fontSize: 12),
            ),
            Text(
              value,
              style: TextStyle(
                color: c.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
              ),
            ),
            Icon(Icons.copy_rounded, size: 13, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}
