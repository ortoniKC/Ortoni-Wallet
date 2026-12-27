import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/credit_card_models.dart';
import '../models/expense_models.dart';
import 'fintech_ui.dart';

/// Collapsible animated donut chart + legend visualizing category-wise monthly expenses.
class ExpenseBreakdownDonutChart extends StatefulWidget {
  const ExpenseBreakdownDonutChart({
    super.key,
    required this.record,
    this.hideAmounts = false,
  });

  final MonthlyExpenseRecord record;
  final bool hideAmounts;

  @override
  State<ExpenseBreakdownDonutChart> createState() =>
      _ExpenseBreakdownDonutChartState();
}

class _ExpenseBreakdownDonutChartState
    extends State<ExpenseBreakdownDonutChart> {
  bool? _userExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = widget.record.totalAllocated;
    final nonZeroItems =
        widget.record.items.where((item) => item.amount > 0).toList();
    final isExpanded = _userExpanded ?? (total > 0);

    return Card(
      key: const Key('expense_breakdown_chart'),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: const Key('toggle_spending_breakdown_btn'),
            onTap: () => setState(() => _userExpanded = !isExpanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                children: [
                  Icon(
                    Icons.donut_large_rounded,
                    size: 17,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Spending Breakdown',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        if (!isExpanded)
                          Text(
                            total > 0
                                ? '${nonZeroItems.length} funded categories • Tap to view chart'
                                : 'Tap any category below to populate chart',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 11.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (total > 0) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer
                            .withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: widget.hideAmounts
                          ? Text(
                              '₹ •••••',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          : AnimatedCurrencyText(
                              value: total,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: AppTokens.medium,
            curve: AppTokens.curve,
            child: !isExpanded
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: total <= 0
                        ? Container(
                            key: const ValueKey('empty_chart'),
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: 18,
                              horizontal: 14,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest
                                  .withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.pie_chart_outline_rounded,
                                  size: 26,
                                  color: colorScheme.onSurfaceVariant
                                      .withValues(alpha: 0.65),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Add amounts to categories below to visualize your monthly distribution.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Row(
                            key: const ValueKey('populated_chart'),
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 116,
                                height: 116,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    TweenAnimationBuilder<double>(
                                      tween:
                                          Tween<double>(begin: 0.0, end: 1.0),
                                      duration: AppTokens.chart,
                                      curve: Curves.easeOutCubic,
                                      builder: (context, progress, _) {
                                        return CustomPaint(
                                          size: const Size(116, 116),
                                          painter: _DonutChartPainter(
                                            items: nonZeroItems,
                                            total: total,
                                            progress: progress,
                                            trackColor: colorScheme
                                                .surfaceContainerHighest,
                                          ),
                                        );
                                      },
                                    ),
                                    Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'ALLOCATED',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                        const SizedBox(height: 1),
                                        if (widget.hideAmounts)
                                          Text(
                                            '₹ ••••',
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.8,
                                            ),
                                          )
                                        else
                                          AnimatedCurrencyText(
                                            value: total,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.3,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: nonZeroItems.map((item) {
                                    final pct = (item.amount / total) * 100;
                                    final color = item.color;
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 3.5,
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 8,
                                            height: 8,
                                            decoration: BoxDecoration(
                                              color: color,
                                              borderRadius:
                                                  BorderRadius.circular(2.5),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              item.label,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  color.withValues(alpha: 0.12),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '${pct.toStringAsFixed(0)}%',
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                color: color,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                            ],
                          ),
                  ),
          ),
          if (isExpanded && total > 0 && widget.record.totalSavings > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  FintechPill(
                    label: widget.hideAmounts
                        ? 'Expenses: ₹ ••••'
                        : 'Expenses: ${((widget.record.totalExpenses / total) * 100).toStringAsFixed(0)}%',
                    compact: true,
                    accentColor: const Color(0xFFF43F5E),
                    selected: true,
                  ),
                  FintechPill(
                    label: widget.hideAmounts
                        ? 'Savings: ₹ ••••'
                        : 'Savings: ${((widget.record.totalSavings / total) * 100).toStringAsFixed(0)}%',
                    compact: true,
                    accentColor: const Color(0xFF10B981),
                    selected: true,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  _DonutChartPainter({
    required this.items,
    required this.total,
    required this.progress,
    required this.trackColor,
  });

  final List<CategoryExpenseItem> items;
  final double total;
  final double progress;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 18.0;
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (total <= 0 || items.isEmpty || progress <= 0) return;

    double startAngle = -math.pi / 2;
    final gapAngle = items.length > 1 ? 0.05 : 0.0;

    for (final item in items) {
      final sweep = (item.amount / total) * 2 * math.pi * progress;
      final drawSweep = math.max(0.0, sweep - gapAngle * progress);
      final paint = Paint()
        ..color = item.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        rect,
        startAngle + (gapAngle * progress) / 2,
        drawSweep,
        false,
        paint,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.total != total ||
        oldDelegate.items != items ||
        oldDelegate.progress != progress;
  }
}

/// Animated bar comparison chart across all enabled credit cards.
class RewardComparisonBarChart extends StatelessWidget {
  const RewardComparisonBarChart({
    super.key,
    required this.recommendation,
  });

  final RewardRecommendation recommendation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final estimates = recommendation.estimates;
    final maxReward = estimates.fold(
      0.0,
      (maxVal, e) => math.max(maxVal, e.rewardValueInr),
    );

    return Card(
      key: const Key('reward_comparison_chart'),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Icon(
                    Icons.bar_chart_rounded,
                    size: 17,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Reward Value Comparison',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
            for (var i = 0; i < estimates.length; i++) ...[
              _RewardBarRow(
                label: estimates[i].card.shortName,
                valueInr: estimates[i].rewardValueInr,
                ratePercent: estimates[i].effectiveRatePercent,
                maxValue: maxReward,
                barColor: estimates[i].card.accentColor,
                trackColor: colorScheme.surfaceContainerHighest,
                isWinner:
                    recommendation.recommendedCard?.id == estimates[i].card.id,
              ),
              if (i < estimates.length - 1) const SizedBox(height: 14),
            ],
          ],
        ),
      ),
    );
  }
}

class _RewardBarRow extends StatelessWidget {
  const _RewardBarRow({
    required this.label,
    required this.valueInr,
    required this.ratePercent,
    required this.maxValue,
    required this.barColor,
    required this.trackColor,
    required this.isWinner,
  });

  final String label;
  final double valueInr;
  final double ratePercent;
  final double maxValue;
  final Color barColor;
  final Color trackColor;
  final bool isWinner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final readableColor = readableAccentColor(barColor, theme.brightness);
    final targetRatio =
        maxValue > 0 ? (valueInr / maxValue).clamp(0.0, 1.0) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: isWinner ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (isWinner) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.emoji_events_rounded,
                      size: 16,
                      color: readableColor,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedCurrencyText(
                      value: valueInr,
                      decimalDigits: 2,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isWinner
                            ? readableColor
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      '  •  ${ratePercent.toStringAsFixed(2)}%',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isWinner
                            ? readableColor
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: SizedBox(
            height: 7,
            child: Stack(
              children: [
                Container(color: trackColor.withValues(alpha: 0.65)),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: targetRatio),
                  duration: AppTokens.chart,
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedRatio, _) {
                    return FractionallySizedBox(
                      widthFactor: animatedRatio,
                      child: Container(
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
