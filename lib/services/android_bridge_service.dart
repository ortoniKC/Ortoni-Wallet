import 'dart:async';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/expense_models.dart';
import '../models/goal_models.dart';
import '../models/reminder_models.dart';
import 'expense_storage_service.dart';

/// Privacy-safe payload pushed to the native Android home-screen widget.
///
/// Whenever [isHidden] is `true`, [balanceText] (`₹••••`), [usedPillText] (`••% used`),
/// [utilizationPercent] (`0`), and goal fields (`hasGoal: false`) are sanitized in
/// Dart so raw rupee amounts or utilization ratios never enter Android widget storage.
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.monthLabel,
    required this.balanceLabel,
    required this.balanceText,
    required this.isOverBudget,
    required this.utilizationPercent,
    required this.usedPillText,
    required this.pendingCount,
    required this.pendingText,
    required this.paidSummaryText,
    required this.nextDueText,
    required this.isNextDueUrgent,
    required this.hasGoal,
    required this.goalName,
    required this.goalProgressPercent,
    required this.goalAmountText,
    required this.goalPercentText,
    required this.isHidden,
  });

  final String monthLabel;
  final String balanceLabel;
  final String balanceText;
  final bool isOverBudget;
  final int utilizationPercent;
  final String usedPillText;
  final int pendingCount;
  final String pendingText;
  final String paidSummaryText;
  final String nextDueText;
  final bool isNextDueUrgent;
  final bool hasGoal;
  final String goalName;
  final int goalProgressPercent;
  final String goalAmountText;
  final String goalPercentText;
  final bool isHidden;

  Map<String, dynamic> toMap() => {
        'monthLabel': monthLabel,
        'balanceLabel': balanceLabel,
        'balanceText': balanceText,
        'isOverBudget': isOverBudget,
        'utilizationPercent': utilizationPercent,
        'usedPillText': usedPillText,
        'pendingText': pendingText,
        'paidSummaryText': paidSummaryText,
        'nextDueText': nextDueText,
        'isNextDueUrgent': isNextDueUrgent,
        'hasGoal': hasGoal,
        'goalName': goalName,
        'goalProgressPercent': goalProgressPercent,
        'goalAmountText': goalAmountText,
        'goalPercentText': goalPercentText,
        'isHidden': isHidden,
      };
}

/// Builds a [WidgetSnapshot] from a monthly record, privacy setting, and optional goals.
WidgetSnapshot buildWidgetSnapshot({
  required MonthlyExpenseRecord record,
  required bool hideSummary,
  List<SavingsGoal> goals = const [],
  List<MonthlyExpenseRecord> allRecords = const [],
  DateTime? now,
}) {
  final reference = now ?? DateTime.now();
  final monthDate = DateTime(record.year, record.month, 1);
  final monthLabel = DateFormat('MMM yyyy').format(monthDate).toUpperCase();
  final currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  final remaining = record.remainingBalance;
  final isOverBudget = remaining < 0;
  final balanceLabel =
      isOverBudget ? 'Over Budget By' : 'Remaining Balance';
  final balanceText = hideSummary
      ? '₹••••'
      : currency.format(remaining.abs());

  final utilizationPercent = hideSummary
      ? 0
      : (record.utilizationRatio * 100).round().clamp(0, 100);
  final usedPillText = hideSummary
      ? '••% used'
      : '${(record.utilizationRatio * 100).toStringAsFixed(0)}% used';

  final unpaid = record.items.where((i) => !i.isChecked).toList();
  final pendingCount = unpaid.length;
  final pendingText =
      pendingCount == 0 ? 'All paid' : '$pendingCount pending';
  final paidSummaryText = '${record.checkedCount}/${record.items.length} paid';

  String nextDueText = '';
  var isNextDueUrgent = false;
  final dueCandidates = <({String label, DateTime due})>[];
  for (final item in unpaid) {
    if (item.dueDayOfMonth == null) continue;
    final clamped = clampDueDate(record.year, record.month, item.dueDayOfMonth!);
    dueCandidates.add((label: item.label, due: clamped));
  }
  if (dueCandidates.isNotEmpty) {
    dueCandidates.sort((a, b) => a.due.compareTo(b.due));
    final today = DateTime(reference.year, reference.month, reference.day);
    final upcoming = dueCandidates.where((c) {
      final dueDateOnly = DateTime(c.due.year, c.due.month, c.due.day);
      return !dueDateOnly.isBefore(today);
    });
    final chosen = upcoming.isNotEmpty ? upcoming.first : dueCandidates.first;
    final chosenDay =
        DateTime(chosen.due.year, chosen.due.month, chosen.due.day);
    isNextDueUrgent = !chosenDay.isAfter(today);
    nextDueText =
        '${chosen.label} • Due ${formatOrdinalDay(chosen.due.day)}';
  }

  // Pick top active goal (uncompleted first, prioritizing Emergency Fund).
  // Hidden completely when Hide Summary is ON or when no goals exist.
  var hasGoal = false;
  var goalName = '';
  var goalProgressPercent = 0;
  var goalAmountText = '';
  var goalPercentText = '';

  if (!hideSummary && goals.isNotEmpty) {
    final recordsForGoal = <String, MonthlyExpenseRecord>{
      for (final r in allRecords) r.monthKey: r,
      record.monthKey: record,
    }.values.toList();

    const calc = GoalProgressCalculator();
    final snapshots = goals
        .map(
          (g) => calc.compute(
            goal: g,
            allRecords: recordsForGoal,
            now: reference,
          ),
        )
        .toList();

    final uncompleted = snapshots.where((s) => !s.isCompleted).toList();
    final pool = uncompleted.isNotEmpty ? uncompleted : snapshots;
    final emergency = pool.where((s) => s.goal.isEmergencyFund);
    final chosen = emergency.isNotEmpty ? emergency.first : pool.first;

    hasGoal = true;
    goalName = chosen.goal.name;
    goalProgressPercent = (chosen.progressRatio * 100).round().clamp(0, 100);
    goalAmountText =
        '${currency.format(chosen.currentBalance)} / ${currency.format(chosen.goal.targetAmount)}';
    goalPercentText = '$goalProgressPercent%';
  }

  return WidgetSnapshot(
    monthLabel: monthLabel,
    balanceLabel: balanceLabel,
    balanceText: balanceText,
    isOverBudget: isOverBudget,
    utilizationPercent: utilizationPercent,
    usedPillText: usedPillText,
    pendingCount: pendingCount,
    pendingText: pendingText,
    paidSummaryText: paidSummaryText,
    nextDueText: nextDueText,
    isNextDueUrgent: isNextDueUrgent,
    hasGoal: hasGoal,
    goalName: goalName,
    goalProgressPercent: goalProgressPercent,
    goalAmountText: goalAmountText,
    goalPercentText: goalPercentText,
    isHidden: hideSummary,
  );
}

/// Loads the current month snapshot, goals, and privacy flag from [storage]
/// and pushes a fresh [WidgetSnapshot] to [bridge].
Future<void> syncWidgetFromStorage(
  ExpenseStorageService storage,
  AndroidBridgeService bridge, {
  DateTime? now,
}) async {
  final reference = now ?? DateTime.now();
  final result = await storage.loadMonthWithCarryForward(
    reference.year,
    reference.month,
  );
  final hideSummary = await storage.loadHideSummary();
  final goals = await storage.loadSavingsGoals();
  final allRecords =
      goals.isNotEmpty ? await storage.loadAllMonthlyRecords() : const <MonthlyExpenseRecord>[];

  final snapshot = buildWidgetSnapshot(
    record: result.record,
    hideSummary: hideSummary,
    goals: goals,
    allRecords: allRecords,
    now: reference,
  );
  await bridge.syncWidget(snapshot);
}

/// Bridge for native Android home-screen widget updates and launcher shortcuts.
abstract class AndroidBridgeService {
  Future<void> syncWidget(WidgetSnapshot snapshot);
  Future<String?> consumeInitialLaunchAction();
  Stream<String> get launchActions;
}

/// Safe no-op implementation used in tests and on non-Android platforms (e.g. Web).
class NoopAndroidBridgeService implements AndroidBridgeService {
  const NoopAndroidBridgeService();

  @override
  Future<void> syncWidget(WidgetSnapshot snapshot) async {}

  @override
  Future<String?> consumeInitialLaunchAction() async => null;

  @override
  Stream<String> get launchActions => const Stream<String>.empty();
}

/// MethodChannel implementation communicating with `MainActivity.kt` on Android.
class MethodChannelAndroidBridgeService implements AndroidBridgeService {
  MethodChannelAndroidBridgeService._() {
    if (_isSupported) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onLaunchAction') {
          final action = call.arguments as String?;
          if (action != null && action.isNotEmpty) {
            _bufferedLaunchAction = action;
            if (_actionController.hasListener) {
              _actionController.add(action);
            }
          }
        }
      });
    }
  }

  static final MethodChannelAndroidBridgeService instance =
      MethodChannelAndroidBridgeService._();

  static const MethodChannel _channel =
      MethodChannel('com.letcode.in/android_bridge');

  final StreamController<String> _actionController =
      StreamController<String>.broadcast();
  String? _bufferedLaunchAction;

  bool get _isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Stream<String> get launchActions => _actionController.stream;

  @override
  Future<void> syncWidget(WidgetSnapshot snapshot) async {
    if (!_isSupported) return;
    try {
      await _channel.invokeMethod<void>('updateWidget', snapshot.toMap());
    } catch (_) {
      // Ignore on unsupported runners or older builds without the native channel.
    }
  }

  @override
  Future<String?> consumeInitialLaunchAction() async {
    if (!_isSupported) return null;
    final buffered = _bufferedLaunchAction;
    if (buffered != null) {
      _bufferedLaunchAction = null;
      return buffered;
    }
    try {
      return await _channel.invokeMethod<String>('getInitialLaunchAction');
    } catch (_) {
      return null;
    }
  }
}
