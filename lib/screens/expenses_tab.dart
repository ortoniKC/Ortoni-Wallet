import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/expense_models.dart';
import '../services/expense_storage_service.dart';
import '../utils/amount_expression.dart';
import '../widgets/expense_charts.dart';
import '../widgets/fintech_ui.dart';

class ExpensesTab extends StatefulWidget {
  const ExpensesTab({
    super.key,
    required this.storageService,
    this.initialDate,
    this.settingsVersion = 0,
  });

  final ExpenseStorageService storageService;
  final DateTime? initialDate;
  final int settingsVersion;

  @override
  State<ExpensesTab> createState() => _ExpensesTabState();
}

class _ExpensesTabState extends State<ExpensesTab> {
  late int _selectedYear;
  late int _selectedMonth;
  late MonthlyExpenseRecord _record;
  DateTime? _carriedFromDate;
  bool _isLoading = true;

  final TextEditingController _salaryController = TextEditingController();
  final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    final now = widget.initialDate ?? DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _record = MonthlyExpenseRecord(year: _selectedYear, month: _selectedMonth);
    _loadSelectedMonth();
  }

  @override
  void didUpdateWidget(covariant ExpensesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settingsVersion != widget.settingsVersion) {
      _loadSelectedMonth();
    }
  }

  @override
  void dispose() {
    _salaryController.dispose();
    super.dispose();
  }

  Future<void> _loadSelectedMonth() async {
    setState(() => _isLoading = true);
    final result = await widget.storageService.loadMonthWithCarryForward(
      _selectedYear,
      _selectedMonth,
    );
    if (!mounted) return;
    _salaryController.text = result.record.salary > 0
        ? result.record.salary.toStringAsFixed(0)
        : '';
    setState(() {
      _record = result.record;
      _carriedFromDate = result.carriedFromDate;
      _isLoading = false;
    });
  }

  Future<void> _saveRecord(MonthlyExpenseRecord updated) async {
    setState(() {
      _record = updated;
      _carriedFromDate = null;
    });
    await widget.storageService.saveMonthRecord(updated);
  }

  void _changeMonth(int delta) {
    HapticFeedback.selectionClick();
    final next = DateTime(_selectedYear, _selectedMonth + delta, 1);
    _selectedYear = next.year;
    _selectedMonth = next.month;
    _loadSelectedMonth();
  }

  void _jumpToCurrentMonth() {
    HapticFeedback.lightImpact();
    final now = widget.initialDate ?? DateTime.now();
    if (_selectedYear == now.year && _selectedMonth == now.month) return;
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _loadSelectedMonth();
  }

  bool get _isCurrentMonth {
    final now = widget.initialDate ?? DateTime.now();
    return _selectedYear == now.year && _selectedMonth == now.month;
  }

  Future<void> _openMonthYearPicker() async {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.lightImpact();
    final result = await showModalBottomSheet<(int, int)>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _MonthYearPickerSheet(
        initialYear: _selectedYear,
        initialMonth: _selectedMonth,
      ),
    );

    if (result != null) {
      _selectedYear = result.$1;
      _selectedMonth = result.$2;
      await _loadSelectedMonth();
    }
  }

  Future<void> _openCategorySheet(CategoryExpenseItem item) async {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.lightImpact();
    final result = await showModalBottomSheet<({double amount, Map<String, double> subAmounts})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CategoryAmountSheet(
        item: item,
        currencyFormat: _currencyFormat,
      ),
    );

    if (!mounted || result == null) return;
    await _saveRecord(
      _record.updateItem(
        item.copyWith(
          amount: result.amount,
          subAmounts: result.amount <= 0 ? const {} : result.subAmounts,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final monthLabel = DateFormat('MMMM yyyy').format(
      DateTime(_selectedYear, _selectedMonth, 1),
    );

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          // Sleek Month & Year Pill Bar
          Container(
            decoration: BoxDecoration(
              color: theme.cardTheme.color,
              borderRadius: BorderRadius.circular(AppTokens.cardRadius),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.4),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: () => _changeMonth(-1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _openMonthYearPicker,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 16,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            monthLabel,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (!_isCurrentMonth)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: FintechPill(
                      label: 'Today',
                      compact: true,
                      selected: true,
                      onTap: _jumpToCurrentMonth,
                    ),
                  ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: () => _changeMonth(1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          AnimatedSwitcher(
            duration: AppTokens.medium,
            switchInCurve: Curves.easeOutCubic,
            child: _isLoading
                ? const Padding(
                    key: ValueKey('loading'),
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                : Column(
                    key: ValueKey(_record.monthKey),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_carriedFromDate != null) ...[
                        Container(
                          key: const Key('carry_forward_banner'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer
                                .withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.autorenew_rounded,
                                size: 18,
                                color: colorScheme.onSecondaryContainer,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Carried forward from ${DateFormat('MMMM yyyy').format(_carriedFromDate!)}. Tap any row to edit.',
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

                      // Animated Hero Budget Overview Card
                      _buildHeroBudgetCard(theme, colorScheme),
                      const SizedBox(height: 14),

                      // Animated Category Breakdown Donut Chart
                      ExpenseBreakdownDonutChart(record: _record),
                      const SizedBox(height: 18),

                      // Checklist Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Monthly Checklist',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          FintechPill(
                            label:
                                '${_record.checkedCount} / ${_record.items.length} done',
                            compact: true,
                            selected: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Clean Checklist Cards
                      for (final item in _record.items) ...[
                        _buildCategoryChecklistCard(item, theme, colorScheme),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBudgetCard(ThemeData theme, ColorScheme colorScheme) {
    final remaining = _record.remainingBalance;
    final isOverBudget = remaining < 0;

    return AnimatedContainer(
      duration: AppTokens.medium,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          colors: isOverBudget
              ? [const Color(0xFFBE123C), const Color(0xFF9F1239)]
              : [const Color(0xFF0A2E2A), const Color(0xFF0E3B36)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: (isOverBudget
                    ? const Color(0xFFBE123C)
                    : const Color(0xFF0E3B36))
                .withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isOverBudget ? 'OVER BUDGET BY' : 'REMAINING BALANCE',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${(_record.utilizationRatio * 100).toStringAsFixed(0)}% used',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AnimatedCurrencyText(
            value: remaining.abs(),
            style: theme.textTheme.headlineMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 16),

          // Inline Salary Input Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.22),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_rounded,
                  size: 18,
                  color: Colors.white.withValues(alpha: 0.9),
                ),
                const SizedBox(width: 10),
                Text(
                  'Monthly Salary',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('salary_input'),
                    controller: _salaryController,
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                    cursorColor: Colors.white,
                    keyboardType: TextInputType.text,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[\d.+\-]')),
                    ],
                    decoration: InputDecoration(
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 6),
                      prefixText: '₹ ',
                      prefixStyle: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w600,
                      ),
                      suffixText: hasAmountOperator(_salaryController.text)
                          ? ' = ${_currencyFormat.format(evaluateAmountExpression(_salaryController.text))}'
                          : null,
                      suffixStyle: theme.textTheme.labelMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontWeight: FontWeight.w700,
                      ),
                      hintText: '0',
                      hintStyle: TextStyle(
                        color: Colors.white.withValues(alpha: 0.5),
                      ),
                    ),
                    onChanged: (value) {
                      final parsed = evaluateAmountExpression(value);
                      _saveRecord(_record.copyWith(salary: parsed));
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Stats Row
          Row(
            children: [
              Expanded(
                child: _HeroStatPill(
                  label: 'Total Expenses',
                  value: _record.totalAllocated,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroStatPill(
                  label: 'Checked Paid',
                  value: _record.totalChecked,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: _record.utilizationRatio),
              duration: AppTokens.medium,
              curve: Curves.easeOutCubic,
              builder: (context, animatedRatio, _) {
                return LinearProgressIndicator(
                  value: animatedRatio,
                  minHeight: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.2),
                  color: Colors.white,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryChecklistCard(
    CategoryExpenseItem item,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final subcategories = item.subcategories;
    final hasSubcategories = subcategories.isNotEmpty;
    final accentColor = item.color;

    String subtitleText = item.subtitle;
    if (hasSubcategories) {
      if (item.subAmounts.isNotEmpty) {
        subtitleText = subcategories
            .where((s) => (item.subAmounts[s.id] ?? 0) > 0)
            .map((s) =>
                '${s.label}: ${_currencyFormat.format(item.subAmounts[s.id])}')
            .join(' • ');
      } else {
        subtitleText =
            'Tap to split: ${subcategories.map((s) => s.label).join(', ')}';
      }
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('${item.categoryId}_row_tap'),
        onTap: () => _openCategorySheet(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              AnimatedCheckCircle(
                key: Key('checkbox_${item.categoryId}'),
                isChecked: item.isChecked,
                accentColor: accentColor,
                onTap: () {
                  _saveRecord(
                    _record.updateItem(
                      item.copyWith(isChecked: !item.isChecked),
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accentColor.withValues(
                    alpha: item.isChecked ? 0.09 : 0.14,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  item.icon,
                  size: 20,
                  color: item.isChecked
                      ? accentColor.withValues(alpha: 0.55)
                      : accentColor,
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
                            item.label,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              decoration: item.isChecked
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                              color: item.isChecked
                                  ? colorScheme.onSurfaceVariant
                                  : colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (hasSubcategories) ...[
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitleText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: item.amount > 0
                      ? accentColor.withValues(alpha: 0.1)
                      : colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AnimatedCurrencyText(
                  key: Key('amount_display_${item.categoryId}'),
                  value: item.amount,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: item.amount > 0
                        ? colorScheme.onSurface
                        : colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroStatPill extends StatelessWidget {
  const _HeroStatPill({
    required this.label,
    required this.value,
  });

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: 3),
          AnimatedCurrencyText(
            value: value,
            style: theme.textTheme.titleSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Smooth bottom sheet for entering a category's amount or splitting subcategories.
class _CategoryAmountSheet extends StatefulWidget {
  const _CategoryAmountSheet({
    required this.item,
    required this.currencyFormat,
  });

  final CategoryExpenseItem item;
  final NumberFormat currencyFormat;

  @override
  State<_CategoryAmountSheet> createState() => _CategoryAmountSheetState();
}

class _CategoryAmountSheetState extends State<_CategoryAmountSheet> {
  late final TextEditingController _singleController;
  late final Map<String, TextEditingController> _subControllers;

  bool get _hasSubcategories => widget.item.subcategories.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _singleController = TextEditingController(
      text: widget.item.amount > 0
          ? widget.item.amount.toStringAsFixed(0)
          : '',
    );
    _subControllers = {
      for (final sub in widget.item.subcategories)
        sub.id: TextEditingController(
          text: (widget.item.subAmounts[sub.id] ?? 0) > 0
              ? widget.item.subAmounts[sub.id]!.toStringAsFixed(0)
              : '',
        ),
    };
  }

  @override
  void dispose() {
    _singleController.dispose();
    for (final c in _subControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double get _total {
    if (!_hasSubcategories) {
      return evaluateAmountExpression(_singleController.text);
    }
    return _subControllers.values.fold(
      0.0,
      (sum, c) => sum + evaluateAmountExpression(c.text),
    );
  }

  void _addQuickAmount(int delta) {
    HapticFeedback.lightImpact();
    final current = evaluateAmountExpression(_singleController.text);
    final next = current + delta;
    _singleController.text = next.toStringAsFixed(0);
    setState(() {});
  }

  void _appendOperator(String op) {
    HapticFeedback.selectionClick();
    final text = _singleController.text;
    if (text.isEmpty) return;
    if (text.endsWith('+') || text.endsWith('-')) {
      _singleController.text = '${text.substring(0, text.length - 1)}$op';
    } else {
      _singleController.text = '$text$op';
    }
    _singleController.selection = TextSelection.fromPosition(
      TextPosition(offset: _singleController.text.length),
    );
    setState(() {});
  }

  void _clearAll() {
    HapticFeedback.lightImpact();
    _singleController.clear();
    for (final c in _subControllers.values) {
      c.clear();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return FintechBottomSheetFrame(
      title: _hasSubcategories
          ? '${widget.item.label} Breakdown'
          : widget.item.label,
      subtitle: widget.item.subtitle,
      trailing: TextButton(
        onPressed: _clearAll,
        child: const Text('Clear ₹0'),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_hasSubcategories) ...[
              TextField(
                key: Key('amount_${widget.item.categoryId}'),
                controller: _singleController,
                autofocus: true,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
                keyboardType: TextInputType.text,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.+\-]')),
                ],
                decoration: InputDecoration(
                  prefixText: '₹ ',
                  hintText: '0 (e.g. 5000+2000)',
                  suffixText: hasAmountOperator(_singleController.text)
                      ? '= ${widget.currencyFormat.format(_total)}'
                      : null,
                  suffixStyle: theme.textTheme.titleMedium?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FintechPill(
                    label: '+',
                    onTap: () => _appendOperator('+'),
                  ),
                  FintechPill(
                    label: '−',
                    onTap: () => _appendOperator('-'),
                  ),
                  ...[500, 1000, 5000].map((amt) {
                    return FintechPill(
                      label: '+₹$amt',
                      onTap: () => _addQuickAmount(amt),
                    );
                  }),
                ],
              ),
            ] else ...[
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final sub in widget.item.subcategories)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: Text(
                                  sub.label,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 4,
                                child: TextField(
                                  key: Key(
                                      '${widget.item.categoryId}_sub_${sub.id}'),
                                  controller: _subControllers[sub.id],
                                  textAlign: TextAlign.end,
                                  keyboardType: TextInputType.text,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'[\d.+\-]'),
                                    ),
                                  ],
                                  decoration: const InputDecoration(
                                    prefixText: '₹',
                                    hintText: '0',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total ${widget.item.label}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  AnimatedCurrencyText(
                    value: _total,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('sub_dialog_save'),
              onPressed: () {
                HapticFeedback.lightImpact();
                if (!_hasSubcategories) {
                  Navigator.of(context).pop((
                    amount: _total,
                    subAmounts: const <String, double>{},
                  ));
                  return;
                }
                final map = <String, double>{};
                for (final entry in _subControllers.entries) {
                  final val = evaluateAmountExpression(entry.value.text);
                  if (val > 0) map[entry.key] = val;
                }
                final total = map.values.fold(0.0, (sum, v) => sum + v);
                Navigator.of(context).pop((amount: total, subAmounts: map));
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Smooth bottom sheet for picking Month & Year.
class _MonthYearPickerSheet extends StatefulWidget {
  const _MonthYearPickerSheet({
    required this.initialYear,
    required this.initialMonth,
  });

  final int initialYear;
  final int initialMonth;

  @override
  State<_MonthYearPickerSheet> createState() => _MonthYearPickerSheetState();
}

class _MonthYearPickerSheetState extends State<_MonthYearPickerSheet> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    _year = widget.initialYear;
    _month = widget.initialMonth;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FintechBottomSheetFrame(
      title: 'Select Month & Year',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => setState(() => _year -= 1),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Text(
                  '$_year',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  onPressed: () => setState(() => _year += 1),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 2.3,
              ),
              itemCount: 12,
              itemBuilder: (context, index) {
                final month = index + 1;
                final isSelected = month == _month;
                final label =
                    DateFormat.MMM().format(DateTime(_year, month, 1));
                return FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        isSelected ? theme.colorScheme.primary : null,
                    foregroundColor:
                        isSelected ? theme.colorScheme.onPrimary : null,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    setState(() => _month = month);
                  },
                  child: Text(label),
                );
              },
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop((_year, _month)),
                child: const Text('Apply'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
