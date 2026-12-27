import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/credit_card_models.dart';
import '../services/expense_storage_service.dart';
import '../services/reward_calculator_service.dart';
import '../utils/amount_expression.dart';
import '../widgets/expense_charts.dart';
import '../widgets/fintech_ui.dart';

class RewardsTab extends StatefulWidget {
  const RewardsTab({
    super.key,
    required this.storageService,
    this.calculator = const RewardCalculatorService(),
    this.settingsVersion = 0,
  });

  final ExpenseStorageService storageService;
  final RewardCalculatorService calculator;
  final int settingsVersion;

  @override
  State<RewardsTab> createState() => _RewardsTabState();
}

class _RewardsTabState extends State<RewardsTab> {
  final TextEditingController _amountController =
      TextEditingController(text: '5000');

  List<CreditCardRuleConfig> _cards = defaultCreditCards();
  MerchantCategory _selectedCategory = MerchantCategory.flipkart;
  PaymentMode _selectedPaymentMode = PaymentMode.online;
  bool _hasCrossedIdfc20k = false;
  bool _isBirthdaySpend = false;

  static const List<int> _quickAmounts = [1500, 5000, 15000, 25000];
  static const List<MerchantCategory> _quickMerchants = [
    MerchantCategory.flipkart,
    MerchantCategory.amazon,
    MerchantCategory.myntra,
    MerchantCategory.diningAndGroceries,
    MerchantCategory.utilities,
    MerchantCategory.generalOnline,
  ];

  @override
  void initState() {
    super.initState();
    _loadCards();
  }

  @override
  void didUpdateWidget(covariant RewardsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settingsVersion != widget.settingsVersion) {
      _loadCards();
    }
  }

  Future<void> _loadCards() async {
    final loaded = await widget.storageService.loadCreditCards();
    if (!mounted) return;
    setState(() => _cards = loaded);
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  double get _spendAmount => evaluateAmountExpression(_amountController.text);

  Future<void> _openMerchantPicker() async {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.lightImpact();
    final picked = await showModalBottomSheet<MerchantCategory>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _MerchantPickerSheet(selected: _selectedCategory),
    );
    if (picked != null) {
      setState(() => _selectedCategory = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final recommendation = widget.calculator.evaluate(
      amount: _spendAmount,
      category: _selectedCategory,
      paymentMode: _selectedPaymentMode,
      cards: _cards,
      hasCrossedIdfc20kThreshold: _hasCrossedIdfc20k,
      isBirthdaySpend: _isBirthdaySpend,
    );

    final thresholdCards = _cards
        .where((c) => c.isEnabled && c.thresholdAmountInr != null)
        .toList();
    final showThresholdToggle = thresholdCards.isNotEmpty;
    final showBirthdayToggle =
        _cards.any((c) => c.isEnabled && c.birthdayRate != null);
    final thresholdCardLabel = thresholdCards.length == 1
        ? '${thresholdCards.first.shortName}: ₹${thresholdCards.first.thresholdAmountInr!.toStringAsFixed(0)}+ spent this cycle'
        : 'Monthly spend threshold crossed this cycle';

    // Ensure selected category is visible in quick pills (keep 6 total).
    final visibleMerchants = _quickMerchants.contains(_selectedCategory)
        ? _quickMerchants
        : [_selectedCategory, ..._quickMerchants.take(5)];

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 108),
        children: [
          // Animated Hero Recommendation Pass
          _buildRecommendationHero(recommendation, theme, colorScheme),

          const SizedBox(height: 16),

          // Spend & Merchant Input Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Spend Amount',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('reward_amount_input'),
                    controller: _amountController,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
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
                      hintText: 'Enter spend amount (e.g. 5000+2000)',
                      errorText: hasInvalidAmountToken(_amountController.text)
                          ? 'Check expression format'
                          : null,
                      suffixText: hasAmountOperator(_amountController.text)
                          ? '= ₹${formatEditableAmount(_spendAmount).isEmpty ? '0' : formatEditableAmount(_spendAmount)}'
                          : null,
                      suffixStyle: theme.textTheme.titleSmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _quickAmounts.map((amt) {
                      final isSelected = _amountController.text == '$amt';
                      return FintechPill(
                        label: '₹$amt',
                        selected: isSelected,
                        onTap: () {
                          _amountController.text = '$amt';
                          setState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  // Quick-pick Merchant Category Pills + All Merchants Sheet
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Merchant Category',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        key: const Key('all_merchants_btn'),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: _openMerchantPicker,
                        icon: const Icon(Icons.apps_rounded, size: 16),
                        label: Text('All (${MerchantCategory.values.length})'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: visibleMerchants.map((category) {
                      final selected = category == _selectedCategory;
                      return FintechPill(
                        key: Key('merchant_chip_${category.name}'),
                        icon: category.icon,
                        label: category.label.split(' (').first,
                        selected: selected,
                        onTap: () => setState(() => _selectedCategory = category),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 18),

                  // Payment Mode
                  Text(
                    'Payment Mode',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: PaymentMode.values.map((mode) {
                      final selected = mode == _selectedPaymentMode;
                      return FintechPill(
                        key: Key('payment_mode_${mode.name}'),
                        icon: mode.icon,
                        label: mode.label,
                        selected: selected,
                        onTap: () => setState(() => _selectedPaymentMode = mode),
                      );
                    }).toList(),
                  ),

                  if (showThresholdToggle || showBirthdayToggle) ...[
                    const SizedBox(height: 14),
                    Material(
                      color: colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(14),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          if (showThresholdToggle)
                            FintechToggleRow(
                              title: thresholdCardLabel,
                              subtitle:
                                  'Unlocks accelerated rewards on incremental spends',
                              value: _hasCrossedIdfc20k,
                              onChanged: (val) =>
                                  setState(() => _hasCrossedIdfc20k = val),
                            ),
                          if (showThresholdToggle && showBirthdayToggle)
                            Divider(
                              height: 1,
                              color: colorScheme.outlineVariant
                                  .withValues(alpha: 0.35),
                            ),
                          if (showBirthdayToggle)
                            FintechToggleRow(
                              title: 'Birthday spend',
                              subtitle:
                                  'Earns accelerated birthday reward points',
                              value: _isBirthdaySpend,
                              onChanged: (val) =>
                                  setState(() => _isBirthdaySpend = val),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          if (recommendation.estimates.isNotEmpty) ...[
            const SizedBox(height: 14),

            // Animated Reward Comparison Bar Chart
            RewardComparisonBarChart(recommendation: recommendation),

            const SizedBox(height: 18),

            // Section Header
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Card Breakdown',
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
                  '${recommendation.estimates.length} active',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            for (final estimate in recommendation.estimates) ...[
              _CardComparisonTile(
                estimate: estimate,
                isWinner:
                    recommendation.recommendedCard?.id == estimate.card.id,
              ),
              const SizedBox(height: 9),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildRecommendationHero(
    RewardRecommendation rec,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final hasWinner = rec.recommendedCard != null;
    final winnerColor = rec.recommendedCard?.accentColor ?? colorScheme.outline;
    final winnerEstimate =
        rec.estimates.isNotEmpty ? rec.estimates.first : null;
    final isDark = theme.brightness == Brightness.dark;
    final matteDark =
        isDark ? const Color(0xFF151921) : const Color(0xFF14181F);
    final verdictDecimals = winnerEstimate != null &&
            winnerEstimate.rewardValueInr !=
                winnerEstimate.rewardValueInr.roundToDouble()
        ? 2
        : 0;

    return AnimatedContainer(
      duration: AppTokens.medium,
      curve: Curves.easeOutCubic,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: hasWinner ? matteDark : theme.cardTheme.color,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: hasWinner
              ? winnerColor.withValues(alpha: 0.45)
              : colorScheme.outlineVariant.withValues(alpha: 0.75),
          width: 0.9,
        ),
        boxShadow: hasWinner
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.1),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasWinner)
              Container(
                width: 5,
                color: winnerColor,
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Icon(
                                hasWinner
                                    ? Icons.workspace_premium_rounded
                                    : Icons.info_outline_rounded,
                                color: hasWinner
                                    ? winnerColor
                                    : colorScheme.onSurfaceVariant,
                                size: 18,
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  hasWinner ? 'BEST CARD TO USE' : 'ADVISORY',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: hasWinner
                                        ? Colors.white.withValues(alpha: 0.68)
                                        : colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.2,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (hasWinner && winnerEstimate != null) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: winnerColor.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: winnerColor.withValues(alpha: 0.45),
                                    width: 0.8,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    AnimatedCurrencyText(
                                      value: winnerEstimate.rewardValueInr,
                                      decimalDigits: verdictDecimals,
                                      prefix: '+',
                                      style:
                                          theme.textTheme.labelMedium?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      ' (${winnerEstimate.effectiveRatePercent.toStringAsFixed(1)}%)',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: Colors.white
                                            .withValues(alpha: 0.85),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration: AppTokens.fast,
                      child: Align(
                        key: ValueKey(rec.verdictTitle),
                        alignment: Alignment.centerLeft,
                        child: Text(
                          rec.verdictTitle,
                          key: const Key('verdict_title'),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: hasWinner
                                ? Colors.white
                                : colorScheme.onSurface,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      rec.verdictSubtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: hasWinner
                            ? Colors.white.withValues(alpha: 0.78)
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MerchantPickerSheet extends StatefulWidget {
  const _MerchantPickerSheet({required this.selected});

  final MerchantCategory selected;

  @override
  State<_MerchantPickerSheet> createState() => _MerchantPickerSheetState();
}

class _MerchantPickerSheetState extends State<_MerchantPickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final filtered = MerchantCategory.values
        .where(
          (m) => m.label.toLowerCase().contains(_query.trim().toLowerCase()),
        )
        .toList();

    return FintechBottomSheetFrame(
      title: 'Select Merchant Category',
      subtitle: 'Search or pick any spend category',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: TextField(
              key: const Key('merchant_search_input'),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Search merchant (e.g. Fuel, Myntra, Insurance)',
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final category = filtered[index];
                final isSelected = category == widget.selected;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  selected: isSelected,
                  selectedTileColor:
                      colorScheme.primaryContainer.withValues(alpha: 0.45),
                  leading: Icon(category.icon),
                  title: Text(
                    category.label,
                    style: TextStyle(
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(Icons.check_circle_rounded,
                          color: colorScheme.primary)
                      : null,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(context).pop(category);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CardComparisonTile extends StatelessWidget {
  const _CardComparisonTile({
    required this.estimate,
    required this.isWinner,
  });

  final CardRewardEstimate estimate;
  final bool isWinner;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return AnimatedOpacity(
      opacity: estimate.isExcluded ? 0.72 : 1.0,
      duration: AppTokens.fast,
      child: AnimatedContainer(
        duration: AppTokens.fast,
        decoration: BoxDecoration(
          color: theme.cardTheme.color,
          borderRadius: BorderRadius.circular(AppTokens.cardRadius),
          border: Border.all(
            color: isWinner
                ? estimate.card.accentColor.withValues(alpha: 0.8)
                : colorScheme.outlineVariant.withValues(alpha: 0.65),
            width: isWinner ? 1.4 : 0.9,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 26,
                  decoration: BoxDecoration(
                    color: estimate.card.accentColor,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.credit_card_rounded,
                    size: 15,
                    color: Colors.white,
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
                              estimate.card.name,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          if (isWinner) ...[
                            const SizedBox(width: 8),
                            FintechPill(
                              label: 'Best',
                              compact: true,
                              selected: true,
                              accentColor: estimate.card.accentColor,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        estimate.card.tagline,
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
                    AnimatedCurrencyText(
                      value: estimate.rewardValueInr,
                      decimalDigits: 2,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: estimate.isExcluded
                            ? colorScheme.onSurfaceVariant
                            : (isWinner
                                ? readableAccentColor(
                                    estimate.card.accentColor,
                                    theme.brightness,
                                  )
                                : colorScheme.onSurface),
                      ),
                    ),
                    Text(
                      '${estimate.effectiveRatePercent.toStringAsFixed(2)}% back',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color:
                    colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                estimate.rewardSummary,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              estimate.reason,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (estimate.capNote != null) ...[
              const SizedBox(height: 4),
              Text(
                estimate.capNote!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
