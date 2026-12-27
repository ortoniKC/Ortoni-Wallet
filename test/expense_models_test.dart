import 'package:flutter_test/flutter_test.dart';
import 'package:ortoni_wallet/models/expense_models.dart';

void main() {
  group('MonthlyExpenseRecord', () {
    test('initializes with all 7 default categories including Prepayment', () {
      final record = MonthlyExpenseRecord(year: 2026, month: 11);

      expect(record.items.length, 7);
      expect(
        record.items.map((e) => e.label).toList(),
        [
          'EMI',
          'Prepayment',
          'Savings',
          'Bills & utilities',
          'Living & Groceries',
          'Health & Insurance',
          'Others',
        ],
      );
    });

    test('computes totals, checked totals, and remaining balance accurately', () {
      var record = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
      final emi = record.items.firstWhere((i) => i.categoryId == 'emi');
      final savings = record.items.firstWhere((i) => i.categoryId == 'savings');

      record = record.updateItem(emi.copyWith(amount: 25000, isChecked: true));
      record =
          record.updateItem(savings.copyWith(amount: 20000, isChecked: false));

      expect(record.totalAllocated, 45000);
      expect(record.totalChecked, 25000);
      expect(record.remainingBalance, 55000);
      expect(record.checkedCount, 1);
      expect(record.monthKey, '2026-11');
      expect(record.utilizationRatio, 0.45);
    });

    test('handles zero salary and over-budget utilization clamping', () {
      var zeroRecord = MonthlyExpenseRecord(year: 2026, month: 11, salary: 0);
      expect(zeroRecord.utilizationRatio, 0.0);
      expect(zeroRecord.remainingBalance, 0.0);

      final others = zeroRecord.items.firstWhere((i) => i.categoryId == 'others');
      zeroRecord = zeroRecord.updateItem(others.copyWith(amount: 5000));
      expect(zeroRecord.utilizationRatio, 1.0);
      expect(zeroRecord.remainingBalance, -5000.0);

      var overBudget = MonthlyExpenseRecord(year: 2026, month: 11, salary: 10000);
      final emi = overBudget.items.firstWhere((i) => i.categoryId == 'emi');
      overBudget = overBudget.updateItem(emi.copyWith(amount: 15000));
      expect(overBudget.utilizationRatio, 1.0);
      expect(overBudget.remainingBalance, -5000.0);
    });

    test('serializes and deserializes JSON cleanly including subAmounts', () {
      var record = MonthlyExpenseRecord(year: 2026, month: 11, salary: 85000);
      final bills =
          record.items.firstWhere((i) => i.categoryId == 'bills_utilities');
      record = record.updateItem(
        bills.copyWith(
          amount: 4500,
          isChecked: true,
          subAmounts: {'house_maintenance': 3000, 'gas_bill': 1500, 'fuel': 0},
        ),
      );

      final decoded = MonthlyExpenseRecord.fromJson(record.toJson());
      expect(decoded.year, 2026);
      expect(decoded.month, 11);
      expect(decoded.salary, 85000);
      expect(decoded.totalAllocated, 4500);
      expect(decoded.checkedCount, 1);

      final decodedBills =
          decoded.items.firstWhere((i) => i.categoryId == 'bills_utilities');
      expect(decodedBills.subAmounts['house_maintenance'], 3000);
      expect(decodedBills.subAmounts['gas_bill'], 1500);
      expect(decodedBills.subAmounts.containsKey('fuel'), isFalse);
    });

    test('normalizes legacy JSON without label/color fields', () {
      final legacyJson = {
        'year': 2026,
        'month': 5,
        'salary': 50000,
        'items': [
          {'categoryId': 'emi', 'amount': 12000, 'isChecked': true},
        ],
      };

      final decoded = MonthlyExpenseRecord.fromJson(legacyJson);
      expect(decoded.items.first.label, 'EMI');
      expect(decoded.items.first.amount, 12000);
      expect(decoded.items.first.subcategories.length, 3);
      expect(decoded.items.first.categoryType, CategoryType.expense);
    });

    test('separates Savings from true Expenses and computes savings rates', () {
      var record = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
      record = record.updateItem(
        record.items.firstWhere((i) => i.categoryId == 'emi').copyWith(amount: 30000),
      );
      record = record.updateItem(
        record.items.firstWhere((i) => i.categoryId == 'savings').copyWith(amount: 20000),
      );

      expect(record.totalAllocated, 50000);
      expect(record.totalExpenses, 30000);
      expect(record.totalSavings, 20000);
      expect(record.remainingBalance, 50000);
      expect(record.allocatedSavingsRate, 0.20);
      expect(record.netSavingsRate, 0.70);
    });

    test('infers Savings categoryType on legacy JSON while honoring explicit override', () {
      final legacy = MonthlyExpenseRecord.fromJson({
        'year': 2026,
        'month': 5,
        'salary': 80000,
        'items': [
          {'categoryId': 'savings', 'label': 'Savings', 'amount': 15000},
          {'categoryId': 'sip_fund', 'label': 'Monthly SIP', 'amount': 10000},
        ],
      });
      expect(legacy.totalSavings, 25000);
      expect(legacy.totalExpenses, 0);

      final overridden = MonthlyExpenseRecord.fromJson({
        'year': 2026,
        'month': 5,
        'salary': 80000,
        'items': [
          {
            'categoryId': 'savings',
            'label': 'Savings',
            'categoryType': 'expense',
            'amount': 15000,
          },
        ],
      });
      expect(overridden.totalSavings, 0);
      expect(overridden.totalExpenses, 15000);
    });
  });
}
