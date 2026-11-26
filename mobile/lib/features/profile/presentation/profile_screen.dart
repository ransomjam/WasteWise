import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/state_widgets.dart';
import '../../../core/widgets/wastewise_cards.dart';
import '../../../core/widgets/wastewise_logo.dart';
import '../../authentication/data/auth_repository.dart';
import '../../authentication/presentation/auth_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final org = user?.organisations.isNotEmpty == true ? user!.organisations.first : null;

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      appBar: const CustomAppBar(title: 'Profile', showBack: false),
      body: WasteWiseBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
          children: [
            ProfileHeader(
              fullName: user?.fullName ?? 'WasteWise Member',
              email: user?.email ?? '',
              roleLabel: user?.roleDisplayName ?? 'Member',
              verificationBadge: org?.verificationStatus,
            ),
            const SizedBox(height: 20),

            _ProfileTile(
              icon: Icons.edit_outlined,
              title: 'Edit Profile',
              subtitle: 'Update name, phone, and bio',
              onTap: () => _showEditProfileSheet(context, ref),
            ),
            _ProfileTile(
              icon: Icons.business_outlined,
              title: org != null ? 'Organisation: ${org.name}' : 'Register Organisation',
              subtitle: org != null
                  ? 'Verification status: ${org.verificationStatus}'
                  : 'Register company or cooperative for verification',
              onTap: () => _showOrganisationSheet(context, ref),
            ),
            _ProfileTile(
              icon: Icons.bar_chart_rounded,
              title: 'Our Impact',
              subtitle: 'Verified community recovery metrics & trends',
              onTap: () => context.push('/impact'),
            ),
            _ProfileTile(
              icon: Icons.receipt_long_outlined,
              title: 'Transactions & Receipts',
              subtitle: 'Material trades, fees & payment history',
              onTap: () => context.push('/transactions'),
            ),
            _ProfileTile(
              icon: Icons.menu_book_outlined,
              title: 'Education & Campaigns',
              subtitle: '3-Bin source separation & local clean-ups',
              onTap: () => context.push('/education'),
            ),
            _ProfileTile(
              icon: Icons.feedback_outlined,
              title: 'Feedback & Support',
              subtitle: 'Rate collections or report an issue',
              onTap: () => _showFeedbackSheet(context, ref),
            ),
            _ProfileTile(
              icon: Icons.policy_outlined,
              title: 'Privacy Policy & Terms',
              subtitle: 'Data protection and circular economy guidelines',
              onTap: () => _showLegalSheet(context),
            ),
            if (user?.isAdmin == true)
              _ProfileTile(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Administration Console',
                subtitle: 'Verify organisations, moderate users & export reports',
                accent: true,
                onTap: () => context.push('/admin'),
              ),
            const SizedBox(height: 16),
            SecondaryButton(
              label: 'Log Out',
              leadingIcon: Icons.logout_rounded,
              onPressed: () async {
                final ok = await showConfirmationDialog(
                  context,
                  title: 'Log Out',
                  message: 'Are you sure you want to sign out of WasteWise?',
                  confirmLabel: 'Log Out',
                );
                if (ok) {
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) context.go('/login');
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showEditProfileSheet(BuildContext context, WidgetRef ref) {
    final user = ref.read(authProvider).user;
    final nameCtrl = TextEditingController(text: user?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: user?.phone ?? '');
    final bioCtrl = TextEditingController(text: user?.bio ?? '');

    showWasteWiseBottomSheet(
      context,
      title: 'Edit Profile',
      child: Column(
        children: [
          AppTextField(controller: nameCtrl, labelText: 'Full Name', hintText: 'Jam Ransom'),
          const SizedBox(height: 12),
          AppTextField(controller: phoneCtrl, labelText: 'Phone Number', hintText: '+237...'),
          const SizedBox(height: 12),
          AppTextField(controller: bioCtrl, labelText: 'Bio', hintText: 'About your sustainability role', maxLines: 2),
          const SizedBox(height: 18),
          PrimaryButton(
            label: 'Save Changes',
            onPressed: () async {
              try {
                await ref.read(authRepositoryProvider).updateProfile(
                      fullName: nameCtrl.text.trim(),
                      phone: phoneCtrl.text.trim(),
                      bio: bioCtrl.text.trim(),
                    );
                await ref.read(authProvider.notifier).refreshUser();
                if (context.mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Profile updated successfully')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                }
              }
            },
          ),
        ],
      ),
    );
  }

  void _showOrganisationSheet(BuildContext context, WidgetRef ref) {
    final user = ref.read(authProvider).user;
    final existingOrg = user?.organisations.isNotEmpty == true ? user!.organisations.first : null;
    final nameCtrl = TextEditingController(text: existingOrg?.name ?? '');
    final licenseCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String type = existingOrg?.type ?? 'BUSINESS';

    showWasteWiseBottomSheet(
      context,
      title: existingOrg != null ? 'Submit Verification' : 'Register Organisation',
      child: Column(
        children: [
          if (existingOrg == null) ...[
            AppTextField(controller: nameCtrl, labelText: 'Organisation Name', hintText: 'EcoCollect Services'),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: type,
              dropdownColor: WasteWiseColors.forestSurface,
              style: const TextStyle(color: WasteWiseColors.naturalIvory),
              decoration: const InputDecoration(labelText: 'Organisation Type'),
              items: const [
                DropdownMenuItem(value: 'BUSINESS', child: Text('Business / Producer')),
                DropdownMenuItem(value: 'COLLECTOR_COMPANY', child: Text('Collector / Transporter')),
                DropdownMenuItem(value: 'RECYCLER_MANUFACTURER', child: Text('Recycler / Manufacturer')),
                DropdownMenuItem(value: 'COMPOST_PRODUCER', child: Text('Compost Producer')),
                DropdownMenuItem(value: 'BIOGAS_PRODUCER', child: Text('Biogas Producer')),
                DropdownMenuItem(value: 'FARM_BUYER', child: Text('Farm / Buyer')),
              ],
              onChanged: (v) => type = v ?? 'BUSINESS',
            ),
            const SizedBox(height: 12),
            AppTextField(controller: descCtrl, labelText: 'Description', hintText: 'Materials accepted and capacity'),
          ] else ...[
            Text(
              '${existingOrg.name} (${existingOrg.verificationStatus})',
              style: const TextStyle(color: WasteWiseColors.leafBright, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            AppTextField(controller: licenseCtrl, labelText: 'Permit / Registration Number', hintText: 'ENV-CM-2026-881'),
          ],
          const SizedBox(height: 18),
          PrimaryButton(
            label: existingOrg == null ? 'Create Organisation' : 'Submit for Verification',
            onPressed: () async {
              try {
                if (existingOrg == null) {
                  await ref.read(authRepositoryProvider).registerOrganisation(
                        name: nameCtrl.text.trim(),
                        type: type,
                        description: descCtrl.text.trim(),
                      );
                } else {
                  await ref.read(authRepositoryProvider).submitVerification(
                        organisationId: existingOrg.id,
                        documentType: 'ENVIRONMENTAL_PERMIT',
                        documentUrl: 'https://wastewise.app/docs/verification/${existingOrg.id}',
                        licenseNumber: licenseCtrl.text.trim(),
                      );
                }
                await ref.read(authProvider.notifier).refreshUser();
                if (context.mounted) {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Organisation information saved!')),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                }
              }
            },
          ),
        ],
      ),
    );
  }

  void _showFeedbackSheet(BuildContext context, WidgetRef ref) {
    final ctrl = TextEditingController();
    int rating = 5;
    showWasteWiseBottomSheet(
      context,
      title: 'Send Feedback',
      child: StatefulBuilder(
        builder: (ctx, setModalState) => Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (i) {
                return IconButton(
                  onPressed: () => setModalState(() => rating = i + 1),
                  icon: Icon(
                    i < rating ? Icons.star_rounded : Icons.star_border_rounded,
                    color: WasteWiseColors.leafBright,
                    size: 30,
                  ),
                );
              }),
            ),
            AppTextField(controller: ctrl, labelText: 'Comments', hintText: 'Share your experience...', maxLines: 3),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Submit Feedback',
              onPressed: () async {
                try {
                  await ref.read(apiClientProvider).post('/feedback', data: {
                    'entityType': 'platform',
                    'rating': rating,
                    'comment': ctrl.text.trim().isEmpty ? 'Great WasteWise experience!' : ctrl.text.trim(),
                  });
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Thank you for your feedback!')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showLegalSheet(BuildContext context) {
    showWasteWiseBottomSheet(
      context,
      title: 'Privacy Policy & Terms',
      child: const Text(
        'WasteWise connects verified waste producers, collectors, recyclers, compost/biogas producers, and buyers. '
        'All residual waste must be directed exclusively to authorised disposal facilities — burning is strictly prohibited. '
        'Personal contact details are protected and shared only with assigned collection and transaction partners.',
        style: TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13.5, height: 1.5),
      ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool accent;

  const _ProfileTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.accent = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        decoration: BoxDecoration(
          color: accent ? WasteWiseColors.forestCardElevated : WasteWiseColors.forestCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: accent ? WasteWiseColors.leafBright : WasteWiseColors.forestBorder,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, color: WasteWiseColors.leafBright, size: 22),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: WasteWiseColors.naturalIvory,
                      fontWeight: FontWeight.w600,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: WasteWiseColors.sageGreen),
          ],
        ),
      ),
    );
  }
}
