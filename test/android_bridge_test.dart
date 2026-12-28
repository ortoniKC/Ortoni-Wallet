import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ortoni_wallet/main.dart';
import 'package:ortoni_wallet/models/expense_models.dart';
import 'package:ortoni_wallet/services/android_bridge_service.dart';
import 'package:ortoni_wallet/services/biometric_auth_service.dart';
import 'package:ortoni_wallet/services/expense_storage_service.dart';
import 'package:ortoni_wallet/services/notification_service.dart';

class _PassAuth implements BiometricAuthService {
  @override
  Future<bool> authenticate() async => true;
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
    test('formats visible balance, pending count, and picks next upcoming due bill', () {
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

      final snap = buildWidgetSnapshot(
        record: rec,
        hideSummary: false,
        now: DateTime(2026, 11, 10),
      );

      expect(snap.monthLabel, 'NOV 2026');
      expect(snap.balanceLabel, 'Remaining Balance');
      expect(snap.balanceText, '₹60,000');
      expect(snap.pendingCount, rec.items.length - 1);
      expect(snap.pendingText, '${rec.items.length - 1} pending');
      expect(snap.nextDueText, 'Bills & utilities • Due 15th');
      expect(snap.isHidden, isFalse);
    });

    test('masks balance completely when hideSummary is true', () {
      var rec = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
      rec = rec.updateItem(
        rec.items
            .firstWhere((i) => i.categoryId == 'emi')
            .copyWith(amount: 30000, dueDayOfMonth: 5, isChecked: false),
      );

      final snap = buildWidgetSnapshot(
        record: rec,
        hideSummary: true,
        now: DateTime(2026, 11, 2),
      );

      expect(snap.balanceText, '₹••••');
      expect(snap.toMap()['balanceText'], '₹••••');
      expect(snap.isHidden, isTrue);
      expect(snap.nextDueText, 'EMI • Due 5th');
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
      expect(snap.balanceLabel, 'Over Budget By');
      expect(snap.balanceText, '₹5,000');
    });
  });

  group('Launcher shortcut routing', () {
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
  });
}
