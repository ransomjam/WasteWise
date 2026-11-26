import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/widgets/wastewise_cards.dart';
import '../../core/widgets/wastewise_logo.dart';
import '../../features/admin/presentation/admin_overview_screen.dart';
import '../../features/analytics/presentation/impact_screen.dart';
import '../../features/authentication/presentation/auth_provider.dart';
import '../../features/authentication/presentation/login_screen.dart';
import '../../features/authentication/presentation/register_screen.dart';
import '../../features/authentication/presentation/role_selection_screen.dart';
import '../../features/collections/presentation/activity_screen.dart';
import '../../features/collections/presentation/collection_tracking_screen.dart';
import '../../features/collections/presentation/request_collection_screen.dart';
import '../../features/dashboard/presentation/dashboard_screen.dart';
import '../../features/education/presentation/education_screen.dart';
import '../../features/marketplace/presentation/marketplace_screen.dart';
import '../../features/matching/presentation/matching_screen.dart';
import '../../features/notifications/presentation/notifications_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/transactions/presentation/transactions_screen.dart';
import '../../features/waste/presentation/list_waste_screen.dart';
import '../theme/wastewise_colors.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authProvider);

  return GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (!auth.initialized) {
        return loc == '/splash' ? null : '/splash';
      }

      const publicPaths = {
        '/onboarding',
        '/role-selection',
        '/register',
        '/login',
        '/forgot-password',
      };

      if (!auth.isAuthenticated) {
        if (loc == '/splash') return '/onboarding';
        if (publicPaths.contains(loc)) return null;
        return '/login';
      }

      // Authenticated user attempting to visit splash/auth screens
      if (loc == '/splash' || publicPaths.contains(loc)) {
        return '/home';
      }

      // Server-verified role gate for admin UI route
      if (loc == '/admin' && !(auth.user?.isAdmin ?? false)) {
        return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (_, __) => const _SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (_, __) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/role-selection',
        builder: (_, __) => const RoleSelectionScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (_, __) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (_, __) => const ForgotPasswordScreen(),
      ),

      // Main Authenticated Bottom Navigation Shell (Home | Market | + | Activity | Profile)
      ShellRoute(
        builder: (context, state, child) {
          final loc = state.matchedLocation;
          int idx = 0;
          if (loc.startsWith('/market')) idx = 1;
          if (loc.startsWith('/activity')) idx = 2;
          if (loc.startsWith('/profile')) idx = 3;

          final user = ref.watch(authProvider).user;
          final isNeedPoster =
              user?.isRecycler == true || user?.isCompostProducer == true;

          return Scaffold(
            backgroundColor: WasteWiseColors.midnightForest,
            body: child,
            bottomNavigationBar: WasteWiseBottomNavigation(
              currentIndex: idx,
              centerTooltip: isNeedPoster ? 'Publish Material Need' : 'List Waste',
              onTabSelected: (i) {
                switch (i) {
                  case 0:
                    context.go('/home');
                    break;
                  case 1:
                    context.go('/market');
                    break;
                  case 2:
                    context.go('/activity');
                    break;
                  case 3:
                    context.go('/profile');
                    break;
                }
              },
              onCenterAction: () {
                if (isNeedPoster) {
                  context.push('/publish-requirement');
                } else {
                  context.push('/list-waste');
                }
              },
            ),
          );
        },
        routes: [
          GoRoute(path: '/home', builder: (_, __) => const DashboardScreen()),
          GoRoute(path: '/market', builder: (_, __) => const MarketplaceScreen()),
          GoRoute(path: '/activity', builder: (_, __) => const ActivityScreen()),
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
        ],
      ),

      // Full-screen Workflow Routes
      GoRoute(path: '/list-waste', builder: (_, __) => const ListWasteScreen()),
      GoRoute(
        path: '/request-collection',
        builder: (_, state) => RequestCollectionScreen(
          initialListing: state.extra as Map<String, dynamic>?,
        ),
      ),
      GoRoute(
        path: '/collections/:id',
        builder: (_, state) => CollectionTrackingScreen(
          collectionId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(path: '/education', builder: (_, __) => const EducationScreen()),
      GoRoute(path: '/impact', builder: (_, __) => const ImpactScreen()),
      GoRoute(path: '/matching', builder: (_, __) => const MatchingScreen()),
      GoRoute(path: '/publish-requirement', builder: (_, __) => const PublishRequirementScreen()),
      GoRoute(path: '/transactions', builder: (_, __) => const TransactionsScreen()),
      GoRoute(path: '/recovery', builder: (_, __) => const RecoveryScreen()),
      GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
      GoRoute(path: '/admin', builder: (_, __) => const AdminOverviewScreen()),
    ],
  );
});

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: WasteWiseColors.midnightForest,
      body: WasteWiseBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              WasteWiseLogo(size: 72, showWordmark: true),
              SizedBox(height: 24),
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: WasteWiseColors.leafBright,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
