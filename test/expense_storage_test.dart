import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:save_on_expense/models/credit_card_models.dart';
import 'package:save_on_expense/models/expense_models.dart';
import 'package:save_on_expense/services/expense_storage_service.dart';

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
  });
}
