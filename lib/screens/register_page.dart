import 'package:flutter/material.dart';

import '../app/design_tokens.dart';
import '../security/password_hasher.dart';
import '../state/auth_store.dart';
import '../widgets/auth_widgets.dart';

/// Citizen self-registration (Spec 5.1): name, email, password (min. 8 chars).
/// New accounts always get the Warga role. Accounts are kept in memory by
/// [AuthStore] until Firebase Auth is connected.
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, required this.authStore, this.initialEmail});

  final AuthStore authStore;
  final String? initialEmail;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  late final TextEditingController _emailController;
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _passwordFocusNode = FocusNode();
  final _confirmPasswordFocusNode = FocusNode();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _submitting = false;
  bool _googleSubmitting = false;
  String? _errorMessage;

  bool get _isBusy => _submitting || _googleSubmitting;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(
      text: widget.initialEmail?.trim() ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _passwordFocusNode.dispose();
    _confirmPasswordFocusNode.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isBusy) return;
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) {
      final nameValid = AuthValidator.validateName(_nameController.text) == null;
      final emailValid =
          AuthValidator.validateEmail(_emailController.text) == null;
      if (nameValid && emailValid) {
        final pwError = AuthValidator.validateRegistrationPassword(
          _passwordController.text,
          name: _nameController.text,
          email: _emailController.text,
        );
        if (pwError != null) {
          _passwordFocusNode.requestFocus();
        } else if (_confirmPasswordController.text != _passwordController.text) {
          _confirmPasswordFocusNode.requestFocus();
        }
      }
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    try {
      final result = await widget.authStore.registerCitizenAsync(
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );

      if (!mounted) return;
      if (result.isSuccess) {
        _passwordController.clear();
        _confirmPasswordController.clear();
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Akun Warga berhasil dibuat.'),
          ),
        );
        return;
      }

      setState(() {
        _submitting = false;
        _errorMessage = result.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _errorMessage = 'Gagal mendaftar: $error';
      });
    } finally {
      if (mounted && _submitting) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _submitGoogle() async {
    if (_isBusy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _googleSubmitting = true;
    });

    try {
      final result = await widget.authStore.signInWithGoogleAsync();
      if (!mounted) return;

      if (result.isSuccess) {
        _passwordController.clear();
        _confirmPasswordController.clear();
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          const SnackBar(content: Text('Berhasil masuk dengan Google.')),
        );
        return;
      }

      if (result.status == AuthStatus.cancelled) {
        setState(() => _googleSubmitting = false);
        return;
      }

      setState(() {
        _googleSubmitting = false;
        _errorMessage = result.message;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _googleSubmitting = false;
        _errorMessage = 'Gagal mendaftar dengan Google: $error';
      });
    } finally {
      if (mounted && _googleSubmitting) {
        setState(() => _googleSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KotaKuColors.of(context);
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(title: const Text('Daftar Akun')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              KotaKuLayout.screenPaddingX,
              20,
              KotaKuLayout.screenPaddingX,
              32,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AuthBrandHeader(
                    subtitle: 'Buat akun Warga untuk mengirim dan memantau laporan.',
                  ),
                  const SizedBox(height: KotaKuLayout.sectionGap),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: AutofillGroup(
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const RoleInfoNotice(),
                              const SizedBox(height: 16),
                              TextFormField(
                                key: const ValueKey('register-name-input'),
                                controller: _nameController,
                                readOnly: _isBusy,
                                maxLength: AuthValidator.maxNameLength,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.name],
                                decoration: const InputDecoration(
                                  labelText: 'Nama Lengkap',
                                  hintText: 'Contoh: Rina Pratama',
                                  prefixIcon: Icon(Icons.badge_outlined),
                                  counterText: '',
                                ),
                                validator: AuthValidator.validateName,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                key: const ValueKey('register-email-input'),
                                controller: _emailController,
                                readOnly: _isBusy,
                                maxLength: AuthValidator.maxEmailLength,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                enableSuggestions: false,
                                autofillHints: const [AutofillHints.email],
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  hintText: 'nama@email.com',
                                  prefixIcon: Icon(Icons.email_outlined),
                                  counterText: '',
                                ),
                                validator: AuthValidator.validateEmail,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                key: const ValueKey('register-password-input'),
                                controller: _passwordController,
                                focusNode: _passwordFocusNode,
                                readOnly: _isBusy,
                                maxLength: AuthValidator.maxPasswordLength,
                                obscureText: _obscurePassword,
                                autocorrect: false,
                                enableSuggestions: false,
                                enableIMEPersonalizedLearning: false,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [
                                  AutofillHints.newPassword,
                                ],
                                onChanged: (_) => setState(() {}),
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
                                validator: (value) =>
                                    AuthValidator.validateRegistrationPassword(
                                      value,
                                      name: _nameController.text,
                                      email: _emailController.text,
                                    ),
                              ),
                              const SizedBox(height: 10),
                              PasswordStrengthMeter(
                                password: _passwordController.text,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                key: const ValueKey(
                                  'register-confirm-password-input',
                                ),
                                controller: _confirmPasswordController,
                                focusNode: _confirmPasswordFocusNode,
                                readOnly: _isBusy,
                                maxLength: AuthValidator.maxPasswordLength,
                                obscureText: _obscureConfirmPassword,
                                autocorrect: false,
                                enableSuggestions: false,
                                enableIMEPersonalizedLearning: false,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submit(),
                                decoration: InputDecoration(
                                  labelText: 'Konfirmasi Kata Sandi',
                                  hintText: 'Ulangi kata sandi',
                                  counterText: '',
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
                              if (_errorMessage != null) ...[
                                const SizedBox(height: 12),
                                AuthStatusBanner.error(
                                  key: const ValueKey('register-error-banner'),
                                  message: _errorMessage!,
                                ),
                              ],
                              const SizedBox(height: 16),
                              FilledButton(
                                key: const ValueKey('register-submit-button'),
                                onPressed: _isBusy ? null : _submit,
                                child: _submitting
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: c.onPrimary,
                                        ),
                                      )
                                    : const Text('Daftar sebagai Warga'),
                              ),
                              const SizedBox(height: 12),
                              GoogleAuthSection(
                                buttonKey: const ValueKey(
                                  'register-google-button',
                                ),
                                label: 'Daftar dengan Google',
                                isLoading: _googleSubmitting,
                                onPressed: _isBusy ? null : _submitGoogle,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Sudah punya akun?',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                  TextButton(
                                    key: const ValueKey(
                                      'register-back-to-login',
                                    ),
                                    onPressed: _isBusy
                                        ? null
                                        : () => Navigator.of(context).pop(),
                                    child: const Text('Masuk'),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
