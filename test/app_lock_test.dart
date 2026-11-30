import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:save_on_expense/services/biometric_auth_service.dart';
import 'package:save_on_expense/widgets/app_lock_gate.dart';

class _ToggleAuthService implements BiometricAuthService {
  _ToggleAuthService({this.shouldSucceed = true});

  bool shouldSucceed;
  int callCount = 0;

  @override
  Future<bool> authenticate() async {
    callCount += 1;
    return shouldSucceed;
  }
}

void main() {
  group('AppLockGate', () {
    testWidgets('stays locked on failed auth and unlocks on retry',
        (WidgetTester tester) async {
      final auth = _ToggleAuthService(shouldSucceed: false);

      await tester.pumpWidget(
        MaterialApp(
          home: AppLockGate(
            authService: auth,
            child: const Scaffold(body: Text('Protected Content')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_lock_screen')), findsOneWidget);
      expect(find.byKey(const Key('lock_screen_app_icon')), findsOneWidget);
      expect(find.text('Know Your Expense'), findsOneWidget);
      expect(find.text('Protected Content'), findsNothing);
      expect(auth.callCount, 1);

      // Allow auth to succeed on tap
      auth.shouldSucceed = true;
      await tester.tap(find.byKey(const Key('unlock_biometric_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_lock_screen')), findsNothing);
      expect(find.text('Protected Content'), findsOneWidget);
      expect(auth.callCount, 2);
    });

    testWidgets('re-locks only after 30-second background grace period',
        (WidgetTester tester) async {
      var fakeNow = DateTime(2026, 11, 30, 18, 0, 0);
      final auth = _ToggleAuthService(shouldSucceed: true);

      await tester.pumpWidget(
        MaterialApp(
          home: AppLockGate(
            authService: auth,
            gracePeriod: const Duration(seconds: 30),
            clock: () => fakeNow,
            child: const Scaffold(body: Text('Protected Content')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Protected Content'), findsOneWidget);
      expect(auth.callCount, 1);

      // Pause & resume within 10 seconds -> stays unlocked
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      fakeNow = fakeNow.add(const Duration(seconds: 10));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(auth.callCount, 1);
      expect(find.text('Protected Content'), findsOneWidget);

      // Pause & resume after 35 seconds -> re-locks and prompts auth
      auth.shouldSucceed = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      fakeNow = fakeNow.add(const Duration(seconds: 35));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(auth.callCount, 2);
      expect(find.byKey(const Key('app_lock_screen')), findsOneWidget);
      expect(find.byKey(const Key('lock_screen_app_icon')), findsOneWidget);
      expect(find.text('Know Your Expense'), findsOneWidget);
      expect(find.text('Protected Content'), findsNothing);
    });
  });
}
