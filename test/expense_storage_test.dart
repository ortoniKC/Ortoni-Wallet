import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ortoni_wallet/models/credit_card_models.dart';
import 'package:ortoni_wallet/models/expense_models.dart';
import 'package:ortoni_wallet/models/goal_models.dart';
import 'package:ortoni_wallet/models/reminder_models.dart';
import 'package:ortoni_wallet/services/expense_storage_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ExpenseStorageService carry-forward & templates', () {
    test('carries forward salary and category amounts to next month with unchecked state',
        () async {
      final storage = ExpenseStorageService();

      var nov = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
      nov = nov.updateItem(
        nov.items
            .firstWhere((i) => i.categoryId == 'emi')
            .copyWith(amount: 22000, isChecked: true),
      );
      nov = nov.updateItem(
        nov.items
            .firstWhere((i) => i.categoryId == 'savings')
            .copyWith(amount: 15000, isChecked: true),
      );
      nov = nov.updateItem(
        nov.items
            .firstWhere((i) => i.categoryId == 'prepayment')
            .copyWith(
              amount: 50000,
              isChecked: true,
              subAmounts: {'house': 50000},
            ),
      );
      await storage.saveMonthRecord(nov);

      final decResult = await storage.loadMonthWithCarryForward(2026, 12);

      expect(decResult.carriedFromDate, DateTime(2026, 11, 1));
      expect(decResult.record.year, 2026);
      expect(decResult.record.month, 12);
      expect(decResult.record.salary, 100000);

      final decEmi =
          decResult.record.items.firstWhere((i) => i.categoryId == 'emi');
      final decSavings =
          decResult.record.items.firstWhere((i) => i.categoryId == 'savings');
      final decPrepayment = decResult.record.items
          .firstWhere((i) => i.categoryId == 'prepayment');

      expect(decEmi.amount, 22000);
      expect(decEmi.isChecked, isFalse);
      expect(decSavings.amount, 15000);
      expect(decSavings.isChecked, isFalse);
      expect(decPrepayment.amount, 0);
      expect(decPrepayment.subAmounts, isEmpty);
      expect(decPrepayment.isChecked, isFalse);
    });

    test('editing carried-forward month saves independently without mutating prior month',
        () async {
      final storage = ExpenseStorageService();

      var nov = MonthlyExpenseRecord(year: 2026, month: 11, salary: 90000);
      nov = nov.updateItem(
        nov.items
            .firstWhere((i) => i.categoryId == 'emi')
            .copyWith(amount: 20000, isChecked: true),
      );
      await storage.saveMonthRecord(nov);

      final decResult = await storage.loadMonthWithCarryForward(2026, 12);
      final updatedDec = decResult.record.updateItem(
        decResult.record.items
            .firstWhere((i) => i.categoryId == 'emi')
            .copyWith(amount: 25000, isChecked: true),
      );
      await storage.saveMonthRecord(updatedDec);

      final reloadedNov = await storage.loadMonthRecord(2026, 11);
      final reloadedDec = await storage.loadMonthWithCarryForward(2026, 12);

      expect(
        reloadedNov.items.firstWhere((i) => i.categoryId == 'emi').amount,
        20000,
      );
      expect(reloadedDec.carriedFromDate, isNull);
      expect(
        reloadedDec.record.items.firstWhere((i) => i.categoryId == 'emi').amount,
        25000,
      );
    });

    test('carries forward House maintenance & Gas bill every month, EB bill alternate months, and skips Fuel',
        () async {
      final storage = ExpenseStorageService();

      var nov = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
      nov = nov.updateItem(
        nov.items
            .firstWhere((i) => i.categoryId == 'bills_utilities')
            .copyWith(
          amount: 8400,
          isChecked: true,
          subAmounts: {
            'house_maintenance': 3000,
            'eb_bill': 2500,
            'gas_bill': 900,
            'fuel': 2000,
          },
        ),
      );
      await storage.saveMonthRecord(nov);

      final decResult = await storage.loadMonthWithCarryForward(2026, 12);
      final decBills = decResult.record.items
          .firstWhere((i) => i.categoryId == 'bills_utilities');
      expect(decBills.subAmounts['house_maintenance'], 3000);
      expect(decBills.subAmounts['gas_bill'], 900);
      expect(decBills.subAmounts['eb_bill'], isNull);
      expect(decBills.subAmounts['fuel'], isNull);
      expect(decBills.amount, 3900);

      await storage.saveMonthRecord(decResult.record);
      final janResult = await storage.loadMonthWithCarryForward(2027, 1);
      final janBills = janResult.record.items
          .firstWhere((i) => i.categoryId == 'bills_utilities');
      expect(janBills.subAmounts['house_maintenance'], 3000);
      expect(janBills.subAmounts['gas_bill'], 900);
      expect(janBills.subAmounts['eb_bill'], 2500);
      expect(janBills.subAmounts['fuel'], isNull);
      expect(janBills.amount, 6400);
    });

    test('carries forward Grocery & Parents under Living & Groceries, and skips others',
        () async {
      final storage = ExpenseStorageService();

      var nov = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
      nov = nov.updateItem(
        nov.items
            .firstWhere((i) => i.categoryId == 'living_groceries')
            .copyWith(
          amount: 19000,
          isChecked: true,
          subAmounts: {
            'grocery': 8000,
            'parents': 7000,
            'others': 4000,
          },
        ),
      );
      await storage.saveMonthRecord(nov);

      final decResult = await storage.loadMonthWithCarryForward(2026, 12);
      final decLiving = decResult.record.items
          .firstWhere((i) => i.categoryId == 'living_groceries');

      expect(decLiving.subAmounts['grocery'], 8000);
      expect(decLiving.subAmounts['parents'], 7000);
      expect(decLiving.subAmounts['others'], isNull);
      expect(decLiving.amount, 15000);
    });

    test('template edits apply to future months while preserving past saved snapshots',
        () async {
      final storage = ExpenseStorageService();

      // Save Nov 2026 with default template
      var nov = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
      nov = nov.updateItem(
        nov.items
            .firstWhere((i) => i.categoryId == 'emi')
            .copyWith(amount: 20000),
      );
      await storage.saveMonthRecord(nov);

      // User adds a custom "Subscriptions" category to their template
      final customTemplate = [
        ...defaultExpenseTemplate(),
        const CategoryConfig(
          id: 'subscriptions',
          label: 'Subscriptions',
          subtitle: 'Netflix, Spotify, Cloud',
          iconKey: 'subscriptions',
          recurrence: RecurrenceRule.monthly,
        ),
      ];
      await storage.saveExpenseTemplate(customTemplate);

      // Nov 2026 snapshot still has 7 categories
      final reloadedNov = await storage.loadMonthRecord(2026, 11);
      expect(reloadedNov.items.length, 7);

      // Dec 2026 (unvisited) gets the new 8-category template + carried forward EMI
      final decResult = await storage.loadMonthWithCarryForward(2026, 12);
      expect(decResult.record.items.length, 8);
      expect(
        decResult.record.items.any((i) => i.categoryId == 'subscriptions'),
        isTrue,
      );
      expect(
        decResult.record.items.firstWhere((i) => i.categoryId == 'emi').amount,
        20000,
      );
    });

    test('handles corrupted JSON gracefully and persists ThemeMode', () async {
      SharedPreferences.setMockInitialValues({
        'monthly_expense_2026-11': '{invalid_json',
      });
      final storage = ExpenseStorageService();

      final loaded = await storage.loadMonthWithCarryForward(2026, 11);
      expect(loaded.record.salary, 0);
      expect(loaded.record.totalAllocated, 0);

      expect(await storage.loadThemeMode(), ThemeMode.system);
      await storage.saveThemeMode(ThemeMode.dark);
      expect(await storage.loadThemeMode(), ThemeMode.dark);
      await storage.saveThemeMode(ThemeMode.light);
      expect(await storage.loadThemeMode(), ThemeMode.light);
    });

    test('upgrades legacy saved Amazon Pay ICICI card to include 5% on amazon',
        () async {
      final storage = ExpenseStorageService();
      await storage.saveCreditCards([
        const CreditCardRuleConfig(
          id: 'amazon_pay_icici',
          name: 'Amazon Pay ICICI',
          shortName: 'Amazon Pay',
          baseRate: 1.0,
          categoryRates: {},
          isEnabled: true,
        ),
      ]);

      final loaded = await storage.loadCreditCards();
      final amazonCard =
          loaded.firstWhere((c) => c.id == 'amazon_pay_icici');
      expect(amazonCard.categoryRates['amazon'], 5.0);
      expect(loaded.any((c) => c.id == 'axis_flipkart'), isTrue);
      expect(loaded.any((c) => c.id == 'idfc_select'), isTrue);
    });

    test('exportBackup and importBackup round-trip replaceAll & merge modes',
        () async {
      final storage = ExpenseStorageService();

      await storage.saveThemeMode(ThemeMode.dark);
      await storage.saveMonthRecord(
        MonthlyExpenseRecord(
          year: 2026,
          month: 1,
          salary: 85000,
          items: [
            CategoryExpenseItem.fromConfig(
              defaultExpenseTemplate().first,
              amount: 15000,
              isChecked: true,
            ),
          ],
        ),
      );
      await storage.saveCreditCards([
        ...defaultCreditCards(),
        const CreditCardRuleConfig(
          id: 'custom_test_card',
          name: 'Custom Test Card',
          shortName: 'TestCard',
          baseRate: 2.0,
          categoryRates: {'dining': 5.0},
          isEnabled: true,
        ),
      ]);

      final exported = await storage.exportBackup();
      final jsonStr = exported.toPrettyJsonString();
      final parsed = AppBackupData.parseJsonString(jsonStr);

      expect(parsed.monthlyRecords.length, 1);
      expect(parsed.monthlyRecords.first.salary, 85000);
      expect(parsed.themeMode, ThemeMode.dark);
      expect(parsed.creditCards.any((c) => c.id == 'custom_test_card'), isTrue);

      // Add a different local month, then test merge preserves it
      SharedPreferences.setMockInitialValues({});
      await storage.saveMonthRecord(
        MonthlyExpenseRecord(year: 2026, month: 2, salary: 90000),
      );
      await storage.importBackup(parsed, mode: BackupImportMode.merge);

      final janMerged = await storage.loadMonthRecord(2026, 1);
      final febMerged = await storage.loadMonthRecord(2026, 2);
      expect(janMerged.salary, 85000);
      expect(febMerged.salary, 90000);

      // Test replaceAll removes February and restores only January
      await storage.importBackup(parsed, mode: BackupImportMode.replaceAll);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('monthly_expense_2026-02'), isFalse);
      expect(prefs.containsKey('monthly_expense_2026-01'), isTrue);
      expect(await storage.loadThemeMode(), ThemeMode.dark);
    });

    test('AppBackupData.parseJsonString throws FormatException on invalid JSON',
        () {
      expect(
        () => AppBackupData.parseJsonString('not json'),
        throwsFormatException,
      );
      expect(
        () => AppBackupData.parseJsonString('{"hello": "world"}'),
        throwsFormatException,
      );
    });

    test(
        'syncTemplateAdditionsToMonth adds new category to saved current month and following month',
        () async {
      final storage = ExpenseStorageService();
      final baseTemplate = defaultExpenseTemplate();

      // Save current month (2026-11) with salary and first item checked.
      await storage.saveMonthRecord(
        MonthlyExpenseRecord(
          year: 2026,
          month: 11,
          salary: 75000,
          items: [
            CategoryExpenseItem.fromConfig(
              baseTemplate.first,
              amount: 12000,
              isChecked: true,
            ),
            ...baseTemplate.skip(1).map((c) => CategoryExpenseItem.fromConfig(c)),
          ],
        ),
      );

      final newCategory = baseTemplate.first.copyWith(
        id: 'pet_care',
        label: 'Pet Care',
        subtitle: 'Food & vet',
        recurrence: RecurrenceRule.monthly,
      );
      final updatedTemplate = [...baseTemplate, newCategory];
      await storage.saveExpenseTemplate(updatedTemplate);
      await storage.syncTemplateAdditionsToMonth(2026, 11, updatedTemplate);

      final current = await storage.loadMonthRecord(2026, 11);
      expect(current.items.any((i) => i.categoryId == 'pet_care'), isTrue);
      expect(current.items.first.amount, 12000);
      expect(current.items.first.isChecked, isTrue);

      final nextMonth = await storage.loadMonthRecord(2026, 12);
      expect(nextMonth.items.any((i) => i.categoryId == 'pet_care'), isTrue);
    });

    test('AppBackupData.parseJsonString throws FormatException on malformed nested types and dates',
        () {
      expect(
        () => AppBackupData.parseJsonString('{"monthlyRecords": [123]}'),
        throwsFormatException,
      );
      expect(
        () => AppBackupData.parseJsonString(
          '{"monthlyRecords": [{"year": 2026, "month": 13}]}',
        ),
        throwsFormatException,
      );
      expect(
        () => AppBackupData.parseJsonString(
          '{"monthlyRecords": [{"year": 2026}]}',
        ),
        throwsFormatException,
      );
      expect(
        () => AppBackupData.parseJsonString('{"expenseTemplate": "bad"}'),
        throwsFormatException,
      );
    });

    test('merge preserves local themeMode and hideSummary; replaceAll restores hideSummary',
        () async {
      final storage = ExpenseStorageService();
      await storage.saveThemeMode(ThemeMode.dark);
      await storage.saveHideSummary(true);
      final exported = await storage.exportBackup();
      expect(exported.hideSummary, isTrue);

      final parsed = AppBackupData.parseJsonString(exported.toPrettyJsonString());

      // Local device prefers light theme & visible summary.
      SharedPreferences.setMockInitialValues({});
      await storage.saveThemeMode(ThemeMode.light);
      await storage.saveHideSummary(false);

      await storage.importBackup(parsed, mode: BackupImportMode.merge);
      expect(await storage.loadThemeMode(), ThemeMode.light);
      expect(await storage.loadHideSummary(), isFalse);

      await storage.importBackup(parsed, mode: BackupImportMode.replaceAll);
      expect(await storage.loadThemeMode(), ThemeMode.dark);
      expect(await storage.loadHideSummary(), isTrue);
    });

    test('syncTemplateAdditionsToMonth detects new subcategory even when another was removed',
        () async {
      final storage = ExpenseStorageService();
      final base = defaultExpenseTemplate();
      final emi = base.first;

      await storage.saveMonthRecord(
        MonthlyExpenseRecord(year: 2026, month: 11, salary: 50000),
      );

      // Remove 1 subcategory and add 1 new subcategory (same length: 3 -> 3).
      final updatedEmi = emi.copyWith(
        subcategories: [
          emi.subcategories[0],
          emi.subcategories[1],
          const SubcategoryConfig(id: 'car_loan', label: 'Car loan'),
        ],
      );
      final updatedTemplate = [updatedEmi, ...base.skip(1)];

      final changed = await storage.syncTemplateAdditionsToMonth(
        2026,
        11,
        updatedTemplate,
      );
      expect(changed, isTrue);

      final reloaded = await storage.loadMonthRecord(2026, 11);
      final reloadedEmi =
          reloaded.items.firstWhere((i) => i.categoryId == 'emi');
      expect(reloadedEmi.subcategories.any((s) => s.id == 'car_loan'), isTrue);
      // Previously saved subcategory stays intact in the historical snapshot.
      expect(reloadedEmi.subcategories.any((s) => s.id == 'cc_bill'), isTrue);
    });

    test('carry-forward honors alternateMonth recurrence for flat amounts when subcategories exist',
        () async {
      final storage = ExpenseStorageService();
      final template = [
        const CategoryConfig(
          id: 'bi_monthly',
          label: 'Bi-monthly Utility',
          subtitle: 'Alternate month flat test',
          recurrence: RecurrenceRule.alternateMonth,
          subcategories: [
            SubcategoryConfig(
              id: 'water',
              label: 'Water',
              recurrence: RecurrenceRule.alternateMonth,
            ),
          ],
        ),
      ];
      await storage.saveExpenseTemplate(template);
      await storage.saveMonthRecord(
        MonthlyExpenseRecord(
          year: 2026,
          month: 11,
          salary: 50000,
          items: [
            CategoryExpenseItem.fromConfig(template.first, amount: 1800),
          ],
        ),
      );

      final dec = await storage.loadMonthWithCarryForward(2026, 12);
      expect(dec.record.items.first.amount, 0);

      await storage.saveMonthRecord(dec.record);
      final jan = await storage.loadMonthWithCarryForward(2027, 1);
      expect(jan.record.items.first.amount, 1800);
    });

    test('loadAllMonthlyRecords sorts chronologically and skips corrupt entries',
        () async {
      SharedPreferences.setMockInitialValues({
        'monthly_expense_2026-09': '{broken',
      });
      final storage = ExpenseStorageService();
      await storage.saveMonthRecord(
        MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000),
      );
      await storage.saveMonthRecord(
        MonthlyExpenseRecord(year: 2026, month: 8, salary: 90000),
      );

      final all = await storage.loadAllMonthlyRecords();
      expect(all.map((r) => r.monthKey).toList(), ['2026-08', '2026-11']);
    });

    test('v1 backup without categoryType migrates Savings category automatically',
        () {
      const v1Backup = '''
{
  "app": "ortoni_wallet",
  "version": 1,
  "expenseTemplate": [
    {"id": "emi", "label": "EMI", "subtitle": "Loans"},
    {"id": "savings", "label": "Savings", "subtitle": "SIPs"}
  ],
  "creditCards": [],
  "monthlyRecords": [
    {
      "year": 2026,
      "month": 10,
      "salary": 100000,
      "items": [
        {"categoryId": "emi", "amount": 25000},
        {"categoryId": "savings", "amount": 20000}
      ]
    }
  ]
}
''';
      final parsed = AppBackupData.parseJsonString(v1Backup);
      expect(parsed.version, 1);
      expect(
        parsed.expenseTemplate.firstWhere((c) => c.id == 'savings').categoryType,
        CategoryType.savings,
      );
      expect(parsed.monthlyRecords.first.totalExpenses, 25000);
      expect(parsed.monthlyRecords.first.totalSavings, 20000);
    });

    test('syncTemplateAdditionsToMonth syncs dueDayOfMonth updates to active saved month',
        () async {
      final storage = ExpenseStorageService();
      final base = defaultExpenseTemplate();
      await storage.saveExpenseTemplate(base);
      final nov = await storage.loadMonthRecord(2026, 11);
      await storage.saveMonthRecord(nov);

      final updated = base
          .map((c) => c.id == 'emi' ? c.copyWith(dueDayOfMonth: 5) : c)
          .toList();
      final synced = await storage.syncTemplateAdditionsToMonth(
        2026,
        11,
        updated,
      );
      expect(synced, isTrue);

      final reloaded = await storage.loadMonthRecord(2026, 11);
      expect(
        reloaded.items.firstWhere((i) => i.categoryId == 'emi').dueDayOfMonth,
        5,
      );
    });

    test('v3 backup round-trips goals, reminders, and lastBackupAt with merge vs replaceAll',
        () async {
      final storage = ExpenseStorageService();
      final goal = SavingsGoal(
        id: 'ef',
        name: 'Emergency Fund',
        targetAmount: 100000,
        isEmergencyFund: true,
        links: const [GoalLink(categoryId: 'savings')],
        createdAt: DateTime(2026, 10, 1),
      );
      const reminders = ReminderSettings(
        billRemindersEnabled: true,
        leadDays: 2,
        hour: 10,
        minute: 30,
        monthStartEnabled: true,
        monthStartDay: 2,
        backupReminderEnabled: true,
        backupIntervalDays: 14,
      );
      final backupDate = DateTime(2026, 11, 10, 14, 0);

      await storage.saveSavingsGoals([goal]);
      await storage.saveReminderSettings(reminders);
      await storage.saveLastBackupAt(backupDate);

      final exported = await storage.exportBackup();
      expect(exported.version, 3);
      final reparsed = AppBackupData.parseJsonString(exported.toPrettyJsonString());
      expect(reparsed.savingsGoals.single.name, 'Emergency Fund');
      expect(reparsed.reminderSettings?.leadDays, 2);
      expect(reparsed.lastBackupAt, backupDate);

      // Reset local reminders to verify merge preserves local reminders
      // while replaceAll restores backup reminders.
      await storage.saveReminderSettings(
        const ReminderSettings(billRemindersEnabled: false, leadDays: 0),
      );
      await storage.saveSavingsGoals([
        SavingsGoal(
          id: 'local_only',
          name: 'Bike',
          targetAmount: 50000,
          createdAt: DateTime(2026, 11, 1),
        ),
      ]);

      await storage.importBackup(reparsed, mode: BackupImportMode.merge);
      final mergedGoals = await storage.loadSavingsGoals();
      expect(mergedGoals.map((g) => g.id).toSet(), {'local_only', 'ef'});
      expect((await storage.loadReminderSettings()).leadDays, 0);

      await storage.importBackup(reparsed, mode: BackupImportMode.replaceAll);
      final replacedGoals = await storage.loadSavingsGoals();
      expect(replacedGoals.map((g) => g.id).toList(), ['ef']);
      expect((await storage.loadReminderSettings()).leadDays, 2);
      expect(await storage.loadLastBackupAt(), backupDate);
    });
  });
}
