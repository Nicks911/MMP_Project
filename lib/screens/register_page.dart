import 'package:flutter/material.dart';

import '../app/kotaku_app.dart';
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

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _submitting = false;
  String? _errorMessage;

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
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitting = true);
    // Let the loading state render before the (CPU-bound) password hashing.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    final result = widget.authStore.registerCitizen(
      name: _nameController.text,
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;
    if (result.isSuccess) {
      _passwordController.clear();
      _confirmPasswordController.clear();
      final messenger = ScaffoldMessenger.of(context);
      // AuthStore now holds the new session, so the app root already shows the
      // Warga dashboard underneath this page.
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Selamat datang, ${result.user!.firstName}! '
            'Akun Warga berhasil dibuat.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _submitting = false;
      _errorMessage = result.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        title: const Text(
          'Daftar Akun Warga',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AuthBrandHeader(
                    subtitle: 'Buat akun untuk mulai melaporkan masalah kota.',
                  ),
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
                              const RoleInfoNotice(),
                              const SizedBox(height: 16),
                              TextFormField(
                                key: const ValueKey('register-name-input'),
                                controller: _nameController,
                                enabled: !_submitting,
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
                              const SizedBox(height: 14),
                              TextFormField(
                                key: const ValueKey('register-email-input'),
                                controller: _emailController,
                                enabled: !_submitting,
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
                              const SizedBox(height: 14),
                              TextFormField(
                                key: const ValueKey('register-password-input'),
                                controller: _passwordController,
                                enabled: !_submitting,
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
                              const SizedBox(height: 14),
                              TextFormField(
                                key: const ValueKey(
                                  'register-confirm-password-input',
                                ),
                                controller: _confirmPasswordController,
                                enabled: !_submitting,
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
                                const SizedBox(height: 14),
                                AuthStatusBanner.error(
                                  key: const ValueKey('register-error-banner'),
                                  message: _errorMessage!,
                                ),
                              ],
                              const SizedBox(height: 18),
                              FilledButton.icon(
                                key: const ValueKey('register-submit-button'),
                                onPressed: _submitting ? null : _submit,
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 15,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: _submitting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.how_to_reg_rounded),
                                label: Text(
                                  _submitting
                                      ? 'Membuat akun...'
                                      : 'Daftar sebagai Warga',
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
                                    'Sudah punya akun?',
                                    style: TextStyle(
                                      color: muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                  TextButton(
                                    key: const ValueKey(
                                      'register-back-to-login',
                                    ),
                                    onPressed: _submitting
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
