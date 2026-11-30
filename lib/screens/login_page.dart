import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/kotaku_app.dart';
import '../data/demo_accounts.dart';
import '../security/password_hasher.dart';
import '../state/auth_store.dart';

enum _AuthMode { login, register }

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.authStore,
    this.showDemoCredentials = kDebugMode,
  });

  final AuthStore authStore;
  final bool showDemoCredentials;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  _AuthMode _mode = _AuthMode.login;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _errorMessage;
  AuthStatus? _errorStatus;
  Timer? _lockoutTimer;

  @override
  void initState() {
    super.initState();
    widget.authStore.addListener(_handleAuthStoreChange);
    if (widget.authStore.isLockedOut) {
      _startLockoutTicker();
    }
  }

  @override
  void dispose() {
    widget.authStore.removeListener(_handleAuthStoreChange);
    _lockoutTimer?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleAuthStoreChange() {
    if (!mounted) return;
    if (widget.authStore.isLockedOut) {
      _startLockoutTicker();
    }
    setState(() {});
  }

  void _startLockoutTicker() {
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (!widget.authStore.isLockedOut) {
        timer.cancel();
        setState(() {
          if (_errorStatus == AuthStatus.lockedOut) {
            _errorMessage = null;
            _errorStatus = null;
          }
        });
      } else {
        setState(() {});
      }
    });
  }

  void _switchMode(_AuthMode newMode) {
    if (_mode == newMode) return;
    setState(() {
      _mode = newMode;
      _errorMessage = null;
      _errorStatus = null;
      _passwordController.clear();
      _confirmPasswordController.clear();
      _obscurePassword = true;
      _obscureConfirmPassword = true;
    });
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _errorStatus = null;
    });

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    final AuthResult result;
    if (_mode == _AuthMode.login) {
      result = widget.authStore.login(
        email: _emailController.text,
        password: _passwordController.text,
      );
    } else {
      result = widget.authStore.registerCitizen(
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
    }

    if (!mounted) return;
    if (result.isSuccess) {
      _passwordController.clear();
      _confirmPasswordController.clear();
      return;
    }

    setState(() {
      _errorMessage = result.message;
      _errorStatus = result.status;
    });
    if (result.status == AuthStatus.lockedOut) {
      _startLockoutTicker();
    }
  }

  void _fillDemoCredential(
    DemoCredentialPreview credential, {
    bool autoSubmit = false,
  }) {
    setState(() {
      _mode = _AuthMode.login;
      _errorMessage = null;
      _errorStatus = null;
      _emailController.text = credential.email;
      _passwordController.text = credential.password;
      _obscurePassword = true;
    });

    if (autoSubmit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _submit();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Data ${credential.role.label} diisikan ke form login.',
          ),
        ),
      );
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final dialogFormKey = GlobalKey<FormState>();

    final submitted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Lupa Kata Sandi'),
        content: Form(
          key: dialogFormKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Masukkan email akun Anda untuk menerima tautan pengaturan '
                'ulang kata sandi.',
                style: TextStyle(color: muted, fontSize: 13, height: 1.4),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: resetEmailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'nama@kotaku.id',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: AuthValidator.validateEmail,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (dialogFormKey.currentState?.validate() ?? false) {
                widget.authStore.requestPasswordReset(
                  resetEmailController.text,
                );
                Navigator.pop(context, true);
              }
            },
            child: const Text('Kirim Tautan'),
          ),
        ],
      ),
    );

    resetEmailController.dispose();

    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(AuthStore.passwordResetNeutralMessage),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLockedOut = widget.authStore.isLockedOut;
    final lockoutSeconds = widget.authStore.remainingLockoutSeconds;
    final isRegister = _mode == _AuthMode.register;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHeader(),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SegmentedButton<_AuthMode>(
                              segments: const [
                                ButtonSegment(
                                  value: _AuthMode.login,
                                  label: Text(
                                    'Masuk',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                ButtonSegment(
                                  value: _AuthMode.register,
                                  label: Text(
                                    'Daftar',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                              selected: {_mode},
                              showSelectedIcon: false,
                              onSelectionChanged: (selection) =>
                                  _switchMode(selection.first),
                            ),
                            const SizedBox(height: 18),
                            if (isRegister) ...[
                              _RoleInfoNotice(),
                              const SizedBox(height: 14),
                              TextFormField(
                                key: const ValueKey('register-name-input'),
                                controller: _nameController,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.name],
                                decoration: const InputDecoration(
                                  labelText: 'Nama Lengkap',
                                  hintText: 'Contoh: Rina Pratama',
                                  prefixIcon: Icon(Icons.badge_outlined),
                                ),
                                validator: AuthValidator.validateName,
                              ),
                              const SizedBox(height: 14),
                            ],
                            TextFormField(
                              key: const ValueKey('login-email-input'),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autocorrect: false,
                              enableSuggestions: false,
                              autofillHints: const [AutofillHints.email],
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                hintText: 'nama@kotaku.id',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                              validator: AuthValidator.validateEmail,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              key: const ValueKey('login-password-input'),
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              autocorrect: false,
                              enableSuggestions: false,
                              enableIMEPersonalizedLearning: false,
                              textInputAction: isRegister
                                  ? TextInputAction.next
                                  : TextInputAction.done,
                              autofillHints: isRegister
                                  ? const [AutofillHints.newPassword]
                                  : const [AutofillHints.password],
                              onChanged: (_) {
                                if (isRegister) setState(() {});
                              },
                              onFieldSubmitted: (_) {
                                if (!isRegister && !isLockedOut) _submit();
                              },
                              decoration: InputDecoration(
                                labelText: 'Kata Sandi',
                                hintText: 'Minimal 8 karakter',
                                prefixIcon: const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? 'Tampilkan kata sandi'
                                      : 'Sembunyikan kata sandi',
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: isRegister
                                  ? AuthValidator.validateRegistrationPassword
                                  : AuthValidator.validateLoginPassword,
                            ),
                            if (isRegister) ...[
                              const SizedBox(height: 10),
                              _PasswordStrengthMeter(
                                password: _passwordController.text,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                key: const ValueKey(
                                  'register-confirm-password-input',
                                ),
                                controller: _confirmPasswordController,
                                obscureText: _obscureConfirmPassword,
                                autocorrect: false,
                                enableSuggestions: false,
                                enableIMEPersonalizedLearning: false,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submit(),
                                decoration: InputDecoration(
                                  labelText: 'Konfirmasi Kata Sandi',
                                  hintText: 'Ulangi kata sandi',
                                  prefixIcon: const Icon(
                                    Icons.verified_user_outlined,
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: _obscureConfirmPassword
                                        ? 'Tampilkan konfirmasi kata sandi'
                                        : 'Sembunyikan konfirmasi kata sandi',
                                    onPressed: () => setState(
                                      () => _obscureConfirmPassword =
                                          !_obscureConfirmPassword,
                                    ),
                                    icon: Icon(
                                      _obscureConfirmPassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: (value) {
                                  if ((value ?? '').isEmpty) {
                                    return 'Konfirmasi kata sandi wajib diisi.';
                                  }
                                  if (value != _passwordController.text) {
                                    return 'Konfirmasi kata sandi tidak cocok.';
                                  }
                                  return null;
                                },
                              ),
                            ] else ...[
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _showForgotPasswordDialog,
                                  child: const Text('Lupa kata sandi?'),
                                ),
                              ),
                            ],
                            if (isLockedOut) ...[
                              const SizedBox(height: 8),
                              _StatusBanner(
                                key: const ValueKey('auth-lockout-banner'),
                                icon: Icons.timer_outlined,
                                color: const Color(0xFFB45309),
                                backgroundColor: const Color(0xFFFEF3C7),
                                message:
                                    'Akses login dikunci sementara selama '
                                    '$lockoutSeconds detik karena terlalu '
                                    'banyak percobaan gagal.',
                              ),
                            ] else if (_errorMessage != null) ...[
                              const SizedBox(height: 8),
                              _StatusBanner(
                                key: const ValueKey('auth-error-banner'),
                                icon: _errorStatus == AuthStatus.accountSuspended
                                    ? Icons.block_rounded
                                    : Icons.error_outline_rounded,
                                color: const Color(0xFFB91C1C),
                                backgroundColor: const Color(0xFFFEE2E2),
                                message: _errorMessage!,
                              ),
                            ],
                            const SizedBox(height: 16),
                            FilledButton.icon(
                              key: const ValueKey('login-submit-button'),
                              onPressed: (!isRegister && isLockedOut)
                                  ? null
                                  : _submit,
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 15,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              icon: Icon(
                                isRegister
                                    ? Icons.how_to_reg_rounded
                                    : Icons.arrow_forward_rounded,
                              ),
                              label: Text(
                                isRegister
                                    ? 'Daftar sebagai Warga'
                                    : isLockedOut
                                    ? 'Tunggu $lockoutSeconds dtk'
                                    : 'Masuk ke Dashboard',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _SecurityFooter(),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (widget.showDemoCredentials) ...[
                    const SizedBox(height: 18),
                    _DemoCredentialsCard(
                      key: const ValueKey('demo-credentials-card'),
                      credentials: demoCredentialPreviews,
                      onFill: (credential) => _fillDemoCredential(credential),
                      onQuickLogin: (credential) => _fillDemoCredential(
                        credential,
                        autoSubmit: true,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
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
        const Text(
          'Forum Pelaporan Masalah Kota · SDG 11',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted, fontSize: 13),
        ),
      ],
    );
  }
}

class _RoleInfoNotice extends StatelessWidget {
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
              'Pendaftaran baru otomatis ditetapkan sebagai peran Warga. '
              'Perubahan peran hanya dapat dilakukan oleh Admin.',
              style: TextStyle(color: ink, fontSize: 12, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _PasswordStrengthMeter extends StatelessWidget {
  const _PasswordStrengthMeter({required this.password});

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

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    super.key,
    required this.icon,
    required this.color,
    required this.backgroundColor,
    required this.message,
  });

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

class _SecurityFooter extends StatelessWidget {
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

class _DemoCredentialsCard extends StatelessWidget {
  const _DemoCredentialsCard({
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
              _CredentialChip(
                label: 'Email',
                value: credential.email,
              ),
              _CredentialChip(
                label: 'Sandi',
                value: credential.password,
              ),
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
