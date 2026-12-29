import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/expense_models.dart';
import '../models/goal_models.dart';
import '../services/android_bridge_service.dart';
import '../services/expense_storage_service.dart';
import '../services/insights_service.dart';
import '../utils/amount_expression.dart';
import '../widgets/fintech_ui.dart';
import '../widgets/insights_charts.dart';

/// Multi-month trends, true savings rate, category history, and savings goals.
class InsightsTab extends StatefulWidget {
  const InsightsTab({
    super.key,
    required this.storageService,
    this.androidBridgeService,
    this.referenceDate,
    this.insightsService = const InsightsService(),
    this.goalCalculator = const GoalProgressCalculator(),
    this.settingsVersion = 0,
  });

  final ExpenseStorageService storageService;
  final AndroidBridgeService? androidBridgeService;
  final DateTime? referenceDate;
  final InsightsService insightsService;
  final GoalProgressCalculator goalCalculator;
  final int settingsVersion;

  @override
  State<InsightsTab> createState() => InsightsTabState();
}

class InsightsTabState extends State<InsightsTab> {
  int _mode = 0; // 0 = Trends, 1 = Goals
  InsightsRange _range = InsightsRange.sixMonths;
  List<MonthlyExpenseRecord> _allRecords = const [];
  List<CategoryConfig> _template = const [];
  List<SavingsGoal> _goals = const [];
  bool _hideSummary = false;
  bool _isLoading = true;
  int _loadRequestId = 0;

  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final DateFormat _etaFormat = DateFormat('MMM yyyy');

  AndroidBridgeService get _bridge =>
      widget.androidBridgeService ?? MethodChannelAndroidBridgeService.instance;

  void _syncWidgetInBackground() {
    unawaited(
      syncWidgetFromStorage(
        widget.storageService,
        _bridge,
        now: widget.referenceDate,
      ),
    );
  }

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

  /// Reloads saved monthly snapshots, template, goals, and privacy preference.
  Future<void> reload() async {
    final requestId = ++_loadRequestId;
    final records = await widget.storageService.loadAllMonthlyRecords();
    final template = await widget.storageService.loadExpenseTemplate();
    final goals = await widget.storageService.loadSavingsGoals();
    final hidden = await widget.storageService.loadHideSummary();
    if (!mounted || requestId != _loadRequestId) return;
    setState(() {
      _allRecords = records;
      _template = template;
      _goals = goals;
      _hideSummary = hidden;
      _isLoading = false;
    });
  }

  Future<void> _togglePrivacy() async {
    HapticFeedback.selectionClick();
    final next = !_hideSummary;
    setState(() => _hideSummary = next);
    await widget.storageService.saveHideSummary(next);
    _syncWidgetInBackground();
  }

  Future<void> _saveGoals(List<SavingsGoal> next) async {
    setState(() => _goals = next);
    await widget.storageService.saveSavingsGoals(next);
    _syncWidgetInBackground();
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

  Future<void> _openGoalEditor({
    SavingsGoal? existing,
    bool emergencyPreset = false,
  }) async {
    HapticFeedback.lightImpact();
    final summary = widget.insightsService.compute(
      _allRecords,
      range: InsightsRange.sixMonths,
    );
    final presetTarget = summary.avgExpenses > 0
        ? (summary.avgExpenses * 6).roundToDouble()
        : 100000.0;

    final saved = await showModalBottomSheet<SavingsGoal>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _GoalEditorSheet(
        existing: existing,
        emergencyPreset: emergencyPreset,
        presetTargetAmount: presetTarget,
        savingsCategories: _template.where((c) => c.isSavings).toList(),
        currency: _currency,
      ),
    );
    if (!mounted || saved == null) return;

    final next = List<SavingsGoal>.from(_goals);
    final idx = next.indexWhere((g) => g.id == saved.id);
    if (idx >= 0) {
      next[idx] = saved;
    } else {
      next.add(saved);
    }
    await _saveGoals(next);
  }

  Future<void> _openGoalAdjustment(SavingsGoal goal) async {
    HapticFeedback.lightImpact();
    final updated = await showModalBottomSheet<SavingsGoal>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _GoalAdjustmentSheet(
        goal: goal,
        hideAmounts: _hideSummary,
        currency: _currency,
      ),
    );
    if (!mounted || updated == null) return;
    final next = _goals.map((g) => g.id == updated.id ? updated : g).toList();
    await _saveGoals(next);
  }

  void _deleteGoalWithUndo(SavingsGoal goal) {
    final previous = List<SavingsGoal>.from(_goals);
    final next = _goals.where((g) => g.id != goal.id).toList();
    _saveGoals(next);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 4),
          content: Text('Deleted "${goal.name}".'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              _saveGoals(previous);
            },
          ),
        ),
      );
  }

  String _resolveLinkLabel(GoalLink link) {
    final catMatch = _template.where((c) => c.id == link.categoryId);
    if (catMatch.isEmpty) {
      return link.subcategoryId ?? link.categoryId;
    }
    final cat = catMatch.first;
    if (link.subcategoryId == null) return cat.label;
    final subMatch = cat.subcategories.where((s) => s.id == link.subcategoryId);
    if (subMatch.isEmpty) return '${cat.label} • ${link.subcategoryId}';
    return '${cat.label} • ${subMatch.first.label}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 108),
      children: [
        // Top Mode Switcher: Trends | Goals
        FintechSegmentedControl<int>(
          key: const Key('insights_mode_selector'),
          selected: _mode,
          items: const [
            (
              value: 0,
              label: 'Trends',
              icon: Icons.insights_rounded,
            ),
            (
              value: 1,
              label: 'Goals',
              icon: Icons.flag_rounded,
            ),
          ],
          onChanged: (next) => setState(() => _mode = next),
        ),
        const SizedBox(height: 12),

        if (_mode == 0)
          ..._buildTrendsChildren(theme, colorScheme)
        else
          ..._buildGoalsChildren(theme, colorScheme),
      ],
    );
  }

  List<Widget> _buildTrendsChildren(
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final summary = widget.insightsService.compute(_allRecords, range: _range);

    return [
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
    ];
  }

  List<Widget> _buildGoalsChildren(
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final snapshots = _goals
        .map(
          (g) => widget.goalCalculator.compute(
            goal: g,
            allRecords: _allRecords,
          ),
        )
        .toList();
    final hasEmergency = _goals.any((g) => g.isEmergencyFund);

    if (snapshots.isEmpty) {
      return [
        Card(
          key: const Key('goals_empty_state'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.flag_rounded,
                      size: 28,
                      color: Color(0xFF10B981),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Track your savings goals',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Link savings categories or add manual top-ups. Marking a savings row paid updates your goal automatically without double-counting.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  key: const Key('create_emergency_fund_btn'),
                  onPressed: () => _openGoalEditor(emergencyPreset: true),
                  icon: const Icon(Icons.shield_rounded, size: 18),
                  label: const Text('Start Emergency Fund'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  key: const Key('create_goal_btn'),
                  onPressed: () => _openGoalEditor(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Create Custom Goal'),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    final totalCurrent = snapshots.fold(0.0, (s, e) => s + e.currentBalance);
    final totalTarget = snapshots.fold(0.0, (s, e) => s + e.goal.targetAmount);
    final overallRatio =
        totalTarget > 0 ? (totalCurrent / totalTarget).clamp(0.0, 1.0) : 0.0;

    return [
      _buildGoalsHero(
        totalCurrent: totalCurrent,
        totalTarget: totalTarget,
        overallRatio: overallRatio,
        goalCount: snapshots.length,
        theme: theme,
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            key: const Key('create_goal_btn'),
            onPressed: () => _openGoalEditor(),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('New Goal'),
          ),
          if (!hasEmergency)
            OutlinedButton.icon(
              key: const Key('create_emergency_fund_btn'),
              onPressed: () => _openGoalEditor(emergencyPreset: true),
              icon: const Icon(Icons.shield_rounded, size: 17),
              label: const Text('Emergency Fund'),
            ),
        ],
      ),
      const SizedBox(height: 14),
      for (final snap in snapshots) ...[
        _buildGoalCard(snap, theme, colorScheme),
        const SizedBox(height: 10),
      ],
    ];
  }

  Widget _buildGoalsHero({
    required double totalCurrent,
    required double totalTarget,
    required double overallRatio,
    required int goalCount,
    required ThemeData theme,
  }) {
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF151921) : const Color(0xFF14181F),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.12 : 0.08),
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
                  'GOALS FUNDED • $goalCount ${goalCount == 1 ? 'GOAL' : 'GOALS'}',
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
              IconButton(
                key: const Key('insights_goals_privacy_btn'),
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
            _hideSummary ? '₹ •••••' : _currency.format(totalCurrent),
            key: const Key('goals_total_saved'),
            style: theme.textTheme.headlineLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.0,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _hideSummary
                ? 'of ₹ ••••• target'
                : 'of ${_currency.format(totalTarget)} target • ${(overallRatio * 100).toStringAsFixed(0)}%',
            style: theme.textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.72),
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: overallRatio,
              minHeight: 5,
              backgroundColor: Colors.white.withValues(alpha: 0.14),
              color: const Color(0xFF5EEAD4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalCard(
    GoalProgressSnapshot snap,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final goal = snap.goal;
    final accent = readableAccentColor(goal.color, theme.brightness);
    final pct = (snap.progressRatio * 100).toStringAsFixed(0);

    return Card(
      key: Key('goal_card_${goal.id}'),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: goal.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(goal.icon, size: 20, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            goal.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          if (goal.isEmergencyFund)
                            const FintechPill(
                              label: 'Emergency',
                              compact: true,
                              selected: true,
                              accentColor: Color(0xFF10B981),
                            ),
                          if (snap.isCompleted)
                            const FintechPill(
                              label: 'Funded',
                              compact: true,
                              selected: true,
                              accentColor: Color(0xFF0EA5E9),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _hideSummary
                            ? '₹ •••• / ₹ ••••'
                            : '${_currency.format(snap.currentBalance)} / ${_currency.format(goal.targetAmount)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _hideSummary ? '••%' : '$pct%',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: snap.progressRatio,
                minHeight: 6,
                backgroundColor: colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.65),
                color: goal.color,
              ),
            ),
            if (!_hideSummary &&
                (snap.trailingMonthlyPace > 0 ||
                    snap.estimatedCompletion != null ||
                    snap.isCompleted)) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  if (snap.trailingMonthlyPace > 0)
                    Text(
                      'Pace: ${_currency.format(snap.trailingMonthlyPace)}/mo',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (snap.estimatedCompletion != null)
                    Text(
                      'Est. ${_etaFormat.format(snap.estimatedCompletion!)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else if (snap.isCompleted)
                    Text(
                      'Target reached',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: const Color(0xFF10B981),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                ],
              ),
            ],
            if (goal.links.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final link in goal.links)
                    FintechPill(
                      label: _resolveLinkLabel(link),
                      compact: true,
                    ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonalIcon(
                  key: Key('goal_adjust_${goal.id}'),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => _openGoalAdjustment(goal),
                  icon: const Icon(Icons.swap_vert_rounded, size: 17),
                  label: const Text('Top-up / Withdraw'),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: Key('goal_edit_${goal.id}'),
                      tooltip: 'Edit goal',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _openGoalEditor(existing: goal),
                      icon: const Icon(Icons.edit_outlined, size: 19),
                    ),
                    IconButton(
                      key: Key('goal_delete_${goal.id}'),
                      tooltip: 'Delete goal',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _deleteGoalWithUndo(goal),
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 19,
                        color: colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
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

class _GoalEditorSheet extends StatefulWidget {
  const _GoalEditorSheet({
    this.existing,
    this.emergencyPreset = false,
    required this.presetTargetAmount,
    required this.savingsCategories,
    required this.currency,
  });

  final SavingsGoal? existing;
  final bool emergencyPreset;
  final double presetTargetAmount;
  final List<CategoryConfig> savingsCategories;
  final NumberFormat currency;

  @override
  State<_GoalEditorSheet> createState() => _GoalEditorSheetState();
}

class _GoalEditorSheetState extends State<_GoalEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _targetCtrl;
  late String _iconKey;
  late int _colorValue;
  late bool _isEmergencyFund;
  late Set<GoalLink> _links;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _nameCtrl = TextEditingController(text: e.name);
      _targetCtrl = TextEditingController(
        text: formatEditableAmount(e.targetAmount),
      );
      _iconKey = e.iconKey;
      _colorValue = e.colorValue;
      _isEmergencyFund = e.isEmergencyFund;
      _links = Set<GoalLink>.from(e.links);
    } else if (widget.emergencyPreset) {
      _nameCtrl = TextEditingController(text: 'Emergency Fund');
      _targetCtrl = TextEditingController(
        text: formatEditableAmount(widget.presetTargetAmount),
      );
      _iconKey = 'savings';
      _colorValue = 0xFF10B981;
      _isEmergencyFund = true;
      _links = {};
    } else {
      _nameCtrl = TextEditingController();
      _targetCtrl = TextEditingController();
      _iconKey = 'savings';
      _colorValue = 0xFF10B981;
      _isEmergencyFund = false;
      _links = {};
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  void _toggleLink(GoalLink link) {
    setState(() {
      if (_links.contains(link)) {
        _links.remove(link);
      } else {
        if (link.subcategoryId == null) {
          // Linking a full category supersedes individual subcategory links.
          _links.removeWhere(
            (l) => l.categoryId == link.categoryId && l.subcategoryId != null,
          );
        } else {
          _links.removeWhere(
            (l) => l.categoryId == link.categoryId && l.subcategoryId == null,
          );
        }
        _links.add(link);
      }
    });
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a goal name.');
      return;
    }
    if (hasInvalidAmountToken(_targetCtrl.text)) {
      setState(() => _error = 'Check the target amount expression.');
      return;
    }
    final target = evaluateAmountExpression(_targetCtrl.text);
    if (target <= 0) {
      setState(() => _error = 'Target amount must be greater than ₹0.');
      return;
    }

    final existing = widget.existing;
    final sanitized = name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final id = existing?.id ??
        '${sanitized.isEmpty ? 'goal' : sanitized}_${DateTime.now().millisecondsSinceEpoch}';

    Navigator.of(context).pop(
      SavingsGoal(
        id: id,
        name: name,
        targetAmount: target,
        iconKey: _iconKey,
        colorValue: _colorValue,
        isEmergencyFund: _isEmergencyFund,
        links: _links.toList(),
        adjustments: existing?.adjustments ?? const [],
        createdAt: existing?.createdAt ?? DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasExpr = hasAmountOperator(_targetCtrl.text);
    final invalidExpr = hasInvalidAmountToken(_targetCtrl.text);

    return FintechBottomSheetFrame(
      title: widget.existing != null
          ? 'Edit Goal'
          : (widget.emergencyPreset ? 'Emergency Fund' : 'New Savings Goal'),
      subtitle: widget.emergencyPreset && widget.existing == null
          ? 'Pre-filled with 6× your average monthly expenses'
          : 'Auto-tracks linked paid savings categories',
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('goal_name_input'),
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Goal Name',
                hintText: 'e.g. Emergency Fund, Vacation',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('goal_target_input'),
              controller: _targetCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.+\-]')),
              ],
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(
                labelText: 'Target Amount',
                prefixText: '₹ ',
                hintText: '100000',
                suffixText: hasExpr
                    ? '= ${widget.currency.format(evaluateAmountExpression(_targetCtrl.text))}'
                    : null,
                suffixStyle: TextStyle(
                  color: invalidExpr
                      ? colorScheme.error
                      : colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Mark as Emergency Fund',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              value: _isEmergencyFund,
              onChanged: (v) => setState(() => _isEmergencyFund = v),
            ),
            if (widget.savingsCategories.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Auto-link Savings Categories',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Paid monthly amounts feed this goal automatically.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in widget.savingsCategories) ...[
                    FintechPill(
                      key: Key('goal_link_${cat.id}'),
                      label: cat.label,
                      compact: true,
                      selected: _links.contains(GoalLink(categoryId: cat.id)),
                      accentColor: Color(_colorValue),
                      onTap: () => _toggleLink(GoalLink(categoryId: cat.id)),
                    ),
                    for (final sub in cat.subcategories)
                      FintechPill(
                        key: Key('goal_link_${cat.id}_${sub.id}'),
                        label: '${cat.label}: ${sub.label}',
                        compact: true,
                        selected: _links.contains(
                          GoalLink(categoryId: cat.id, subcategoryId: sub.id),
                        ),
                        accentColor: Color(_colorValue),
                        onTap: () => _toggleLink(
                          GoalLink(categoryId: cat.id, subcategoryId: sub.id),
                        ),
                      ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Color',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: expenseColorPalette.map((colorVal) {
                final selected = colorVal == _colorValue;
                return GestureDetector(
                  onTap: () => setState(() => _colorValue = colorVal),
                  child: AnimatedContainer(
                    duration: AppTokens.fast,
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Color(colorVal),
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(
                              color: colorScheme.onSurface,
                              width: 2.5,
                            )
                          : null,
                    ),
                  ),
                );
              }).toList(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('goal_save_btn'),
              onPressed: _save,
              child: Text(widget.existing != null ? 'Save Goal' : 'Create Goal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalAdjustmentSheet extends StatefulWidget {
  const _GoalAdjustmentSheet({
    required this.goal,
    required this.hideAmounts,
    required this.currency,
  });

  final SavingsGoal goal;
  final bool hideAmounts;
  final NumberFormat currency;

  @override
  State<_GoalAdjustmentSheet> createState() => _GoalAdjustmentSheetState();
}

class _GoalAdjustmentSheetState extends State<_GoalAdjustmentSheet> {
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();
  int _type = 0; // 0 = Top-up, 1 = Withdraw
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _apply() {
    if (hasInvalidAmountToken(_amountCtrl.text)) {
      setState(() => _error = 'Check the amount expression.');
      return;
    }
    final amount = evaluateAmountExpression(_amountCtrl.text);
    if (amount <= 0) {
      setState(() => _error = 'Enter an amount greater than ₹0.');
      return;
    }
    final signed = _type == 0 ? amount : -amount;
    final now = DateTime.now();
    final updated = widget.goal.copyWith(
      adjustments: [
        ...widget.goal.adjustments,
        GoalAdjustment(
          id: 'adj_${now.microsecondsSinceEpoch}',
          amount: signed,
          date: now,
          note: _noteCtrl.text.trim(),
        ),
      ],
    );
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasExpr = hasAmountOperator(_amountCtrl.text);
    final invalidExpr = hasInvalidAmountToken(_amountCtrl.text);

    return FintechBottomSheetFrame(
      title: widget.goal.name,
      subtitle: 'Record a manual top-up or withdrawal',
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FintechSegmentedControl<int>(
              key: const Key('goal_adj_type_selector'),
              selected: _type,
              items: const [
                (
                  value: 0,
                  label: 'Top-up',
                  icon: Icons.add_circle_outline_rounded,
                ),
                (
                  value: 1,
                  label: 'Withdraw',
                  icon: Icons.remove_circle_outline_rounded,
                ),
              ],
              onChanged: (v) => setState(() => _type = v),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('goal_adj_amount_input'),
              controller: _amountCtrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.+\-]')),
              ],
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixText: '₹ ',
                hintText: '5000',
                suffixText: hasExpr
                    ? '= ${widget.currency.format(evaluateAmountExpression(_amountCtrl.text))}'
                    : null,
                suffixStyle: TextStyle(
                  color: invalidExpr
                      ? colorScheme.error
                      : colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('goal_adj_note_input'),
              controller: _noteCtrl,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                hintText: 'e.g. Bonus deposit',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('goal_adj_save_btn'),
              onPressed: _apply,
              child: Text(_type == 0 ? 'Add Top-up' : 'Record Withdrawal'),
            ),
            if (widget.goal.adjustments.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'Recent Adjustments',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              for (final adj in widget.goal.adjustments.reversed.take(5))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          adj.note.isNotEmpty
                              ? '${adj.note} • ${DateFormat('d MMM').format(adj.date)}'
                              : DateFormat('d MMM yyyy').format(adj.date),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      Text(
                        widget.hideAmounts
                            ? '₹ ••••'
                            : '${adj.amount >= 0 ? '+' : '-'}${widget.currency.format(adj.amount.abs())}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: adj.amount >= 0
                              ? const Color(0xFF10B981)
                              : const Color(0xFFF43F5E),
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
