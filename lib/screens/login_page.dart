import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app/kotaku_app.dart';
import '../data/demo_accounts.dart';
import '../security/password_hasher.dart';
import '../state/auth_store.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/demo_credentials_card.dart';
import 'register_page.dart';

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
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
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
    _emailController.dispose();
    _passwordController.dispose();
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

  void _openRegisterPage() {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _errorStatus = null;
      _passwordController.clear();
      _obscurePassword = true;
    });
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegisterPage(
          authStore: widget.authStore,
          initialEmail: _emailController.text,
        ),
      ),
    );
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

    final result = widget.authStore.login(
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;
    if (result.isSuccess) {
      _passwordController.clear();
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
                  const AuthBrandHeader(),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: AutofillGroup(
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Masuk ke Akun',
                                style: TextStyle(
                                  color: ink,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Gunakan email dan kata sandi yang terdaftar.',
                                style: TextStyle(color: muted, fontSize: 13),
                              ),
                              const SizedBox(height: 18),
                              TextFormField(
                                key: const ValueKey('login-email-input'),
                                controller: _emailController,
                                maxLength: AuthValidator.maxEmailLength,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                enableSuggestions: false,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  hintText: 'nama@kotaku.id',
                                  prefixIcon: Icon(Icons.email_outlined),
                                  counterText: '',
                                ),
                                validator: AuthValidator.validateEmail,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                key: const ValueKey('login-password-input'),
                                controller: _passwordController,
                                maxLength: AuthValidator.maxPasswordLength,
                                obscureText: _obscurePassword,
                                autocorrect: false,
                                enableSuggestions: false,
                                enableIMEPersonalizedLearning: false,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                onFieldSubmitted: (_) {
                                  if (!isLockedOut) _submit();
                                },
                                decoration: InputDecoration(
                                  labelText: 'Kata Sandi',
                                  hintText: 'Minimal 8 karakter',
                                  counterText: '',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: _obscurePassword
                                        ? 'Tampilkan kata sandi'
                                        : 'Sembunyikan kata sandi',
                                    onPressed: () => setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    ),
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: AuthValidator.validateLoginPassword,
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _showForgotPasswordDialog,
                                  child: const Text('Lupa kata sandi?'),
                                ),
                              ),
                              if (isLockedOut) ...[
                                const SizedBox(height: 8),
                                AuthStatusBanner(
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
                                AuthStatusBanner.error(
                                  key: const ValueKey('auth-error-banner'),
                                  icon:
                                      _errorStatus ==
                                          AuthStatus.accountSuspended
                                      ? Icons.block_rounded
                                      : Icons.error_outline_rounded,
                                  message: _errorMessage!,
                                ),
                              ],
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                key: const ValueKey('login-submit-button'),
                                onPressed: isLockedOut ? null : _submit,
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: const Icon(Icons.arrow_forward_rounded),
                                label: Text(
                                  isLockedOut
                                      ? 'Tunggu $lockoutSeconds dtk'
                                      : 'Masuk ke Dashboard',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Text(
                                    'Belum punya akun?',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                  TextButton(
                                    key: const ValueKey('open-register-button'),
                                    onPressed: _openRegisterPage,
                                    child: const Text('Daftar sebagai Warga'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const AuthSecurityFooter(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (widget.showDemoCredentials) ...[
                    const SizedBox(height: 18),
                    DemoCredentialsCard(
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
}
