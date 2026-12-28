import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../models/expense_models.dart';
import '../models/reminder_models.dart';
import '../services/android_bridge_service.dart';
import '../services/expense_storage_service.dart';
import '../services/notification_service.dart';
import '../utils/amount_expression.dart';
import '../widgets/expense_charts.dart';
import '../widgets/fintech_ui.dart';

class ExpensesTab extends StatefulWidget {
  const ExpensesTab({
    super.key,
    required this.storageService,
    this.notificationService,
    this.androidBridgeService,
    this.initialDate,
    this.settingsVersion = 0,
  });

  final ExpenseStorageService storageService;
  final NotificationService? notificationService;
  final AndroidBridgeService? androidBridgeService;
  final DateTime? initialDate;
  final int settingsVersion;

  @override
  State<ExpensesTab> createState() => ExpensesTabState();
}

class ExpensesTabState extends State<ExpensesTab> {
  late int _selectedYear;
  late int _selectedMonth;
  late MonthlyExpenseRecord _record;
  DateTime? _carriedFromDate;
  bool _isLoading = true;
  bool _pendingOnly = false;
  bool _hideSummary = false;
  int _loadRequestId = 0;
  Timer? _salarySaveTimer;
  MonthlyExpenseRecord? _pendingSalaryRecord;

  final TextEditingController _salaryController = TextEditingController();
  final FocusNode _salaryFocusNode = FocusNode();
  final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  /// Currently selected month/year in the Expenses tab.
  DateTime get selectedDate => DateTime(_selectedYear, _selectedMonth, 1);

  /// Activates or clears the Pending-only checklist filter (used by launcher shortcuts).
  void setPendingOnly(bool value) {
    if (!mounted || _pendingOnly == value) return;
    setState(() => _pendingOnly = value);
  }

  @override
  void initState() {
    super.initState();
    final now = widget.initialDate ?? DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _record = MonthlyExpenseRecord(year: _selectedYear, month: _selectedMonth);
    _salaryFocusNode.addListener(_onSalaryFocusChanged);
    _loadSelectedMonth();
    _loadHideSummary();
  }

  void _onSalaryFocusChanged() {
    if (!_salaryFocusNode.hasFocus) {
      flushPendingSalarySave();
    }
  }

  /// Reloads the persisted privacy toggle when returning from other tabs.
  Future<void> reloadHideSummary() => _loadHideSummary();

  Future<void> _loadHideSummary() async {
    final hidden = await widget.storageService.loadHideSummary();
    if (!mounted) return;
    setState(() => _hideSummary = hidden);
    _syncWidgetInBackground();
  }

  @override
  void didUpdateWidget(covariant ExpensesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settingsVersion != widget.settingsVersion) {
      _loadSelectedMonth();
      _loadHideSummary();
    }
  }

  @override
  void dispose() {
    _salarySaveTimer?.cancel();
    final pending = _pendingSalaryRecord;
    _pendingSalaryRecord = null;
    if (pending != null) {
      widget.storageService.saveMonthRecord(pending);
    }
    _salaryFocusNode
      ..removeListener(_onSalaryFocusChanged)
      ..dispose();
    _salaryController.dispose();
    super.dispose();
  }

  /// Flushes any debounced salary edit to storage immediately.
  Future<void> flushPendingSalarySave() async {
    _salarySaveTimer?.cancel();
    _salarySaveTimer = null;
    final pending = _pendingSalaryRecord;
    _pendingSalaryRecord = null;
    if (pending != null) {
      await widget.storageService.saveMonthRecord(pending);
    }
  }

  void _scheduleSalarySave(MonthlyExpenseRecord updated) {
    setState(() {
      _record = updated;
      _carriedFromDate = null;
    });
    _pendingSalaryRecord = updated;
    _salarySaveTimer?.cancel();
    _salarySaveTimer = Timer(const Duration(milliseconds: 300), () {
      flushPendingSalarySave();
    });
  }

  Future<void> _loadSelectedMonth() async {
    final requestId = ++_loadRequestId;
    setState(() => _isLoading = true);
    final result = await widget.storageService.loadMonthWithCarryForward(
      _selectedYear,
      _selectedMonth,
    );
    if (!mounted || requestId != _loadRequestId) return;
    _salaryController.text = formatEditableAmount(result.record.salary);
    setState(() {
      _record = result.record;
      _carriedFromDate = result.carriedFromDate;
      _isLoading = false;
    });
    _syncWidgetInBackground();
  }

  NotificationService get _notificationService =>
      widget.notificationService ?? LocalNotificationService.instance;

  AndroidBridgeService get _bridge =>
      widget.androidBridgeService ?? MethodChannelAndroidBridgeService.instance;

  void _syncRemindersInBackground() {
    unawaited(
      _notificationService.syncReminders(
        widget.storageService,
        referenceDate: widget.initialDate,
      ),
    );
  }

  void _syncWidgetInBackground() {
    final now = widget.initialDate ?? DateTime.now();
    if (_record.year != now.year || _record.month != now.month) return;
    final snapshot = buildWidgetSnapshot(
      record: _record,
      hideSummary: _hideSummary,
      now: now,
    );
    unawaited(_bridge.syncWidget(snapshot));
  }

  Future<void> _saveRecord(MonthlyExpenseRecord updated) async {
    _salarySaveTimer?.cancel();
    _salarySaveTimer = null;
    _pendingSalaryRecord = null;
    setState(() {
      _record = updated;
      _carriedFromDate = null;
    });
    await widget.storageService.saveMonthRecord(updated);
    _syncRemindersInBackground();
    _syncWidgetInBackground();
  }

  Future<void> _changeMonth(int delta) async {
    await flushPendingSalarySave();
    if (!mounted) return;
    HapticFeedback.selectionClick();
    final next = DateTime(_selectedYear, _selectedMonth + delta, 1);
    _selectedYear = next.year;
    _selectedMonth = next.month;
    await _loadSelectedMonth();
  }

  Future<void> _jumpToCurrentMonth() async {
    HapticFeedback.lightImpact();
    final now = widget.initialDate ?? DateTime.now();
    if (_selectedYear == now.year && _selectedMonth == now.month) return;
    await flushPendingSalarySave();
    if (!mounted) return;
    _selectedYear = now.year;
    _selectedMonth = now.month;
    await _loadSelectedMonth();
  }

  bool get _isCurrentMonth {
    final now = widget.initialDate ?? DateTime.now();
    return _selectedYear == now.year && _selectedMonth == now.month;
  }

  Future<void> _openMonthYearPicker() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await flushPendingSalarySave();
    if (!mounted) return;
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
    await flushPendingSalarySave();
    if (!mounted) return;
    HapticFeedback.lightImpact();
    final result = await showModalBottomSheet<
        ({double amount, Map<String, double> subAmounts, bool isChecked})>(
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
          isChecked: result.isChecked,
        ),
      ),
    );
  }

  Future<void> _openAdditionalIncomeSheet() async {
    FocusManager.instance.primaryFocus?.unfocus();
    await flushPendingSalarySave();
    if (!mounted) return;
    HapticFeedback.lightImpact();
    final result = await showModalBottomSheet<Map<String, double>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AdditionalIncomeSheet(
        sources: _record.additionalIncomeSources,
      ),
    );
    if (!mounted || result == null) return;
    await _saveRecord(_record.copyWith(additionalIncomeSources: result));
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
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
        children: [
          // Lightweight Editorial Month Switcher
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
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
                            size: 14,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              monthLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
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

          const SizedBox(height: 8),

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
                      ExpenseBreakdownDonutChart(
                        record: _record,
                        hideAmounts: _hideSummary,
                      ),
                      const SizedBox(height: 20),

                      // Checklist Header + Quick Pending Filter
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(
                            'Monthly Checklist',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              FintechPill(
                                key: const Key('checklist_filter_pill'),
                                label: _pendingOnly ? 'Pending' : 'All',
                                compact: true,
                                selected: _pendingOnly,
                                onTap: () => setState(
                                  () => _pendingOnly = !_pendingOnly,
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
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Clean Checklist Cards
                      if (_pendingOnly &&
                          _record.items.every((i) => i.isChecked))
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 22,
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 28,
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'All expenses marked paid this month.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        for (final item in (_pendingOnly
                            ? _record.items.where((i) => !i.isChecked)
                            : _record.items)) ...[
                          _buildCategoryChecklistCard(item, theme, colorScheme),
                          const SizedBox(height: 9),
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
    final isDark = theme.brightness == Brightness.dark;
    final cardColor = isOverBudget
        ? const Color(0xFF881337)
        : (isDark ? const Color(0xFF151921) : const Color(0xFF14181F));

    return AnimatedContainer(
      duration: AppTokens.medium,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isOverBudget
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
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isOverBudget ? 'OVER BUDGET BY' : 'REMAINING BALANCE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    fontSize: 10.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: (isOverBudget
                              ? const Color(0xFFF43F5E)
                              : const Color(0xFF5EEAD4))
                          .withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: (isOverBudget
                                ? const Color(0xFFF43F5E)
                                : const Color(0xFF5EEAD4))
                            .withValues(alpha: 0.35),
                        width: 0.8,
                      ),
                    ),
                    child: Text(
                      _hideSummary
                          ? '••% used'
                          : '${(_record.utilizationRatio * 100).toStringAsFixed(0)}% used',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isOverBudget
                            ? const Color(0xFFFDA4AF)
                            : const Color(0xFF5EEAD4),
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    key: const Key('toggle_summary_privacy_btn'),
                    tooltip: _hideSummary ? 'Show summary' : 'Hide summary',
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      final next = !_hideSummary;
                      setState(() => _hideSummary = next);
                      _syncWidgetInBackground();
                      widget.storageService.saveHideSummary(next).then((_) {
                        _syncRemindersInBackground();
                      });
                    },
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
            ],
          ),
          const SizedBox(height: 6),
          if (_hideSummary)
            Text(
              '₹ •••••',
              key: const Key('hidden_balance_text'),
              style: theme.textTheme.headlineLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            )
          else
            AnimatedCurrencyText(
              value: remaining.abs(),
              style: theme.textTheme.headlineLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.0,
              ),
            ),
          const SizedBox(height: 16),

          // Editorial Salary Input Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.14),
                width: 0.9,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 17,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
                const SizedBox(width: 9),
                Flexible(
                  child: Text(
                    'Monthly Salary',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.82),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('salary_input'),
                    controller: _salaryController,
                    focusNode: _salaryFocusNode,
                    obscureText: _hideSummary,
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    textAlign: TextAlign.end,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                    cursorColor: const Color(0xFF5EEAD4),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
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
                        color: Colors.white.withValues(alpha: 0.75),
                        fontWeight: FontWeight.w600,
                      ),
                      suffixText: (!_hideSummary &&
                              hasAmountOperator(_salaryController.text))
                          ? ' = ${_currencyFormat.format(evaluateAmountExpression(_salaryController.text))}'
                          : null,
                      suffixStyle: theme.textTheme.labelMedium?.copyWith(
                        color: hasInvalidAmountToken(_salaryController.text)
                            ? const Color(0xFFFDA4AF)
                            : const Color(0xFF5EEAD4),
                        fontWeight: FontWeight.w700,
                      ),
                      hintText: '0',
                      hintStyle: TextStyle(
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                    onChanged: (value) {
                      final parsed = evaluateAmountExpression(value);
                      _scheduleSalarySave(_record.copyWith(salary: parsed));
                    },
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          // Additional Income Row (Stock Profit, Dividend, Bonus, etc.)
          Material(
            color: Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('additional_income_row'),
              borderRadius: BorderRadius.circular(12),
              onTap: _openAdditionalIncomeSheet,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                    width: 0.9,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.trending_up_rounded,
                      size: 17,
                      color: const Color(0xFF5EEAD4).withValues(alpha: 0.9),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Additional Income',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.82),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      _hideSummary
                          ? '+₹ ••••'
                          : (_record.totalAdditionalIncome > 0
                              ? '+${_currencyFormat.format(_record.totalAdditionalIncome)}'
                              : '+ Add'),
                      key: const Key('additional_income_display'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: _record.totalAdditionalIncome > 0
                            ? const Color(0xFF5EEAD4)
                            : Colors.white.withValues(alpha: 0.65),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 17,
                      color: Colors.white.withValues(alpha: 0.55),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Stats Row (true Expenses vs Saved — keeping Savings out of Expenses)
          Row(
            children: [
              Expanded(
                child: _HeroStatPill(
                  label: 'Total Expenses',
                  value: _record.totalExpenses,
                  hidden: _hideSummary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HeroStatPill(
                  label: 'Saved',
                  value: _record.totalSavings,
                  hidden: _hideSummary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                _hideSummary
                    ? 'Checked Paid: ₹ ••••'
                    : 'Checked Paid: ${_currencyFormat.format(_record.totalChecked)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (!_hideSummary && _record.totalIncome > 0)
                Text(
                  'Savings rate: ${(_record.netSavingsRate * 100).toStringAsFixed(0)}%',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: const Color(0xFF5EEAD4),
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: _record.utilizationRatio),
              duration: AppTokens.medium,
              curve: Curves.easeOutCubic,
              builder: (context, animatedRatio, _) {
                return LinearProgressIndicator(
                  value: animatedRatio,
                  minHeight: 4,
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  color: isOverBudget
                      ? const Color(0xFFFDA4AF)
                      : const Color(0xFF5EEAD4),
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
            .map((s) => _hideSummary
                ? '${s.label}: ₹ ••••'
                : '${s.label}: ${_currencyFormat.format(item.subAmounts[s.id])}')
            .join(' • ');
      } else {
        subtitleText =
            'Tap to split: ${subcategories.map((s) => s.label).join(', ')}';
      }
    }

    final denominator = math.max(_record.totalAllocated, _record.totalIncome);
    final shareRatio =
        denominator > 0 ? (item.amount / denominator).clamp(0.0, 1.0) : 0.0;
    final dueDay = (!item.isChecked && item.dueDayOfMonth != null)
        ? clampDueDate(_record.year, _record.month, item.dueDayOfMonth!).day
        : null;
    final now = widget.initialDate ?? DateTime.now();
    final isDueUrgent = dueDay != null &&
        now.year == _record.year &&
        now.month == _record.month &&
        dueDay <= now.day;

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
                semanticLabel: item.isChecked
                    ? 'Mark ${item.label} as pending'
                    : 'Mark ${item.label} as paid',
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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withValues(
                    alpha: item.isChecked ? 0.08 : 0.12,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  item.icon,
                  size: 19,
                  color: item.isChecked
                      ? accentColor.withValues(alpha: 0.5)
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
                              letterSpacing: -0.2,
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
                            Icons.arrow_forward_rounded,
                            size: 15,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleText,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item.isSavings || dueDay != null) ...[
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          if (item.isSavings)
                            const FintechPill(
                              label: 'Savings',
                              compact: true,
                              selected: true,
                              accentColor: Color(0xFF10B981),
                            ),
                          if (dueDay != null)
                            FintechPill(
                              key: Key('due_badge_${item.categoryId}'),
                              label: 'Due ${formatOrdinalDay(dueDay)}',
                              compact: true,
                              selected: isDueUrgent,
                              accentColor:
                                  isDueUrgent ? const Color(0xFFF43F5E) : null,
                            ),
                        ],
                      ),
                    ],
                    if (item.amount > 0 && shareRatio > 0) ...[
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: shareRatio,
                          minHeight: 2.5,
                          backgroundColor: colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.65),
                          color: item.isChecked
                              ? accentColor.withValues(alpha: 0.45)
                              : accentColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: item.amount > 0
                        ? accentColor.withValues(alpha: 0.09)
                        : colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _hideSummary
                        ? Text(
                            '₹ ••••',
                            key: Key('amount_display_${item.categoryId}'),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: item.amount > 0
                                  ? colorScheme.onSurface
                                  : colorScheme.onSurfaceVariant,
                            ),
                          )
                        : AnimatedCurrencyText(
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
    this.hidden = false,
  });

  final String label;
  final double value;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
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
          if (hidden)
            Text(
              '₹ ••••',
              style: theme.textTheme.titleSmall?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
            )
          else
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
  late bool _isChecked;
  String? _focusedSubId;

  bool get _hasSubcategories => widget.item.subcategories.isNotEmpty;

  TextEditingController? get _activeController {
    if (!_hasSubcategories) return _singleController;
    final id = _focusedSubId ??
        (widget.item.subcategories.isNotEmpty
            ? widget.item.subcategories.first.id
            : null);
    return id != null ? _subControllers[id] : null;
  }

  @override
  void initState() {
    super.initState();
    _isChecked = widget.item.isChecked;
    if (_hasSubcategories) {
      _focusedSubId = widget.item.subcategories.first.id;
    }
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
    final controller = _activeController;
    if (controller == null) return;
    HapticFeedback.lightImpact();
    final current = evaluateAmountExpression(controller.text);
    final next = current + delta;
    controller.text = next.toStringAsFixed(0);
    controller.selection = TextSelection.fromPosition(
      TextPosition(offset: controller.text.length),
    );
    setState(() {});
  }

  void _appendOperator(String op) {
    final controller = _activeController;
    if (controller == null) return;
    HapticFeedback.selectionClick();
    final text = controller.text;
    if (text.isEmpty) return;
    if (text.endsWith('+') || text.endsWith('-')) {
      controller.text = '${text.substring(0, text.length - 1)}$op';
    } else {
      controller.text = '$text$op';
    }
    controller.selection = TextSelection.fromPosition(
      TextPosition(offset: controller.text.length),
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
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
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
                                  onTap: () => _focusedSubId = sub.id,
                                  textAlign: TextAlign.end,
                                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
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
                                  onChanged: (_) {
                                    _focusedSubId = sub.id;
                                    setState(() {});
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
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
              const SizedBox(height: 10),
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
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              child: FintechToggleRow(
                key: const Key('sheet_paid_toggle'),
                title: 'Mark as Paid',
                subtitle: _isChecked
                    ? 'Included in Checked Paid total'
                    : 'Pending payment this month',
                value: _isChecked,
                onChanged: (val) => setState(() => _isChecked = val),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('sub_dialog_save'),
              onPressed: () {
                HapticFeedback.lightImpact();
                if (!_hasSubcategories) {
                  Navigator.of(context).pop((
                    amount: _total,
                    subAmounts: const <String, double>{},
                    isChecked: _isChecked,
                  ));
                  return;
                }
                final map = <String, double>{};
                for (final entry in _subControllers.entries) {
                  final val = evaluateAmountExpression(entry.value.text);
                  if (val > 0) map[entry.key] = val;
                }
                final total = map.values.fold(0.0, (sum, v) => sum + v);
                Navigator.of(context).pop((
                  amount: total,
                  subAmounts: map,
                  isChecked: _isChecked,
                ));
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

/// Bottom sheet for entering additional monthly income sources (Stock Profit, Dividend, Bonus, etc.).
class _AdditionalIncomeSheet extends StatefulWidget {
  const _AdditionalIncomeSheet({required this.sources});

  final Map<String, double> sources;

  @override
  State<_AdditionalIncomeSheet> createState() => _AdditionalIncomeSheetState();
}

class _AdditionalIncomeSheetState extends State<_AdditionalIncomeSheet> {
  late final Map<String, TextEditingController> _controllers;
  String _focusedId = defaultAdditionalIncomeSubcategories.first.id;

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final sub in defaultAdditionalIncomeSubcategories)
        sub.id: TextEditingController(
          text: (widget.sources[sub.id] ?? 0) > 0
              ? widget.sources[sub.id]!.toStringAsFixed(0)
              : '',
        ),
    };
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double get _total => _controllers.values.fold(
        0.0,
        (sum, c) => sum + evaluateAmountExpression(c.text),
      );

  void _addQuickAmount(int delta) {
    final controller = _controllers[_focusedId];
    if (controller == null) return;
    HapticFeedback.lightImpact();
    final next = evaluateAmountExpression(controller.text) + delta;
    controller.text = next.toStringAsFixed(0);
    controller.selection = TextSelection.fromPosition(
      TextPosition(offset: controller.text.length),
    );
    setState(() {});
  }

  void _appendOperator(String op) {
    final controller = _controllers[_focusedId];
    if (controller == null) return;
    HapticFeedback.selectionClick();
    final text = controller.text;
    if (text.isEmpty) return;
    if (text.endsWith('+') || text.endsWith('-')) {
      controller.text = '${text.substring(0, text.length - 1)}$op';
    } else {
      controller.text = '$text$op';
    }
    controller.selection = TextSelection.fromPosition(
      TextPosition(offset: controller.text.length),
    );
    setState(() {});
  }

  void _clearAll() {
    HapticFeedback.lightImpact();
    for (final c in _controllers.values) {
      c.clear();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return FintechBottomSheetFrame(
      title: 'Additional Income',
      subtitle: 'Added to Monthly Salary (Stock Profit, Dividend, Bonus, etc.)',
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
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final sub in defaultAdditionalIncomeSubcategories)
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
                                key: Key('income_sub_${sub.id}'),
                                controller: _controllers[sub.id],
                                onTap: () => _focusedId = sub.id,
                                textAlign: TextAlign.end,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                ),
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
                                onChanged: (_) {
                                  _focusedId = sub.id;
                                  setState(() {});
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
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
            const SizedBox(height: 10),
            const Divider(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total Additional Income',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                AnimatedCurrencyText(
                  value: _total,
                  prefix: '+',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('additional_income_save'),
              onPressed: () {
                HapticFeedback.lightImpact();
                final map = <String, double>{};
                for (final entry in _controllers.entries) {
                  final val = evaluateAmountExpression(entry.value.text);
                  if (val > 0) map[entry.key] = val;
                }
                Navigator.of(context).pop(map);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
