import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../services/insights_service.dart';
import 'fintech_ui.dart';

/// Editorial grouped bar chart comparing monthly Income, Expenses, and Savings.
class MonthlyTrendBarChart extends StatelessWidget {
  const MonthlyTrendBarChart({
    super.key,
    required this.points,
    this.hideAmounts = false,
  });

  final List<MonthlyInsightPoint> points;
  final bool hideAmounts;

  static const Color incomeColor = Color(0xFF0E7490);
  static const Color expenseColor = Color(0xFFF43F5E);
  static const Color savingsColor = Color(0xFF10B981);

  static final NumberFormat _compactCurrency = NumberFormat.compactCurrency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final maxValue = points.fold<double>(
      0.0,
      (best, p) => math.max(
        best,
        math.max(p.totalIncome, math.max(p.totalExpenses, p.totalSavings)),
      ),
    );
    final safeMax = maxValue > 0 ? maxValue : 1.0;

    return Card(
      key: const Key('monthly_trend_chart'),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.bar_chart_rounded,
                  size: 17,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Income vs Expenses vs Savings',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _LegendDot(color: incomeColor, label: 'Income'),
                _LegendDot(color: expenseColor, label: 'Expenses'),
                _LegendDot(color: savingsColor, label: 'Savings'),
              ],
            ),
            const SizedBox(height: 16),
            if (hideAmounts)
              Container(
                key: const Key('hidden_trend_chart'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.visibility_off_outlined,
                      size: 24,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Trend amounts are hidden while Privacy Mode is on.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  height: 176,
                  width: math.max(
                    points.length * 64.0,
                    MediaQuery.sizeOf(context).width - 68,
                  ),
                  child: CustomPaint(
                    painter: _TrendBarsPainter(
                      points: points,
                      maxValue: safeMax,
                      gridColor: colorScheme.outlineVariant
                          .withValues(alpha: isDark ? 0.35 : 0.55),
                      labelColor: colorScheme.onSurfaceVariant,
                      topAxisLabel: _compactCurrency.format(maxValue),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2.5),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }
}

class _TrendBarsPainter extends CustomPainter {
  _TrendBarsPainter({
    required this.points,
    required this.maxValue,
    required this.gridColor,
    required this.labelColor,
    required this.topAxisLabel,
  });

  final List<MonthlyInsightPoint> points;
  final double maxValue;
  final Color gridColor;
  final Color labelColor;
  final String topAxisLabel;

  @override
  void paint(Canvas canvas, Size size) {
    const topPadding = 16.0;
    const bottomPadding = 26.0;
    final chartHeight = size.height - topPadding - bottomPadding;

    // Subtle horizontal gridlines (0%, 50%, 100%)
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.8;
    for (final frac in const [0.0, 0.5, 1.0]) {
      final y = topPadding + chartHeight * (1 - frac);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Top axis label
    if (topAxisLabel.isNotEmpty) {
      final tp = TextPainter(
        text: TextSpan(
          text: topAxisLabel,
          style: TextStyle(
            color: labelColor,
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(0, math.max(0, topPadding - tp.height - 2)));
    }

    if (points.isEmpty) return;

    final groupWidth = size.width / points.length;
    const barGap = 3.0;
    final barWidth = math.min(12.0, math.max(4.0, (groupWidth - 22) / 3));
    final totalGroupBarsWidth = barWidth * 3 + barGap * 2;

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final groupStart =
          i * groupWidth + (groupWidth - totalGroupBarsWidth) / 2;

      void drawBar(int slot, double value, Color color) {
        final ratio = (value / maxValue).clamp(0.0, 1.0);
        final h = math.max(value > 0 ? 3.0 : 0.0, chartHeight * ratio);
        if (h <= 0) return;
        final left = groupStart + slot * (barWidth + barGap);
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(left, topPadding + chartHeight - h, barWidth, h),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        );
        canvas.drawRRect(rect, Paint()..color = color);
      }

      drawBar(0, p.totalIncome, MonthlyTrendBarChart.incomeColor);
      drawBar(1, p.totalExpenses, MonthlyTrendBarChart.expenseColor);
      drawBar(2, p.totalSavings, MonthlyTrendBarChart.savingsColor);

      // Month label
      final labelPainter = TextPainter(
        text: TextSpan(
          text: p.shortLabel,
          style: TextStyle(
            color: labelColor,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: groupWidth);
      labelPainter.paint(
        canvas,
        Offset(
          i * groupWidth + (groupWidth - labelPainter.width) / 2,
          topPadding + chartHeight + 8,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrendBarsPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.maxValue != maxValue ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.labelColor != labelColor;
  }
}

/// Compact horizontal/vertical bar strip showing a single category's month-by-month amounts.
class CategoryHistoryBars extends StatelessWidget {
  const CategoryHistoryBars({
    super.key,
    required this.series,
    this.hideAmounts = false,
  });

  final CategoryHistorySeries series;
  final bool hideAmounts;

  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final barColor = readableAccentColor(
      Color(series.colorValue),
      theme.brightness,
    );
    final maxAmount = series.points.fold<double>(
      0.0,
      (best, p) => math.max(best, p.amount),
    );
    final safeMax = maxAmount > 0 ? maxAmount : 1.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final point in series.points.reversed) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 72,
                  child: Text(
                    point.fullLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: SizedBox(
                      height: 8,
                      child: Stack(
                        children: [
                          Container(
                            color: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.65),
                          ),
                          if (!hideAmounts && point.amount > 0)
                            FractionallySizedBox(
                              widthFactor:
                                  (point.amount / safeMax).clamp(0.0, 1.0),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: barColor,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  hideAmounts ? '₹ ••••' : _currency.format(point.amount),
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  point.isChecked
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 16,
                  color: point.isChecked
                      ? barColor
                      : colorScheme.outlineVariant,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
