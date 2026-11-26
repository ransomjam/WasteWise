import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wastewise/app/theme/wastewise_theme.dart';
import 'package:wastewise/core/widgets/primary_button.dart';
import 'package:wastewise/core/widgets/wastewise_cards.dart';
import 'package:wastewise/features/authentication/data/auth_repository.dart';
import 'package:wastewise/features/authentication/domain/user_model.dart';
import 'package:wastewise/features/authentication/presentation/auth_provider.dart';
import 'package:wastewise/features/authentication/presentation/register_screen.dart';
import 'package:wastewise/features/authentication/presentation/role_selection_screen.dart';
import 'package:wastewise/features/onboarding/presentation/onboarding_screen.dart';

class _IdleAuthNotifier extends AuthNotifier {
  _IdleAuthNotifier() : super(_FakeAuthRepository());

  @override
  Future<void> initialize() async {
    state = const AuthState(initialized: true, isLoading: false);
  }
}

class _FakeAuthRepository implements AuthRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(Widget child, {ProviderContainer? container}) {
  final app = MaterialApp(
    theme: WasteWiseTheme.darkBotanicalTheme,
    home: child,
  );
  if (container != null) {
    return UncontrolledProviderScope(container: container, child: app);
  }
  return ProviderScope(
    overrides: [authProvider.overrideWith((ref) => _IdleAuthNotifier())],
    child: app,
  );
}

void main() {
  group('WasteWise Design System & UI Component Tests', () {
    testWidgets('PrimaryButton triggers callback and shows loading state', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: PrimaryButton(
              label: 'Continue',
              showArrow: true,
              onPressed: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Continue'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      expect(tapped, isTrue);

      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: PrimaryButton(
              label: 'Continue',
              isLoading: true,
              onPressed: null,
            ),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('CollectionStatusTimeline renders all tracking milestones', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: CollectionStatusTimeline(
              steps: [
                CollectionTimelineStep(
                  title: 'Request Created',
                  subtitle: '26 Nov, 10:24 AM',
                  isCompleted: true,
                  isCurrent: false,
                ),
                CollectionTimelineStep(
                  title: 'On the Way',
                  subtitle: 'ETA: 20 min',
                  isCompleted: false,
                  isCurrent: true,
                ),
                CollectionTimelineStep(
                  title: 'Delivery',
                  subtitle: 'To receiver',
                  isCompleted: false,
                  isCurrent: false,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Request Created'), findsOneWidget);
      expect(find.text('On the Way'), findsOneWidget);
      expect(find.text('ETA: 20 min'), findsOneWidget);
      expect(find.text('Delivery'), findsOneWidget);
    });

    testWidgets('ImpactMetricCard renders formatted tonnage and label', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: ImpactMetricCard(
              value: '24.8 tonnes',
              label: 'Waste Collected',
              icon: Icons.recycling_rounded,
            ),
          ),
        ),
      );

      expect(find.text('24.8 tonnes'), findsOneWidget);
      expect(find.text('Waste Collected'), findsOneWidget);
    });
  });

  group('WasteWise Onboarding, Role Selection & Form Validation Tests', () {
    testWidgets('Onboarding screen displays WasteWise branding and advances slides', (tester) async {
      await tester.pumpWidget(_wrap(const OnboardingScreen()));
      await tester.pump();

      expect(find.text('WasteWise'), findsOneWidget);
      expect(find.text('Turn Waste\ninto Value'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await tester.pumpAndSettle();
      expect(find.text('A Cleaner\nCommunity,\nA Greater Value'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Recycle'), findsOneWidget);
      expect(find.text('Recover'), findsOneWidget);
      expect(find.text('Earn'), findsOneWidget);
    });

    testWidgets('RoleSelectionScreen updates selected registration role in Riverpod state', (tester) async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(_wrap(const RoleSelectionScreen(), container: container));
      await tester.pump();

      expect(find.text('Join WasteWise as'), findsOneWidget);
      expect(container.read(authProvider).selectedRegistrationRole, 'WASTE_PRODUCER');

      await tester.tap(find.text('Collector / Transporter'));
      await tester.pump();
      expect(container.read(authProvider).selectedRegistrationRole, 'COLLECTOR');
    });

    testWidgets('RegisterScreen validates empty and invalid form inputs', (tester) async {
      await tester.pumpWidget(_wrap(const RegisterScreen()));
      await tester.pump();

      final btn = find.byType(PrimaryButton);
      await tester.ensureVisible(btn);
      await tester.tap(btn);
      await tester.pump();

      expect(find.text('Enter your full name'), findsOneWidget);
      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(find.text('Password must be at least 8 characters'), findsOneWidget);
    });
  });

  group('WasteWise Domain Model Tests', () {
    test('WasteWiseUser parses JSON roles and display labels accurately', () {
      final user = WasteWiseUser.fromJson({
        'id': 'u-1',
        'email': 'jam@wastewise.app',
        'fullName': 'Jam Ransom',
        'status': 'ACTIVE',
        'primaryRole': 'COLLECTOR',
        'roles': ['COLLECTOR'],
        'organisations': [
          {
            'id': 'org-1',
            'name': 'EcoCollect Services',
            'type': 'COLLECTOR_COMPANY',
            'verificationStatus': 'VERIFIED',
            'memberRole': 'OWNER',
          }
        ],
      });

      expect(user.firstName, 'Jam');
      expect(user.isCollector, isTrue);
      expect(user.isAdmin, isFalse);
      expect(user.roleDisplayName, 'Collector / Transporter');
      expect(user.organisations.first.name, 'EcoCollect Services');
    });
  });
}
