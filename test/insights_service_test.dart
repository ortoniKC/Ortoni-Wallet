import 'package:flutter_test/flutter_test.dart';
import 'package:ortoni_wallet/models/expense_models.dart';
import 'package:ortoni_wallet/services/insights_service.dart';

MonthlyExpenseRecord _buildMonth(
  int year,
  int month, {
  required double salary,
  double emi = 0,
  double savings = 0,
  double utilities = 0,
  bool emiPaid = false,
}) {
  var record = MonthlyExpenseRecord(year: year, month: month, salary: salary);
  if (emi > 0) {
    record = record.updateItem(
      record.items
          .firstWhere((i) => i.categoryId == 'emi')
          .copyWith(amount: emi, isChecked: emiPaid),
    );
  }
  if (savings > 0) {
    record = record.updateItem(
      record.items
          .firstWhere((i) => i.categoryId == 'savings')
          .copyWith(amount: savings, isChecked: true),
    );
  }
  if (utilities > 0) {
    record = record.updateItem(
      record.items
          .firstWhere((i) => i.categoryId == 'bills_utilities')
          .copyWith(amount: utilities),
    );
  }
  return record;
}

void main() {
  const service = InsightsService();

  group('InsightsService', () {
    test('returns empty summary when there are no saved months', () {
      final summary = service.compute(const [], range: InsightsRange.sixMonths);
      expect(summary.isEmpty, isTrue);
      expect(summary.hasMultiMonthData, isFalse);
      expect(summary.latestPoint, isNull);
    });

    test('handles single month with accurate savings rate and no delta', () {
      final summary = service.compute(
        [
          _buildMonth(2026, 11, salary: 100000, emi: 30000, savings: 20000),
        ],
        range: InsightsRange.threeMonths,
      );

      expect(summary.isEmpty, isFalse);
      expect(summary.hasMultiMonthData, isFalse);
      expect(summary.latestNetSavingsRate, 0.70); // (100k - 30k) / 100k
      expect(summary.latestAllocatedSavingsRate, 0.20); // 20k / 100k
      expect(summary.netSavingsRateDelta, isNull);
      expect(summary.expenseDeltaPercent, isNull);
      expect(summary.categorySeries.length, 2);
      expect(summary.categorySeries.first.categoryId, 'emi');
      expect(summary.categorySeries.last.isSavings, isTrue);
    });

    test('slices records by range and sorts chronologically regardless of input order', () {
      final records = [
        _buildMonth(2026, 11, salary: 100000, emi: 20000, savings: 25000, emiPaid: true),
        _buildMonth(2026, 8, salary: 90000, emi: 25000, savings: 15000),
        _buildMonth(2026, 10, salary: 100000, emi: 25000, savings: 20000, emiPaid: true),
        _buildMonth(2026, 9, salary: 95000, emi: 25000, savings: 18000),
      ];

      final threeM = service.compute(records, range: InsightsRange.threeMonths);
      expect(threeM.points.map((p) => p.monthKey).toList(), [
        '2026-09',
        '2026-10',
        '2026-11',
      ]);
      expect(threeM.avgSavings, closeTo((18000 + 20000 + 25000) / 3, 0.01));
      expect(threeM.expenseDeltaPercent, closeTo(-20.0, 0.01));
      expect(threeM.netSavingsRateDelta, closeTo(0.05, 0.001)); // 80% - 75%

      final all = service.compute(records, range: InsightsRange.all);
      expect(all.points.length, 4);
      expect(all.points.first.monthKey, '2026-08');
    });

    test('handles zero-income months and negative remaining balances cleanly', () {
      final records = [
        _buildMonth(2026, 10, salary: 0, emi: 10000),
        _buildMonth(2026, 11, salary: 50000, emi: 60000, savings: 5000),
      ];

      final summary = service.compute(records, range: InsightsRange.sixMonths);
      expect(summary.points.first.netSavingsRate, 0.0);
      expect(summary.points.last.netSavingsRate, closeTo(-0.20, 0.001));
      expect(summary.points.last.remainingBalance, -15000);
      // Average net savings rate ignores the zero-income month.
      expect(summary.avgNetSavingsRate, closeTo(-0.20, 0.001));
      expect(summary.netSavingsRateDelta, isNull);
    });
  });
}
