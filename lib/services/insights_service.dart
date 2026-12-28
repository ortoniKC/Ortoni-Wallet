import 'package:intl/intl.dart';
import '../models/expense_models.dart';

/// Time window selector for multi-month financial insights.
enum InsightsRange {
  threeMonths(label: '3M', monthCount: 3),
  sixMonths(label: '6M', monthCount: 6),
  twelveMonths(label: '12M', monthCount: 12),
  all(label: 'All', monthCount: null);

  const InsightsRange({
    required this.label,
    required this.monthCount,
  });

  final String label;
  final int? monthCount;
}

/// Aggregated income, true expense, and savings snapshot for a single month.
class MonthlyInsightPoint {
  const MonthlyInsightPoint({
    required this.year,
    required this.month,
    required this.shortLabel,
    required this.fullLabel,
    required this.monthKey,
    required this.totalIncome,
    required this.totalExpenses,
    required this.totalSavings,
    required this.remainingBalance,
    required this.allocatedSavingsRate,
    required this.netSavingsRate,
    required this.checkedCount,
    required this.totalCount,
  });

  final int year;
  final int month;
  final String shortLabel;
  final String fullLabel;
  final String monthKey;
  final double totalIncome;
  final double totalExpenses;
  final double totalSavings;
  final double remainingBalance;
  final double allocatedSavingsRate;
  final double netSavingsRate;
  final int checkedCount;
  final int totalCount;
}

/// Single month data point inside a category's historical series.
class CategoryHistoryPoint {
  const CategoryHistoryPoint({
    required this.year,
    required this.month,
    required this.shortLabel,
    required this.fullLabel,
    required this.amount,
    required this.isChecked,
  });

  final int year;
  final int month;
  final String shortLabel;
  final String fullLabel;
  final double amount;
  final bool isChecked;
}

/// Month-by-month spend/savings series for a single category across the selected range.
class CategoryHistorySeries {
  const CategoryHistorySeries({
    required this.categoryId,
    required this.label,
    required this.iconKey,
    required this.colorValue,
    required this.categoryType,
    required this.points,
    required this.total,
    required this.average,
    required this.latestAmount,
    this.deltaPercent,
  });

  final String categoryId;
  final String label;
  final String iconKey;
  final int colorValue;
  final CategoryType categoryType;
  final List<CategoryHistoryPoint> points;
  final double total;
  final double average;
  final double latestAmount;
  final double? deltaPercent;

  bool get isSavings => categoryType == CategoryType.savings;
}

/// Complete analytics summary computed purely from local saved [MonthlyExpenseRecord]s.
class InsightsSummary {
  const InsightsSummary({
    required this.points,
    required this.avgIncome,
    required this.avgExpenses,
    required this.avgSavings,
    required this.latestNetSavingsRate,
    required this.latestAllocatedSavingsRate,
    required this.avgNetSavingsRate,
    required this.categorySeries,
    this.netSavingsRateDelta,
    this.expenseDeltaPercent,
  });

  static const empty = InsightsSummary(
    points: [],
    avgIncome: 0,
    avgExpenses: 0,
    avgSavings: 0,
    latestNetSavingsRate: 0,
    latestAllocatedSavingsRate: 0,
    avgNetSavingsRate: 0,
    categorySeries: [],
  );

  final List<MonthlyInsightPoint> points;
  final double avgIncome;
  final double avgExpenses;
  final double avgSavings;
  final double latestNetSavingsRate;
  final double latestAllocatedSavingsRate;
  final double avgNetSavingsRate;
  final double? netSavingsRateDelta;
  final double? expenseDeltaPercent;
  final List<CategoryHistorySeries> categorySeries;

  bool get isEmpty => points.isEmpty;
  bool get hasMultiMonthData => points.length >= 2;
  MonthlyInsightPoint? get latestPoint => points.isNotEmpty ? points.last : null;
}

/// Computes multi-month trends, true savings rates, and per-category histories.
class InsightsService {
  const InsightsService();

  static final DateFormat _shortFmt = DateFormat('MMM');
  static final DateFormat _fullFmt = DateFormat('MMM yyyy');

  InsightsSummary compute(
    List<MonthlyExpenseRecord> allRecords, {
    required InsightsRange range,
  }) {
    if (allRecords.isEmpty) return InsightsSummary.empty;

    final sorted = List<MonthlyExpenseRecord>.from(allRecords)
      ..sort((a, b) => a.monthKey.compareTo(b.monthKey));

    final maxMonths = range.monthCount;
    final sliced = (maxMonths != null && sorted.length > maxMonths)
        ? sorted.sublist(sorted.length - maxMonths)
        : sorted;

    final points = sliced.map((record) {
      final date = DateTime(record.year, record.month, 1);
      return MonthlyInsightPoint(
        year: record.year,
        month: record.month,
        shortLabel: _shortFmt.format(date),
        fullLabel: _fullFmt.format(date),
        monthKey: record.monthKey,
        totalIncome: record.totalIncome,
        totalExpenses: record.totalExpenses,
        totalSavings: record.totalSavings,
        remainingBalance: record.remainingBalance,
        allocatedSavingsRate: record.allocatedSavingsRate,
        netSavingsRate: record.netSavingsRate,
        checkedCount: record.checkedCount,
        totalCount: record.items.length,
      );
    }).toList();

    final count = points.length;
    final avgIncome =
        points.fold(0.0, (sum, p) => sum + p.totalIncome) / count;
    final avgExpenses =
        points.fold(0.0, (sum, p) => sum + p.totalExpenses) / count;
    final avgSavings =
        points.fold(0.0, (sum, p) => sum + p.totalSavings) / count;

    final incomePoints = points.where((p) => p.totalIncome > 0).toList();
    final avgNetSavingsRate = incomePoints.isEmpty
        ? 0.0
        : incomePoints.fold(0.0, (sum, p) => sum + p.netSavingsRate) /
            incomePoints.length;

    final latest = points.last;
    final prev = points.length >= 2 ? points[points.length - 2] : null;

    final netSavingsRateDelta = (prev != null &&
            latest.totalIncome > 0 &&
            prev.totalIncome > 0)
        ? (latest.netSavingsRate - prev.netSavingsRate)
        : null;

    final expenseDeltaPercent = (prev != null && prev.totalExpenses > 0)
        ? ((latest.totalExpenses - prev.totalExpenses) / prev.totalExpenses) *
            100.0
        : null;

    // Build per-category history series across the sliced months.
    final catMeta = <String, CategoryExpenseItem>{};
    for (final record in sliced) {
      for (final item in record.items) {
        catMeta[item.categoryId] = item;
      }
    }

    final seriesList = <CategoryHistorySeries>[];
    for (final entry in catMeta.entries) {
      final id = entry.key;
      final meta = entry.value;
      final historyPoints = <CategoryHistoryPoint>[];
      double total = 0.0;

      for (final record in sliced) {
        final date = DateTime(record.year, record.month, 1);
        final match = record.items.where((i) => i.categoryId == id);
        final amount = match.isNotEmpty ? match.first.amount : 0.0;
        final checked = match.isNotEmpty && match.first.isChecked;
        total += amount;
        historyPoints.add(
          CategoryHistoryPoint(
            year: record.year,
            month: record.month,
            shortLabel: _shortFmt.format(date),
            fullLabel: _fullFmt.format(date),
            amount: amount,
            isChecked: checked,
          ),
        );
      }

      if (total <= 0) continue;

      final latestAmt = historyPoints.last.amount;
      final prevAmt = historyPoints.length >= 2
          ? historyPoints[historyPoints.length - 2].amount
          : 0.0;
      final deltaPct = prevAmt > 0
          ? ((latestAmt - prevAmt) / prevAmt) * 100.0
          : null;

      seriesList.add(
        CategoryHistorySeries(
          categoryId: id,
          label: meta.label,
          iconKey: meta.iconKey,
          colorValue: meta.colorValue,
          categoryType: meta.categoryType,
          points: historyPoints,
          total: total,
          average: total / historyPoints.length,
          latestAmount: latestAmt,
          deltaPercent: deltaPct,
        ),
      );
    }

    seriesList.sort((a, b) => b.total.compareTo(a.total));

    return InsightsSummary(
      points: points,
      avgIncome: avgIncome,
      avgExpenses: avgExpenses,
      avgSavings: avgSavings,
      latestNetSavingsRate: latest.netSavingsRate,
      latestAllocatedSavingsRate: latest.allocatedSavingsRate,
      avgNetSavingsRate: avgNetSavingsRate,
      netSavingsRateDelta: netSavingsRateDelta,
      expenseDeltaPercent: expenseDeltaPercent,
      categorySeries: seriesList,
    );
  }
}
