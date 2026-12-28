import 'package:flutter/foundation.dart'
    show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/expense_models.dart';
import '../models/reminder_models.dart';
import 'expense_storage_service.dart';

/// Pure description of a scheduled local notification (easy to unit-test).
class ScheduledReminder {
  const ScheduledReminder({
    required this.id,
    required this.title,
    required this.body,
    required this.fireAt,
    required this.channelId,
    required this.channelName,
  });

  final int id;
  final String title;
  final String body;
  final DateTime fireAt;
  final String channelId;
  final String channelName;
}

/// Computes all upcoming local notifications from [settings], [template],
/// [currentRecord], [lastBackupAt], and [hideSummary].
///
/// - Paid categories in the current month are automatically skipped.
/// - Exact rupee amounts are omitted whenever [hideSummary] is `true`.
/// - Due days `29..31` clamp safely to each month's last valid day.
List<ScheduledReminder> buildReminderSchedule({
  required ReminderSettings settings,
  required List<CategoryConfig> template,
  required MonthlyExpenseRecord currentRecord,
  required bool hideSummary,
  DateTime? lastBackupAt,
  DateTime? now,
}) {
  if (!settings.anyEnabled) return const [];

  final reference = now ?? DateTime.now();
  final currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );
  final scheduled = <ScheduledReminder>[];

  // 1. Per-category bill due reminders (current month + next month).
  if (settings.billRemindersEnabled) {
    final currentById = {
      for (final item in currentRecord.items) item.categoryId: item,
    };
    for (final cat in template) {
      final dueDay = cat.dueDayOfMonth ?? currentById[cat.id]?.dueDayOfMonth;
      if (dueDay == null) continue;

      final currentItem = currentById[cat.id];
      final currentPaid = currentItem?.isChecked ?? false;

      // Schedule for the current month (if unpaid & still in future) and next month.
      for (var offset = 0; offset <= 1; offset++) {
        final targetMonthDate = DateTime(reference.year, reference.month + offset, 1);
        final isSameAsRecord = targetMonthDate.year == currentRecord.year &&
            targetMonthDate.month == currentRecord.month;
        if (isSameAsRecord && currentPaid) continue;

        final clampedDue = clampDueDate(
          targetMonthDate.year,
          targetMonthDate.month,
          dueDay,
          hour: settings.hour,
          minute: settings.minute,
        );
        final fireAt = clampedDue.subtract(Duration(days: settings.leadDays));
        if (!fireAt.isAfter(reference)) continue;

        final whenText = switch (settings.leadDays) {
          0 => 'is due today',
          1 => 'is due tomorrow',
          _ => 'is due in ${settings.leadDays} days',
        };
        final amount = isSameAsRecord ? (currentItem?.amount ?? 0.0) : 0.0;
        final body = (!hideSummary && amount > 0)
            ? '${cat.label} (${currency.format(amount)}) $whenText — tap to mark paid.'
            : '${cat.label} $whenText — tap to review.';

        scheduled.add(
          ScheduledReminder(
            id: _stableId('bill_${cat.id}_${targetMonthDate.year}_${targetMonthDate.month}'),
            title: 'Bill Due Reminder',
            body: body,
            fireAt: fireAt,
            channelId: 'ortoni_bill_reminders',
            channelName: 'Bill Due Reminders',
          ),
        );
      }
    }
  }

  // 2. Month-start rollover reminder (next upcoming occurrence).
  if (settings.monthStartEnabled) {
    var candidate = clampDueDate(
      reference.year,
      reference.month,
      settings.monthStartDay,
      hour: settings.hour,
      minute: settings.minute,
    );
    if (!candidate.isAfter(reference)) {
      candidate = clampDueDate(
        reference.year,
        reference.month + 1,
        settings.monthStartDay,
        hour: settings.hour,
        minute: settings.minute,
      );
    }
    scheduled.add(
      ScheduledReminder(
        id: 910001,
        title: 'New Month Checklist Ready',
        body: 'Review carried-forward bills and salary for the new month.',
        fireAt: candidate,
        channelId: 'ortoni_monthly_reminders',
        channelName: 'Monthly Check-in',
      ),
    );
  }

  // 3. Periodic backup reminder based on lastBackupAt.
  if (settings.backupReminderEnabled) {
    final base = lastBackupAt ?? reference;
    var fireAt = DateTime(
      base.year,
      base.month,
      base.day,
      settings.hour,
      settings.minute,
    ).add(Duration(days: settings.backupIntervalDays));
    if (!fireAt.isAfter(reference)) {
      fireAt = DateTime(
        reference.year,
        reference.month,
        reference.day,
        settings.hour,
        settings.minute,
      ).add(const Duration(days: 1));
    }
    scheduled.add(
      ScheduledReminder(
        id: 910002,
        title: 'Back Up Ortoni Wallet',
        body: 'Keep your offline expense history safe by saving a JSON backup.',
        fireAt: fireAt,
        channelId: 'ortoni_backup_reminders',
        channelName: 'Backup Reminders',
      ),
    );
  }

  return scheduled;
}

int _stableId(String input) {
  var hash = 0x811c9dc5;
  for (final code in input.codeUnits) {
    hash ^= code;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return (hash % 800000) + 1000;
}

/// Abstraction for scheduling local reminders (mockable in tests).
abstract class NotificationService {
  Future<bool> requestPermission();
  Future<void> syncReminders(
    ExpenseStorageService storage, {
    DateTime? referenceDate,
  });
  Future<void> cancelAll();
}

/// No-op implementation for tests or unsupported platforms.
class NoopNotificationService implements NotificationService {
  const NoopNotificationService();

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> syncReminders(
    ExpenseStorageService storage, {
    DateTime? referenceDate,
  }) async {}

  @override
  Future<void> cancelAll() async {}
}

/// Android-first local notification scheduler using inexact alarms
/// (no `SCHEDULE_EXACT_ALARM` permission required).
class LocalNotificationService implements NotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get _isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> _ensureInitialized() async {
    if (_initialized || !_isSupported) return;
    tz_data.initializeTimeZones();
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: initSettings);
    _initialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    if (!_isSupported) return true;
    try {
      await _ensureInitialized();
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    } catch (e) {
      debugPrint('LocalNotificationService: permission request failed ($e)');
      return false;
    }
  }

  @override
  Future<void> cancelAll() async {
    if (!_isSupported) return;
    try {
      await _ensureInitialized();
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('LocalNotificationService: cancelAll failed ($e)');
    }
  }

  @override
  Future<void> syncReminders(
    ExpenseStorageService storage, {
    DateTime? referenceDate,
  }) async {
    if (!_isSupported) return;
    try {
      await _ensureInitialized();
      final settings = await storage.loadReminderSettings();
      await _plugin.cancelAll();
      if (!settings.anyEnabled) return;

      final now = referenceDate ?? DateTime.now();
      final template = await storage.loadExpenseTemplate();
      final current = await storage.loadMonthRecord(now.year, now.month);
      final hideSummary = await storage.loadHideSummary();
      final lastBackupAt = await storage.loadLastBackupAt();

      final items = buildReminderSchedule(
        settings: settings,
        template: template,
        currentRecord: current,
        hideSummary: hideSummary,
        lastBackupAt: lastBackupAt,
        now: now,
      );

      for (final item in items) {
        final scheduledDate = tz.TZDateTime.from(item.fireAt, tz.local);
        await _plugin.zonedSchedule(
          id: item.id,
          title: item.title,
          body: item.body,
          scheduledDate: scheduledDate,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              item.channelId,
              item.channelName,
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('LocalNotificationService: syncReminders failed ($e)');
    }
  }
}
