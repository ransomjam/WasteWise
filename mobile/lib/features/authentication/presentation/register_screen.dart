import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/wastewise_logo.dart';
import 'auth_provider.dart';

/// Exact Screen 4 from design reference: "Create Account"
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _orgCtrl = TextEditingController();
  String _producerSubType = 'Household';

  static const _producerTypes = [
    'Household',
    'Restaurant',
    'Hotel',
    'School',
    'Office',
    'Market',
    'Farm',
    'Business',
    'Industry',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _orgCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final role = ref.read(authProvider).selectedRegistrationRole;
    final rawPhone = _phoneCtrl.text.trim();
    final fullPhone = rawPhone.isEmpty
        ? null
        : (rawPhone.startsWith('+') ? rawPhone : '+237$rawPhone');

    final ok = await ref.read(authProvider.notifier).register(
          fullName: _nameCtrl.text,
          email: _emailCtrl.text,
          password: _passwordCtrl.text,
          phone: fullPhone,
          producerSubType: role == 'WASTE_PRODUCER' ? _producerSubType : null,
          organisationName: role != 'WASTE_PRODUCER' && role != 'COMMUNITY_MEMBER'
              ? _orgCtrl.text
              : null,
        );

    if (ok && mounted) {
      context.go('/home');
    } else if (mounted) {
      final err = ref.read(authProvider).error ?? 'Registration failed';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final role = auth.selectedRegistrationRole;
    final needsOrg = role == 'COLLECTOR' ||
        role == 'RECYCLER' ||
        role == 'COMPOST_BIOGAS_PRODUCER' ||
        role == 'BUYER';

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      body: WasteWiseBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => context.canPop() ? context.pop() : context.go('/role-selection'),
                      icon: const Icon(Icons.chevron_left_rounded, color: WasteWiseColors.naturalIvory, size: 28),
                    ),
                  ),
                  const WasteWiseLogo(size: 46),
                  const SizedBox(height: 14),
                  const Text(
                    'Create Account',
                    style: TextStyle(
                      color: WasteWiseColors.naturalIvory,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Joining as ${role.replaceAll('_', ' ')}',
                    style: const TextStyle(color: WasteWiseColors.leafBright, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 24),
                  AppTextField(
                    controller: _nameCtrl,
                    labelText: 'Full Name',
                    hintText: 'Jam Ransom',
                    prefixIcon: Icons.person_outline_rounded,
                    validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    controller: _phoneCtrl,
                    labelText: 'Phone Number',
                    hintText: '6 80 12 34 56',
                    keyboardType: TextInputType.phone,
                    prefixWidget: const Padding(
                      padding: EdgeInsets.only(left: 14, right: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('CM', style: TextStyle(color: WasteWiseColors.leafBright, fontWeight: FontWeight.w800, fontSize: 12)),
                          SizedBox(width: 6),
                          Text('+237', style: TextStyle(color: WasteWiseColors.naturalIvory, fontWeight: FontWeight.w600, fontSize: 14)),
                          SizedBox(width: 6),
                          Text('|', style: TextStyle(color: WasteWiseColors.forestBorder)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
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
                    hintText: 'Minimum 8 characters',
                    prefixIcon: Icons.lock_outline_rounded,
                    obscureText: true,
                    validator: (v) => (v == null || v.length < 8) ? 'Password must be at least 8 characters' : null,
                  ),
                  if (role == 'WASTE_PRODUCER') ...[
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: _producerSubType,
                      dropdownColor: WasteWiseColors.forestSurface,
                      style: const TextStyle(color: WasteWiseColors.naturalIvory, fontSize: 14.5),
                      decoration: const InputDecoration(
                        labelText: 'Producer Category',
                        prefixIcon: Icon(Icons.apartment_rounded, color: WasteWiseColors.sageGreen, size: 20),
                      ),
                      items: _producerTypes
                          .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                          .toList(),
                      onChanged: (val) => setState(() => _producerSubType = val ?? 'Household'),
                    ),
                  ],
                  if (needsOrg) ...[
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _orgCtrl,
                      labelText: 'Organisation / Business Name',
                      hintText: 'e.g., EcoCollect Services',
                      prefixIcon: Icons.business_rounded,
                      validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your organisation name' : null,
                    ),
                  ],
                  const SizedBox(height: 26),
                  PrimaryButton(
                    label: 'Create Account',
                    showArrow: true,
                    isLoading: auth.isLoading,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Already have an account? ',
                        style: TextStyle(color: WasteWiseColors.sageGreen, fontSize: 14),
                      ),
                      GestureDetector(
                        onTap: () => context.go('/login'),
                        child: const Text(
                          'Log In',
                          style: TextStyle(
                            color: WasteWiseColors.naturalIvory,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline,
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
