import 'dart:async';

import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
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
    this.showDemoCredentials = const bool.fromEnvironment(
      'SHOW_DEMO_CREDENTIALS',
      defaultValue: false,
    ),
    this.onContinueAsGuest,
  });

  final AuthStore authStore;
  final bool showDemoCredentials;
  final VoidCallback? onContinueAsGuest;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocusNode = FocusNode();
  final _togglePasswordFocusNode = FocusNode(
    skipTraversal: true,
    canRequestFocus: false,
  );

  bool _obscurePassword = true;
  bool _submitting = false;
  bool _googleSubmitting = false;
  bool _hasAttemptedSubmit = false;
  String? _errorMessage;
  AuthStatus? _errorStatus;
  Timer? _lockoutTimer;

  bool get _isBusy => _submitting || _googleSubmitting;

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
    _passwordFocusNode.dispose();
    _togglePasswordFocusNode.dispose();
    super.dispose();
  }

  void _setControllerText(TextEditingController controller, String text) {
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
      composing: TextRange.empty,
    );
  }

  /// Workaround for Flutter 3.47 Web bug (#192102) where toggling `obscureText`
  /// while focused drops the DOM input connection on subsequent blur/refocus.
  void _toggleObscurePassword() {
    final hadFocus = _passwordFocusNode.hasFocus;
    if (hadFocus) {
      _passwordFocusNode.unfocus();
    }
    setState(() => _obscurePassword = !_obscurePassword);
    if (hadFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _passwordFocusNode.requestFocus();
      });
    }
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
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _errorMessage = null;
      _errorStatus = null;
      _hasAttemptedSubmit = false;
      _setControllerText(_passwordController, '');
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

  Future<void> _submit() async {
    if (_isBusy) return;
    // Unfocus before validation so Flutter Web (#95553) never leaves a dead
    // DOM input connection attached when validation fails.
    FocusManager.instance.primaryFocus?.unfocus();

    if (!_hasAttemptedSubmit || _errorMessage != null || _errorStatus != null) {
      setState(() {
        _hasAttemptedSubmit = true;
        _errorMessage = null;
        _errorStatus = null;
      });
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _submitting = true);
    try {
      final result = await widget.authStore.loginAsync(
        email: _emailController.text,
        password: _passwordController.text,
      );

      if (!mounted) return;
      if (result.isSuccess) {
        _setControllerText(_passwordController, '');
        setState(() => _submitting = false);
        return;
      }

      setState(() {
        _submitting = false;
        _errorMessage = result.message;
        _errorStatus = result.status;
      });
      if (result.status == AuthStatus.lockedOut) {
        _startLockoutTicker();
      }
    } catch (error) {
      debugPrint('LoginPage._submit error: $error');
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage =
            'Gagal memproses permintaan masuk. Silakan coba lagi.';
        _errorStatus = AuthStatus.validationError;
      });
    } finally {
      if (mounted && _submitting) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _submitGoogle() async {
    if (_isBusy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _errorMessage = null;
      _errorStatus = null;
      _googleSubmitting = true;
    });

    try {
      final result = await widget.authStore.signInWithGoogleAsync();
      if (!mounted) return;

      if (result.isSuccess) {
        _setControllerText(_passwordController, '');
        setState(() => _googleSubmitting = false);
        return;
      }

      if (result.status == AuthStatus.cancelled) {
        setState(() => _googleSubmitting = false);
        return;
      }

      setState(() {
        _googleSubmitting = false;
        _errorMessage = result.message;
        _errorStatus = result.status;
      });
      if (result.status == AuthStatus.lockedOut) {
        _startLockoutTicker();
      }
    } catch (error) {
      debugPrint('LoginPage._submitGoogle error: $error');
      if (!mounted) return;
      setState(() {
        _googleSubmitting = false;
        _errorMessage = 'Gagal masuk dengan Google. Silakan coba lagi.';
        _errorStatus = AuthStatus.validationError;
      });
    } finally {
      if (mounted && _googleSubmitting) {
        setState(() => _googleSubmitting = false);
      }
    }
  }

  void _fillDemoCredential(
    DemoCredentialPreview credential, {
    bool autoSubmit = false,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _errorMessage = null;
      _errorStatus = null;
      _setControllerText(_emailController, credential.email);
      _setControllerText(_passwordController, credential.password);
      _obscurePassword = true;
    });

    if (autoSubmit) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _submit();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Data ${credential.role.label} diisikan ke form masuk.',
          ),
        ),
      );
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final resultMessage = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ForgotPasswordDialog(
        initialEmail: _emailController.text.trim(),
        authStore: widget.authStore,
      ),
    );

    if (resultMessage != null && resultMessage.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(resultMessage)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    final isLockedOut = widget.authStore.isLockedOut;
    final lockoutSeconds = widget.authStore.remainingLockoutSeconds;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              KotaKuLayout.screenPaddingX,
              32,
              KotaKuLayout.screenPaddingX,
              32,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AuthBrandHeader(
                    title: 'Masuk',
                    subtitle: 'Gunakan email dan kata sandi akun terdaftar.',
                  ),
                  const SizedBox(height: KotaKuLayout.sectionGap),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: AbsorbPointer(
                        absorbing: _isBusy,
                        child: Form(
                          key: _formKey,
                          autovalidateMode: _hasAttemptedSubmit
                              ? AutovalidateMode.onUserInteraction
                              : AutovalidateMode.disabled,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                key: const ValueKey('login-email-input'),
                                controller: _emailController,
                                maxLength: AuthValidator.maxEmailLength,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                enableSuggestions: false,
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  hintText: 'nama@kotaku.id',
                                  prefixIcon: Icon(Icons.email_outlined),
                                  counterText: '',
                                ),
                                validator: AuthValidator.validateEmail,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                key: const ValueKey('login-password-input'),
                                controller: _passwordController,
                                focusNode: _passwordFocusNode,
                                maxLength: AuthValidator.maxPasswordLength,
                                keyboardType: TextInputType.visiblePassword,
                                obscureText: _obscurePassword,
                                autocorrect: false,
                                enableSuggestions: false,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) {
                                  if (!isLockedOut && !_isBusy) _submit();
                                },
                                decoration: InputDecoration(
                                  labelText: 'Kata Sandi',
                                  hintText: 'Minimal 8 karakter',
                                  counterText: '',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: IconButton(
                                    focusNode: _togglePasswordFocusNode,
                                    tooltip: _obscurePassword
                                        ? 'Tampilkan kata sandi'
                                        : 'Sembunyikan kata sandi',
                                    onPressed: _toggleObscurePassword,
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
                                const SizedBox(height: 6),
                                AuthStatusBanner(
                                  key: const ValueKey('auth-lockout-banner'),
                                  icon: Icons.timer_outlined,
                                  color: c.warningFg,
                                  backgroundColor: c.warningBg,
                                  message:
                                      'Akses login dikunci sementara selama '
                                      '$lockoutSeconds detik karena terlalu '
                                      'banyak percobaan gagal.',
                                ),
                              ] else if (_errorMessage != null) ...[
                                const SizedBox(height: 6),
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
                              const SizedBox(height: 14),
                              FilledButton(
                                key: const ValueKey('login-submit-button'),
                                onPressed:
                                    (isLockedOut || _isBusy) ? null : _submit,
                                child: _submitting
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: c.onPrimary,
                                        ),
                                      )
                                    : Text(
                                        isLockedOut
                                            ? 'Tunggu $lockoutSeconds dtk'
                                            : 'Masuk',
                                      ),
                              ),
                              const SizedBox(height: 12),
                              GoogleAuthSection(
                                buttonKey: const ValueKey(
                                  'login-google-button',
                                ),
                                label: 'Masuk dengan Google',
                                isLoading: _googleSubmitting,
                                onPressed: (isLockedOut || _isBusy)
                                    ? null
                                    : _submitGoogle,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Belum punya akun?',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  TextButton(
                                    key: const ValueKey('open-register-button'),
                                    onPressed: _openRegisterPage,
                                    child: const Text('Daftar Akun'),
                                  ),
                                ],
                              ),
                              if (widget.onContinueAsGuest != null) ...[
                                const SizedBox(height: 2),
                                TextButton.icon(
                                  key: const ValueKey(
                                    'login-continue-guest-button',
                                  ),
                                  onPressed: _isBusy
                                      ? null
                                      : widget.onContinueAsGuest,
                                  icon: const Icon(
                                    Icons.visibility_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Lanjut sebagai Tamu'),
                                ),
                              ],
                              const SizedBox(height: 4),
                              const AuthSecurityFooter(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (widget.showDemoCredentials) ...[
                    const SizedBox(height: KotaKuLayout.sectionGap),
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

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({
    required this.initialEmail,
    required this.authStore,
  });

  final String initialEmail;
  final AuthStore authStore;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  bool _sending = false;
  String? _dialogError;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _sending = true;
      _dialogError = null;
    });
    final result = await widget.authStore.requestPasswordResetAsync(
      _emailController.text,
    );
    if (!mounted) return;
    if (result.isSuccess) {
      Navigator.of(context).pop(result.message);
    } else {
      setState(() {
        _sending = false;
        _dialogError = result.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return AlertDialog(
      title: const Text('Lupa Kata Sandi'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Masukkan email akun Anda untuk menerima tautan pengaturan '
                'ulang kata sandi.',
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailController,
                enabled: !_sending,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  hintText: 'nama@kotaku.id',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: AuthValidator.validateEmail,
              ),
              if (_dialogError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _dialogError!,
                  style: TextStyle(
                    color: c.danger,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _sending ? null : () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _sending ? null : _submit,
          child: _sending
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Kirim Tautan'),
        ),
      ],
    );
  }
}
