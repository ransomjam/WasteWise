import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/wastewise_logo.dart';
import '../data/auth_repository.dart';
import 'auth_provider.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await ref.read(authProvider.notifier).login(_emailCtrl.text, _passwordCtrl.text);
    if (ok && mounted) {
      context.go('/home');
    } else if (mounted) {
      final err = ref.read(authProvider).error ?? 'Login failed';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      body: WasteWiseBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 28),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  const SizedBox(height: 18),
                  const WasteWiseLogo(size: 56, showWordmark: true),
                  const SizedBox(height: 24),
                  const Text(
                    'Welcome Back',
                    style: TextStyle(
                      color: WasteWiseColors.naturalIvory,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Sign in to continue recovering waste into value.',
                    style: TextStyle(color: WasteWiseColors.sageGreen, fontSize: 14),
                  ),
                  const SizedBox(height: 28),
                  AppTextField(
                    controller: _emailCtrl,
                    labelText: 'Email Address',
                    hintText: 'jam@wastewise.app',
                    keyboardType: TextInputType.emailAddress,
                    prefixIcon: Icons.mail_outline_rounded,
                    validator: (v) => (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    controller: _passwordCtrl,
                    labelText: 'Password',
                    hintText: 'Enter your password',
                    prefixIcon: Icons.lock_outline_rounded,
                    obscureText: true,
                    validator: (v) => (v == null || v.isEmpty) ? 'Enter your password' : null,
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => context.push('/forgot-password'),
                      child: const Text(
                        'Forgot password?',
                        style: TextStyle(color: WasteWiseColors.leafBright, fontSize: 13.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: 'Log In',
                    showArrow: true,
                    isLoading: auth.isLoading,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'New to WasteWise? ',
                        style: TextStyle(color: WasteWiseColors.sageGreen, fontSize: 14),
                      ),
                      GestureDetector(
                        onTap: () => context.go('/role-selection'),
                        child: const Text(
                          'Create Account',
                          style: TextStyle(
                            color: WasteWiseColors.leafBright,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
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

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  bool _otpSent = false;
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestOtp() async {
    if (!_emailCtrl.text.contains('@')) return;
    setState(() => _loading = true);
    try {
      final data = await ref.read(authRepositoryProvider).forgotPassword(_emailCtrl.text.trim());
      setState(() => _otpSent = true);
      if (mounted) {
        final devOtp = data['devOtp'];
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(devOtp != null ? 'OTP sent (Dev OTP: $devOtp)' : 'Reset OTP sent to your email')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _reset() async {
    setState(() => _loading = true);
    try {
      await ref.read(authRepositoryProvider).resetPassword(
            email: _emailCtrl.text.trim(),
            otpCode: _otpCtrl.text.trim(),
            newPassword: _newPassCtrl.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password reset successful. Please log in.')),
        );
        context.go('/login');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: const CustomAppBar(title: 'Reset Password'),
      body: WasteWiseBackground(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Recover your account',
                style: TextStyle(color: WasteWiseColors.naturalIvory, fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Enter your registered email to receive a 6-digit verification OTP.',
                style: TextStyle(color: WasteWiseColors.sageGreen, fontSize: 14),
              ),
              const SizedBox(height: 22),
              AppTextField(
                controller: _emailCtrl,
                labelText: 'Email Address',
                hintText: 'jam@wastewise.app',
                prefixIcon: Icons.mail_outline_rounded,
              ),
              if (_otpSent) ...[
                const SizedBox(height: 14),
                AppTextField(
                  controller: _otpCtrl,
                  labelText: '6-Digit OTP Code',
                  hintText: '123456',
                  keyboardType: TextInputType.number,
                  prefixIcon: Icons.pin_outlined,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _newPassCtrl,
                  labelText: 'New Password',
                  hintText: 'Minimum 8 characters',
                  prefixIcon: Icons.lock_outline_rounded,
                  obscureText: true,
                ),
              ],
              const SizedBox(height: 24),
              PrimaryButton(
                label: _otpSent ? 'Update Password' : 'Send Reset OTP',
                isLoading: _loading,
                onPressed: _otpSent ? _reset : _requestOtp,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
