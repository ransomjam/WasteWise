import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/wastewise_logo.dart';
import 'auth_provider.dart';

class _RoleOption {
  final String code;
  final String title;
  final String subtitle;
  final String assetPath;

  const _RoleOption({
    required this.code,
    required this.title,
    required this.subtitle,
    required this.assetPath,
  });
}

/// Exact Screen 5 from design reference: "Join WasteWise as" with highlighted selected role card
class RoleSelectionScreen extends ConsumerWidget {
  const RoleSelectionScreen({super.key});

  static const List<_RoleOption> _roles = [
    _RoleOption(
      code: 'WASTE_PRODUCER',
      title: 'Waste Producer',
      subtitle: 'Households, businesses, schools, markets, farms',
      assetPath: 'assets/images/onboarding_advocate.png',
    ),
    _RoleOption(
      code: 'COLLECTOR',
      title: 'Collector / Transporter',
      subtitle: 'Collect and deliver waste',
      assetPath: 'assets/images/collection_truck.jpg',
    ),
    _RoleOption(
      code: 'RECYCLER',
      title: 'Recycler / Manufacturer',
      subtitle: 'Process waste into new products',
      assetPath: 'assets/images/pet_bottles.jpg',
    ),
    _RoleOption(
      code: 'COMPOST_BIOGAS_PRODUCER',
      title: 'Compost / Biogas Producer',
      subtitle: 'Convert organic waste',
      assetPath: 'assets/images/organic_waste.jpg',
    ),
    _RoleOption(
      code: 'BUYER',
      title: 'Buyer / Farmer / Artisan',
      subtitle: 'Buy recovered materials',
      assetPath: 'assets/images/cardboard_paper.jpg',
    ),
    _RoleOption(
      code: 'COMMUNITY_MEMBER',
      title: 'Community Participant',
      subtitle: 'Clean-up campaigns, education & reports',
      assetPath: 'assets/images/sorting_bins_team.png',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedCode = ref.watch(authProvider).selectedRegistrationRole;

    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      body: WasteWiseBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => context.canPop() ? context.pop() : context.go('/onboarding'),
                      icon: const Icon(Icons.chevron_left_rounded, color: WasteWiseColors.naturalIvory, size: 28),
                    ),
                    const Expanded(
                      child: Text(
                        'Join WasteWise as',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: WasteWiseColors.naturalIvory,
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: ListView.separated(
                    itemCount: _roles.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final role = _roles[index];
                      final isSelected = role.code == selectedCode;
                      return GestureDetector(
                        onTap: () => ref.read(authProvider.notifier).setSelectedRole(role.code),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          decoration: BoxDecoration(
                            gradient: isSelected
                                ? const LinearGradient(
                                    colors: [
                                      WasteWiseColors.sageCardSelected,
                                      WasteWiseColors.sageCardSelectedEnd,
                                    ],
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                  )
                                : null,
                            color: isSelected ? null : WasteWiseColors.forestCard,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isSelected
                                  ? WasteWiseColors.leafBright
                                  : WasteWiseColors.forestBorder,
                              width: isSelected ? 1.6 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              ClipOval(
                                child: Image.asset(
                                  role.assetPath,
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      role.title,
                                      style: TextStyle(
                                        color: isSelected
                                            ? WasteWiseColors.midnightForest
                                            : WasteWiseColors.naturalIvory,
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      role.subtitle,
                                      style: TextStyle(
                                        color: isSelected
                                            ? WasteWiseColors.charcoal
                                            : WasteWiseColors.sageGreen,
                                        fontSize: 12.5,
                                        height: 1.25,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: WasteWiseColors.midnightForest,
                                  ),
                                  child: const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: WasteWiseColors.leafStart,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                PrimaryButton(
                  label: 'Continue',
                  onPressed: () => context.push('/register'),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () => context.go('/login'),
                  child: const Text(
                    'Already have an account? Log In',
                    style: TextStyle(color: WasteWiseColors.sageGreen, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
