import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ortoni_wallet/main.dart';
import 'package:ortoni_wallet/models/expense_models.dart';
import 'package:ortoni_wallet/models/goal_models.dart';
import 'package:ortoni_wallet/services/android_bridge_service.dart';
import 'package:ortoni_wallet/services/biometric_auth_service.dart';
import 'package:ortoni_wallet/services/expense_storage_service.dart';
import 'package:ortoni_wallet/services/notification_service.dart';

class _PassAuth implements BiometricAuthService {
  @override
  Future<bool> authenticate() async => true;
}

class _ControllableAuth implements BiometricAuthService {
  bool shouldPass = true;
  int calls = 0;

  @override
  Future<bool> authenticate() async {
    calls += 1;
    return shouldPass;
  }
}

class _FakeBridge implements AndroidBridgeService {
  _FakeBridge({this.initialAction});

  final String? initialAction;
  final List<WidgetSnapshot> synced = [];
  final StreamController<String> _controller = StreamController<String>.broadcast();
  bool _consumed = false;

  void emit(String action) => _controller.add(action);

  @override
  Future<void> syncWidget(WidgetSnapshot snapshot) async {
    synced.add(snapshot);
  }

  @override
  Future<String?> consumeInitialLaunchAction() async {
    if (_consumed) return null;
    _consumed = true;
    return initialAction;
  }

  @override
  Stream<String> get launchActions => _controller.stream;

  void dispose() => _controller.close();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('buildWidgetSnapshot', () {
    test('formats visible balance, utilization, pending count, urgent due bill, and goal', () {
      var rec = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
      rec = rec.updateItem(
        rec.items
            .firstWhere((i) => i.categoryId == 'emi')
            .copyWith(amount: 25000, dueDayOfMonth: 5, isChecked: false),
      );
      rec = rec.updateItem(
        rec.items
            .firstWhere((i) => i.categoryId == 'bills_utilities')
            .copyWith(amount: 5000, dueDayOfMonth: 15, isChecked: false),
      );
      rec = rec.updateItem(
        rec.items
            .firstWhere((i) => i.categoryId == 'savings')
            .copyWith(amount: 10000, isChecked: true),
      );

      final goal = SavingsGoal(
        id: 'ef',
        name: 'Emergency Fund',
        targetAmount: 100000,
        isEmergencyFund: true,
        links: const [GoalLink(categoryId: 'savings')],
        createdAt: DateTime(2026, 10, 1),
      );

      final snap = buildWidgetSnapshot(
        record: rec,
        hideSummary: false,
        goals: [goal],
        allRecords: [rec],
        now: DateTime(2026, 11, 15),
      );

      expect(snap.monthLabel, 'NOV 2026');
      expect(snap.balanceLabel, 'Remaining Balance');
      expect(snap.balanceText, '₹60,000');
      expect(snap.isOverBudget, isFalse);
      expect(snap.utilizationPercent, 40);
      expect(snap.usedPillText, '40% used');
      expect(snap.pendingCount, rec.items.length - 1);
      expect(snap.pendingText, '${rec.items.length - 1} pending');
      expect(snap.paidSummaryText, '1/${rec.items.length} paid');
      expect(snap.nextDueText, 'Bills & utilities • Due 15th');
      expect(snap.isNextDueUrgent, isTrue); // Due today (15th)
      expect(snap.hasGoal, isTrue);
      expect(snap.goalName, 'Emergency Fund');
      expect(snap.goalProgressPercent, 10);
      expect(snap.goalAmountText, '₹10,000 / ₹1,00,000');
      expect(snap.goalPercentText, '10%');
      expect(snap.isHidden, isFalse);
    });

    test('masks balance, utilization, and hides goal completely when hideSummary is true', () {
      var rec = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
      rec = rec.updateItem(
        rec.items
            .firstWhere((i) => i.categoryId == 'emi')
            .copyWith(amount: 30000, dueDayOfMonth: 5, isChecked: false),
      );
      final goal = SavingsGoal(
        id: 'ef',
        name: 'Emergency Fund',
        targetAmount: 100000,
        isEmergencyFund: true,
        links: const [GoalLink(categoryId: 'savings')],
        createdAt: DateTime(2026, 10, 1),
      );

      final snap = buildWidgetSnapshot(
        record: rec,
        hideSummary: true,
        goals: [goal],
        allRecords: [rec],
        now: DateTime(2026, 11, 2),
      );

      expect(snap.balanceText, '₹••••');
      expect(snap.usedPillText, '••% used');
      expect(snap.utilizationPercent, 0);
      expect(snap.hasGoal, isFalse);
      expect(snap.toMap()['balanceText'], '₹••••');
      expect(snap.toMap()['hasGoal'], isFalse);
      expect(snap.isHidden, isTrue);
      expect(snap.nextDueText, 'EMI • Due 5th');
      expect(snap.isNextDueUrgent, isFalse);
    });

    test('prioritizes uncompleted Emergency Fund over custom goals', () {
      final rec = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
      final custom = SavingsGoal(
        id: 'trip',
        name: 'Japan Trip',
        targetAmount: 50000,
        createdAt: DateTime(2026, 9, 1),
      );
      final ef = SavingsGoal(
        id: 'ef',
        name: 'Emergency Fund',
        targetAmount: 200000,
        isEmergencyFund: true,
        adjustments: [
          GoalAdjustment(
            id: 'a1',
            amount: 50000,
            date: DateTime(2026, 11, 1),
          ),
        ],
        createdAt: DateTime(2026, 10, 1),
      );

      final snap = buildWidgetSnapshot(
        record: rec,
        hideSummary: false,
        goals: [custom, ef],
        allRecords: [rec],
        now: DateTime(2026, 11, 5),
      );
      expect(snap.hasGoal, isTrue);
      expect(snap.goalName, 'Emergency Fund');
      expect(snap.goalProgressPercent, 25);
    });

    test('shows Over Budget By when remaining balance is negative', () {
      var rec = MonthlyExpenseRecord(year: 2026, month: 11, salary: 10000);
      rec = rec.updateItem(
        rec.items
            .firstWhere((i) => i.categoryId == 'emi')
            .copyWith(amount: 15000, isChecked: false),
      );

      final snap = buildWidgetSnapshot(
        record: rec,
        hideSummary: false,
        now: DateTime(2026, 11, 2),
      );
      expect(snap.isOverBudget, isTrue);
      expect(snap.balanceLabel, 'Over Budget By');
      expect(snap.balanceText, '₹5,000');
      expect(snap.utilizationPercent, 100);
    });
  });

  group('Launcher shortcut & widget routing', () {
    testWidgets('cold launch shortcut expenses_pending activates Pending filter',
        (WidgetTester tester) async {
      final storage = ExpenseStorageService();
      final bridge = _FakeBridge(initialAction: 'expenses_pending');
      addTearDown(bridge.dispose);

      await tester.pumpWidget(
        OrtoniWalletApp(
          storageService: storage,
          authService: _PassAuth(),
          notificationService: const NoopNotificationService(),
          androidBridgeService: bridge,
          initialDate: DateTime(2026, 11, 10),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Pending'), findsOneWidget);
      expect(bridge.synced, isNotEmpty);
    });

    testWidgets('warm launch shortcuts route to Rewards and Insights tabs',
        (WidgetTester tester) async {
      final storage = ExpenseStorageService();
      final bridge = _FakeBridge();
      addTearDown(bridge.dispose);

      await tester.pumpWidget(
        OrtoniWalletApp(
          storageService: storage,
          authService: _PassAuth(),
          notificationService: const NoopNotificationService(),
          androidBridgeService: bridge,
          initialDate: DateTime(2026, 11, 10),
        ),
      );
      await tester.pumpAndSettle();

      bridge.emit('rewards');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reward_amount_input')), findsOneWidget);

      bridge.emit('insights');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('insights_mode_selector')), findsOneWidget);
    });

    testWidgets('widget eye button action toggle_privacy unlocks and flips Hide Summary',
        (WidgetTester tester) async {
      final storage = ExpenseStorageService();
      await storage.saveHideSummary(false);
      final bridge = _FakeBridge(initialAction: 'toggle_privacy');
      addTearDown(bridge.dispose);

      await tester.pumpWidget(
        OrtoniWalletApp(
          storageService: storage,
          authService: _PassAuth(),
          notificationService: const NoopNotificationService(),
          androidBridgeService: bridge,
          initialDate: DateTime(2026, 11, 10),
        ),
      );
      await tester.pumpAndSettle();

      expect(await storage.loadHideSummary(), isTrue);
      expect(find.byKey(const Key('hidden_balance_text')), findsOneWidget);
      expect(bridge.synced.last.isHidden, isTrue);
      expect(bridge.synced.last.balanceText, '₹••••');
    });

    testWidgets('warm toggle_privacy does not flip while AppLockGate locks',
        (WidgetTester tester) async {
      final storage = ExpenseStorageService();
      await storage.saveHideSummary(false);
      var fakeNow = DateTime(2026, 11, 10, 12, 0, 0);
      final auth = _ControllableAuth();
      final bridge = _FakeBridge();
      addTearDown(bridge.dispose);

      await tester.pumpWidget(
        OrtoniWalletApp(
          storageService: storage,
          authService: auth,
          notificationService: const NoopNotificationService(),
          androidBridgeService: bridge,
          initialDate: DateTime(2026, 11, 10),
          lockClock: () => fakeNow,
        ),
      );
      await tester.pumpAndSettle();

      // Background app past 30s grace period via valid lifecycle transitions.
      auth.shouldPass = false;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      fakeNow = fakeNow.add(const Duration(seconds: 35));
      bridge.emit('toggle_privacy');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_lock_screen')), findsOneWidget);
      expect(await storage.loadHideSummary(), isFalse);
    });
  });
}
