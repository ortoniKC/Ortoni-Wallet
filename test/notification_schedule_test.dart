import 'package:flutter_test/flutter_test.dart';
import 'package:ortoni_wallet/models/expense_models.dart';
import 'package:ortoni_wallet/models/reminder_models.dart';
import 'package:ortoni_wallet/services/notification_service.dart';

void main() {
  group('Date clamping & ordinals', () {
    test('clampDueDate handles Feb non-leap, Feb leap year, and 30-day months', () {
      expect(clampDueDate(2026, 2, 31), DateTime(2026, 2, 28, 9, 0));
      expect(clampDueDate(2028, 2, 31), DateTime(2028, 2, 29, 9, 0));
      expect(clampDueDate(2026, 4, 31), DateTime(2026, 4, 30, 9, 0));
      expect(clampDueDate(2026, 11, 5, hour: 10, minute: 30),
          DateTime(2026, 11, 5, 10, 30));
    });

    test('formatOrdinalDay formats teen exceptions and standard suffixes', () {
      expect(formatOrdinalDay(1), '1st');
      expect(formatOrdinalDay(2), '2nd');
      expect(formatOrdinalDay(3), '3rd');
      expect(formatOrdinalDay(4), '4th');
      expect(formatOrdinalDay(11), '11th');
      expect(formatOrdinalDay(12), '12th');
      expect(formatOrdinalDay(13), '13th');
      expect(formatOrdinalDay(21), '21st');
      expect(formatOrdinalDay(22), '22nd');
      expect(formatOrdinalDay(23), '23rd');
      expect(formatOrdinalDay(31), '31st');
    });
  });

  group('buildReminderSchedule', () {
    final template = [
      const CategoryConfig(
        id: 'rent',
        label: 'Rent',
        subtitle: 'Monthly rent',
        dueDayOfMonth: 5,
      ),
      const CategoryConfig(
        id: 'emi',
        label: 'EMI',
        subtitle: 'Loan',
        dueDayOfMonth: 10,
      ),
    ];

    test('returns empty list when all reminders are disabled', () {
      final rec = MonthlyExpenseRecord(year: 2026, month: 11, salary: 80000);
      final items = buildReminderSchedule(
        settings: const ReminderSettings(),
        template: template,
        currentRecord: rec,
        hideSummary: false,
        now: DateTime(2026, 11, 1, 8, 0),
      );
      expect(items, isEmpty);
    });

    test('skips paid bills in current month and keeps next month reminder', () {
      final rec = MonthlyExpenseRecord(
        year: 2026,
        month: 11,
        salary: 80000,
        items: [
          CategoryExpenseItem.fromConfig(template[0], amount: 18000, isChecked: true),
          CategoryExpenseItem.fromConfig(template[1], amount: 12000, isChecked: false),
        ],
      );

      final items = buildReminderSchedule(
        settings: const ReminderSettings(
          billRemindersEnabled: true,
          leadDays: 1,
          hour: 9,
          minute: 0,
        ),
        template: template,
        currentRecord: rec,
        hideSummary: false,
        now: DateTime(2026, 11, 1, 8, 0),
      );

      // Rent skipped for Nov (paid), scheduled for Dec; EMI scheduled for Nov & Dec.
      expect(items.length, 3);
      expect(items.any((i) => i.fireAt == DateTime(2026, 11, 4, 9, 0)), isFalse);
      expect(items.any((i) => i.fireAt == DateTime(2026, 12, 4, 9, 0)), isTrue);
      final novEmi =
          items.firstWhere((i) => i.fireAt == DateTime(2026, 11, 9, 9, 0));
      expect(novEmi.body, contains('₹12,000'));
    });

    test('omits exact rupee amounts when hideSummary is true', () {
      final rec = MonthlyExpenseRecord(
        year: 2026,
        month: 11,
        salary: 80000,
        items: [
          CategoryExpenseItem.fromConfig(template[1], amount: 12000, isChecked: false),
        ],
      );

      final items = buildReminderSchedule(
        settings: const ReminderSettings(
          billRemindersEnabled: true,
          leadDays: 0,
        ),
        template: template,
        currentRecord: rec,
        hideSummary: true,
        now: DateTime(2026, 11, 1, 8, 0),
      );
      for (final item in items) {
        expect(item.body, isNot(contains('₹')));
      }
    });

    test('schedules month-start rollover wrapping to next month when past', () {
      final rec = MonthlyExpenseRecord(year: 2026, month: 11, salary: 80000);
      final items = buildReminderSchedule(
        settings: const ReminderSettings(
          monthStartEnabled: true,
          monthStartDay: 1,
          hour: 9,
          minute: 0,
        ),
        template: const [],
        currentRecord: rec,
        hideSummary: false,
        now: DateTime(2026, 11, 5, 10, 0),
      );
      expect(items.length, 1);
      expect(items.first.fireAt, DateTime(2026, 12, 1, 9, 0));
    });

    test('schedules periodic backup reminder based on lastBackupAt', () {
      final rec = MonthlyExpenseRecord(year: 2026, month: 11, salary: 80000);
      final items = buildReminderSchedule(
        settings: const ReminderSettings(
          backupReminderEnabled: true,
          backupIntervalDays: 30,
          hour: 9,
          minute: 0,
        ),
        template: const [],
        currentRecord: rec,
        hideSummary: false,
        lastBackupAt: DateTime(2026, 11, 1, 12, 0),
        now: DateTime(2026, 11, 5, 10, 0),
      );
      expect(items.length, 1);
      expect(items.first.fireAt, DateTime(2026, 12, 1, 9, 0));
    });
  });
}
