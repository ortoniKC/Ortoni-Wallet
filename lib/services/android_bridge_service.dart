import 'dart:async';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/expense_models.dart';
import '../models/reminder_models.dart';

/// Privacy-safe payload pushed to the native Android home-screen widget.
/// When [isHidden] is `true`, [balanceText] is pre-masked (`₹••••`) in Dart
/// so raw amounts never enter Android widget storage.
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.monthLabel,
    required this.balanceLabel,
    required this.balanceText,
    required this.pendingCount,
    required this.pendingText,
    required this.nextDueText,
    required this.isHidden,
  });

  final String monthLabel;
  final String balanceLabel;
  final String balanceText;
  final int pendingCount;
  final String pendingText;
  final String nextDueText;
  final bool isHidden;

  Map<String, dynamic> toMap() => {
        'monthLabel': monthLabel,
        'balanceLabel': balanceLabel,
        'balanceText': balanceText,
        'pendingText': pendingText,
        'nextDueText': nextDueText,
      };
}

/// Builds a [WidgetSnapshot] from a monthly record and privacy setting.
WidgetSnapshot buildWidgetSnapshot({
  required MonthlyExpenseRecord record,
  required bool hideSummary,
  DateTime? now,
}) {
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

  final unpaid = record.items.where((i) => !i.isChecked).toList();
  final pendingCount = unpaid.length;
  final pendingText =
      pendingCount == 0 ? 'All paid' : '$pendingCount pending';

  final reference = now ?? DateTime.now();
  String nextDueText = '';
  final dueCandidates = <({String label, DateTime due})>[];
  for (final item in unpaid) {
    if (item.dueDayOfMonth == null) continue;
    final clamped = clampDueDate(record.year, record.month, item.dueDayOfMonth!);
    dueCandidates.add((label: item.label, due: clamped));
  }
  if (dueCandidates.isNotEmpty) {
    dueCandidates.sort((a, b) => a.due.compareTo(b.due));
    // Prefer the earliest unpaid bill due today or later; fall back to earliest overdue.
    final upcoming = dueCandidates.where(
      (c) => !DateTime(c.due.year, c.due.month, c.due.day).isBefore(
        DateTime(reference.year, reference.month, reference.day),
      ),
    );
    final chosen = upcoming.isNotEmpty ? upcoming.first : dueCandidates.first;
    nextDueText =
        '${chosen.label} • Due ${formatOrdinalDay(chosen.due.day)}';
  }

  return WidgetSnapshot(
    monthLabel: monthLabel,
    balanceLabel: balanceLabel,
    balanceText: balanceText,
    pendingCount: pendingCount,
    pendingText: pendingText,
    nextDueText: nextDueText,
    isHidden: hideSummary,
  );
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
            _actionController.add(action);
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
    try {
      return await _channel.invokeMethod<String>('getInitialLaunchAction');
    } catch (_) {
      return null;
    }
  }
}
