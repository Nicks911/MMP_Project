import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/kotaku_app.dart';
import '../data/demo_accounts.dart';

/// Temporary debug-only panel listing hardcoded test accounts for each role
/// (Spec Section 6 #10: Mode Demo Quick-Login).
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
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Icon(Icons.science_outlined, color: teal, size: 19),
                const Text(
                  'Data Login Demo (Sementara)',
                  style: TextStyle(
                    color: ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Mode Debug',
                    style: TextStyle(
                      color: Color(0xFF92400E),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Gunakan akun hardcoded berikut untuk menguji alur 4 peran '
              '(Warga, Operator, Petugas, Admin) serta blokir akun suspended. '
              'Panel ini otomatis disembunyikan pada build rilis.',
              style: TextStyle(color: muted, fontSize: 12, height: 1.4),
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
    final badgeColor = credential.isSuspended
        ? const Color(0xFFDC2626)
        : credential.role.color;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      credential.isSuspended
                          ? Icons.block_rounded
                          : credential.role.icon,
                      size: 13,
                      color: badgeColor,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        credential.isSuspended
                            ? '${credential.role.label} · Suspended'
                            : credential.role.label,
                        style: TextStyle(
                          color: badgeColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                credential.name,
                style: const TextStyle(
                  color: ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            credential.note,
            style: const TextStyle(color: muted, fontSize: 11.5),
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
                  visualDensity: VisualDensity.compact,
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
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
                icon: Icon(
                  credential.isSuspended
                      ? Icons.gpp_bad_outlined
                      : Icons.flash_on_rounded,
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
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: value));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
            content: Text('$label disalin ke clipboard.'),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: border),
        ),
        child: Wrap(
          spacing: 4,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '$label:',
              style: const TextStyle(color: muted, fontSize: 11),
            ),
            Text(
              value,
              style: const TextStyle(
                color: ink,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                fontFamily: 'monospace',
              ),
            ),
            const Icon(Icons.copy_rounded, size: 12, color: muted),
          ],
        ),
      ),
    );
  }
}
