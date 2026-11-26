import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/wastewise_colors.dart';
import '../../../core/api/api_client.dart';
import '../../../core/widgets/wastewise_logo.dart';

/// Exact 3-screen WasteWise Onboarding matching reference screenshots 1, 2, and 3
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _controller = PageController();
  int _pageIndex = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await ref.read(tokenStorageProvider).setOnboardingComplete();
    if (mounted) context.go('/role-selection');
  }

  void _nextPage() {
    if (_pageIndex < 2) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      body: Stack(
        children: [
          PageView(
            controller: _controller,
            onPageChanged: (i) => setState(() => _pageIndex = i),
            children: [
              const _SlideOneTurnWasteIntoValue(),
              _SlideTwoCleanerCommunity(
                onBack: () => _controller.previousPage(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOut,
                ),
                onSkip: _finishOnboarding,
              ),
              _SlideThreeRecycleRecoverEarn(
                onBack: () => _controller.previousPage(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOut,
                ),
              ),
            ],
          ),
          // Bottom Pagination Dots + Circular Green Arrow CTA (exact screenshot alignment)
          Positioned(
            left: 24,
            right: 24,
            bottom: 34,
            child: SafeArea(
              top: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const SizedBox(width: 56),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(3, (i) {
                      final active = i == _pageIndex;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 22 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: active
                              ? WasteWiseColors.leafBright
                              : WasteWiseColors.sageGreen.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  GestureDetector(
                    onTap: _nextPage,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: WasteWiseColors.primaryCtaGradient,
                        boxShadow: [
                          BoxShadow(
                            color: WasteWiseColors.leafBright.withValues(alpha: 0.35),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.arrow_forward_rounded,
                        color: WasteWiseColors.midnightForest,
                        size: 26,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Slide 1: Exact match to Screenshot 1 — Dewy leaf lower-left, WasteWise logo, Turn Waste into Value
class _SlideOneTurnWasteIntoValue extends StatelessWidget {
  const _SlideOneTurnWasteIntoValue();

  @override
  Widget build(BuildContext context) {
    return WasteWiseBackground(
      child: Stack(
        children: [
          // Dewy leaf emerging organically from bottom-left
          Positioned(
            left: -40,
            bottom: 24,
            width: 310,
            height: 240,
            child: Opacity(
              opacity: 0.78,
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(
                  Color(0xFF0A241A),
                  BlendMode.multiply,
                ),
                child: Image.asset(
                  'assets/images/dewy_leaf.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
          // Soft dark vignette fade over bottom
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    WasteWiseColors.midnightForest.withValues(alpha: 0.12),
                    WasteWiseColors.midnightForest.withValues(alpha: 0.85),
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Spacer(flex: 2),
                  const WasteWiseLogo(size: 62, showWordmark: true),
                  const SizedBox(height: 36),
                  const Text(
                    'Turn Waste\ninto Value',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: WasteWiseColors.naturalIvory,
                      fontSize: 36,
                      fontWeight: FontWeight.w800,
                      height: 1.12,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'A circular platform for\ncollection, recycling and\nresource recovery.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: WasteWiseColors.sageGreen,
                      fontSize: 16,
                      height: 1.48,
                    ),
                  ),
                  const Spacer(flex: 4),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Slide 2: Exact match to Screenshot 2 — Full-bleed top portrait + curved Midnight Forest wave
class _SlideTwoCleanerCommunity extends StatelessWidget {
  final VoidCallback onBack;
  final VoidCallback onSkip;

  const _SlideTwoCleanerCommunity({required this.onBack, required this.onSkip});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Stack(
      children: [
        // Top portrait photography
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: size.height * 0.62,
          child: Image.asset(
            'assets/images/onboarding_advocate.png',
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
          ),
        ),
        // Curved Midnight Forest wave sheet
        Positioned(
          top: size.height * 0.45,
          left: 0,
          right: 0,
          bottom: 0,
          child: ClipPath(
            clipper: _BotanicalWaveClipper(),
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF0E2B20), WasteWiseColors.midnightForest],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
              padding: const EdgeInsets.fromLTRB(26, 62, 26, 100),
              child: const SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'A Cleaner\nCommunity,\nA Greater Value',
                      style: TextStyle(
                        color: WasteWiseColors.naturalIvory,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        height: 1.14,
                        letterSpacing: -0.6,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Sort, list, collect and recycle\nwaste with the right partners.',
                      style: TextStyle(
                        color: WasteWiseColors.sageGreen,
                        fontSize: 15,
                        height: 1.42,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Top bar (< and Skip)
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: onBack,
                  icon: const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 30),
                ),
                TextButton(
                  onPressed: onSkip,
                  child: const Text(
                    'Skip',
                    style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BotanicalWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..moveTo(0, 44)
      ..quadraticBezierTo(size.width * 0.28, -10, size.width * 0.65, 36)
      ..quadraticBezierTo(size.width * 0.86, 62, size.width, 46)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Slide 3: Exact match to Screenshot 3 — Three dark botanical glass cards: Recycle, Recover, Earn
class _SlideThreeRecycleRecoverEarn extends StatelessWidget {
  final VoidCallback onBack;

  const _SlideThreeRecycleRecoverEarn({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return WasteWiseBackground(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 110),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconButton(
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
                onPressed: onBack,
                icon: const Icon(Icons.chevron_left_rounded, color: WasteWiseColors.naturalIvory, size: 30),
              ),
              const Spacer(),
              const _PillarGlassCard(
                icon: Icons.recycling_rounded,
                title: 'Recycle',
                subtitle: 'Give materials a\nsecond life.',
              ),
              const SizedBox(height: 16),
              const _PillarGlassCard(
                icon: Icons.eco_rounded,
                title: 'Recover',
                subtitle: 'Turn organic waste\ninto compost or biogas.',
              ),
              const SizedBox(height: 16),
              const _PillarGlassCard(
                icon: Icons.bar_chart_rounded,
                title: 'Earn',
                subtitle: 'Get value from\nrecyclable materials.',
              ),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillarGlassCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _PillarGlassCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: WasteWiseColors.forestCard.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: WasteWiseColors.forestBorder, width: 1.2),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: WasteWiseColors.leafBright.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: WasteWiseColors.leafBright, size: 30),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: WasteWiseColors.naturalIvory,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: WasteWiseColors.sageGreen,
                    fontSize: 14,
                    height: 1.38,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
