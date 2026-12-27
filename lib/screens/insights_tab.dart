import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/expense_models.dart';
import '../services/expense_storage_service.dart';
import '../services/insights_service.dart';
import '../widgets/fintech_ui.dart';
import '../widgets/insights_charts.dart';

/// Multi-month trends, true savings rate, and per-category history screen.
class InsightsTab extends StatefulWidget {
  const InsightsTab({
    super.key,
    required this.storageService,
    this.insightsService = const InsightsService(),
    this.settingsVersion = 0,
  });

  final ExpenseStorageService storageService;
  final InsightsService insightsService;
  final int settingsVersion;

  @override
  State<InsightsTab> createState() => InsightsTabState();
}

class InsightsTabState extends State<InsightsTab> {
  InsightsRange _range = InsightsRange.sixMonths;
  List<MonthlyExpenseRecord> _allRecords = const [];
  bool _hideSummary = false;
  bool _isLoading = true;
  int _loadRequestId = 0;

  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void didUpdateWidget(covariant InsightsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settingsVersion != widget.settingsVersion) {
      reload();
    }
  }

  /// Reloads saved monthly snapshots and privacy preference from local storage.
  Future<void> reload() async {
    final requestId = ++_loadRequestId;
    final records = await widget.storageService.loadAllMonthlyRecords();
    final hidden = await widget.storageService.loadHideSummary();
    if (!mounted || requestId != _loadRequestId) return;
    setState(() {
      _allRecords = records;
      _hideSummary = hidden;
      _isLoading = false;
    });
  }

  Future<void> _togglePrivacy() async {
    HapticFeedback.selectionClick();
    final next = !_hideSummary;
    setState(() => _hideSummary = next);
    await widget.storageService.saveHideSummary(next);
  }

  void _openCategoryHistory(CategoryHistorySeries series) {
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CategoryHistorySheet(
        series: series,
        hideAmounts: _hideSummary,
        currency: _currency,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final summary = widget.insightsService.compute(_allRecords, range: _range);

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 108),
      children: [
        // Range Selector
        FintechSegmentedControl<InsightsRange>(
          key: const Key('insights_range_selector'),
          selected: _range,
          items: [
            for (final range in InsightsRange.values)
              (value: range, label: range.label, icon: null),
          ],
          onChanged: (next) => setState(() => _range = next),
        ),
        const SizedBox(height: 14),

        if (summary.isEmpty)
          Card(
            key: const Key('insights_empty_state'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      Icons.insights_rounded,
                      size: 28,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'No saved months yet',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Enter your salary or expenses on the Expenses tab to start tracking savings rate and multi-month trends.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          )
        else ...[
          _buildSavingsRateHero(summary, theme, colorScheme),
          const SizedBox(height: 14),

          if (!summary.hasMultiMonthData) ...[
            Container(
              key: const Key('insights_single_month_hint'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colorScheme.secondaryContainer.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.auto_graph_rounded,
                    size: 18,
                    color: colorScheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '1 month saved so far. Save another month to unlock trend comparisons.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSecondaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],

          MonthlyTrendBarChart(
            points: summary.points,
            hideAmounts: _hideSummary,
          ),

          if (summary.categorySeries.isNotEmpty) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Category History',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${summary.points.length} ${summary.points.length == 1 ? 'mo' : 'mos'}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final series in summary.categorySeries) ...[
              _buildCategoryHistoryTile(series, theme, colorScheme),
              const SizedBox(height: 9),
            ],
          ],
        ],
      ],
    );
  }

  Widget _buildSavingsRateHero(
    InsightsSummary summary,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final isDark = theme.brightness == Brightness.dark;
    final latest = summary.latestPoint!;
    final netRatePct = summary.latestNetSavingsRate * 100.0;
    final allocRatePct = summary.latestAllocatedSavingsRate * 100.0;
    final isNegative = latest.totalIncome > 0 && summary.latestNetSavingsRate < 0;
    final cardColor = isNegative
        ? const Color(0xFF881337)
        : (isDark ? const Color(0xFF151921) : const Color(0xFF14181F));
    final deltaPts = summary.netSavingsRateDelta != null
        ? summary.netSavingsRateDelta! * 100.0
        : null;

    return AnimatedContainer(
      duration: AppTokens.medium,
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isNegative
              ? const Color(0xFFF43F5E).withValues(alpha: 0.45)
              : Colors.white.withValues(alpha: isDark ? 0.12 : 0.08),
          width: 0.9,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'NET SAVINGS RATE • ${latest.shortLabel.toUpperCase()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    fontSize: 10.5,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (deltaPts != null && !_hideSummary)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: (deltaPts >= 0
                            ? const Color(0xFF5EEAD4)
                            : const Color(0xFFF43F5E))
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${deltaPts >= 0 ? '+' : ''}${deltaPts.toStringAsFixed(0)} pts',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: deltaPts >= 0
                          ? const Color(0xFF5EEAD4)
                          : const Color(0xFFFDA4AF),
                      fontWeight: FontWeight.w700,
                      fontSize: 10.5,
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              IconButton(
                key: const Key('insights_privacy_btn'),
                tooltip: _hideSummary ? 'Show summary' : 'Hide summary',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                onPressed: _togglePrivacy,
                icon: Icon(
                  _hideSummary
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _hideSummary
                ? '••%'
                : (latest.totalIncome > 0
                    ? '${netRatePct.toStringAsFixed(1)}%'
                    : '—'),
            key: const Key('insights_net_savings_rate'),
            style: theme.textTheme.headlineLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _hideSummary
                ? 'Allocated to savings: ••%'
                : (latest.totalIncome > 0
                    ? 'Allocated to savings: ${allocRatePct.toStringAsFixed(1)}%  •  Avg: ${(summary.avgNetSavingsRate * 100).toStringAsFixed(1)}%'
                    : 'Add monthly income to calculate savings rate'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _AvgMetricChip(
                label: 'Avg Income',
                value: _hideSummary
                    ? '₹ ••••'
                    : _currency.format(summary.avgIncome),
              ),
              _AvgMetricChip(
                label: 'Avg Expenses',
                value: _hideSummary
                    ? '₹ ••••'
                    : _currency.format(summary.avgExpenses),
              ),
              _AvgMetricChip(
                label: 'Avg Saved',
                value: _hideSummary
                    ? '₹ ••••'
                    : _currency.format(summary.avgSavings),
                accent: const Color(0xFF5EEAD4),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryHistoryTile(
    CategoryHistorySeries series,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final accent = readableAccentColor(
      Color(series.colorValue),
      theme.brightness,
    );
    final delta = series.deltaPercent;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('history_tile_${series.categoryId}'),
        onTap: () => _openCategoryHistory(series),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Color(series.colorValue).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  resolveExpenseIcon(series.iconKey),
                  size: 19,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            series.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        if (series.isSavings) ...[
                          const SizedBox(width: 6),
                          const FintechPill(
                            label: 'Savings',
                            compact: true,
                            selected: true,
                            accentColor: Color(0xFF10B981),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _hideSummary
                          ? 'Avg ₹ •••• / mo'
                          : 'Avg ${_currency.format(series.average)} / mo',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _hideSummary
                        ? '₹ ••••'
                        : _currency.format(series.total),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (delta != null && !_hideSummary)
                    Text(
                      '${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(0)}% MoM',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: series.isSavings
                            ? (delta >= 0
                                ? const Color(0xFF10B981)
                                : colorScheme.onSurfaceVariant)
                            : (delta > 0
                                ? const Color(0xFFF43F5E)
                                : const Color(0xFF10B981)),
                        fontWeight: FontWeight.w700,
                        fontSize: 10.5,
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvgMetricChip extends StatelessWidget {
  const _AvgMetricChip({
    required this.label,
    required this.value,
    this.accent,
  });

  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: theme.textTheme.labelLarge?.copyWith(
              color: accent ?? Colors.white,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryHistorySheet extends StatelessWidget {
  const _CategoryHistorySheet({
    required this.series,
    required this.hideAmounts,
    required this.currency,
  });

  final CategoryHistorySeries series;
  final bool hideAmounts;
  final NumberFormat currency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return FintechBottomSheetFrame(
      title: series.label,
      subtitle:
          '${series.isSavings ? 'Savings' : 'Expense'} history across ${series.points.length} ${series.points.length == 1 ? 'month' : 'months'}',
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FintechPill(
                  label: hideAmounts
                      ? 'Total: ₹ ••••'
                      : 'Total: ${currency.format(series.total)}',
                  compact: true,
                  selected: true,
                ),
                FintechPill(
                  label: hideAmounts
                      ? 'Avg: ₹ ••••'
                      : 'Avg: ${currency.format(series.average)}/mo',
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 16),
            CategoryHistoryBars(series: series, hideAmounts: hideAmounts),
            const SizedBox(height: 10),
            Text(
              'Checkmarks indicate months where this category was marked paid.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
