import 'dart:math' as math;
import '../models/credit_card_models.dart';

/// Generic calculation engine evaluating any list of enabled [CreditCardRuleConfig]s.
class RewardCalculatorService {
  const RewardCalculatorService();

  /// Evaluates [cards] (defaults to [defaultCreditCards] when omitted)
  /// and returns the highest-earning recommendation.
  RewardRecommendation evaluate({
    required double amount,
    required MerchantCategory category,
    required PaymentMode paymentMode,
    List<CreditCardRuleConfig>? cards,
    bool hasCrossedIdfc20kThreshold = false,
    bool isBirthdaySpend = false,
  }) {
    final safeAmount = math.max(0.0, amount);
    final activeCards = (cards ?? defaultCreditCards())
        .where((c) => c.isEnabled)
        .toList();

    if (activeCards.isEmpty) {
      return const RewardRecommendation(
        recommendedCard: null,
        estimates: [],
        verdictTitle: 'No active cards',
        verdictSubtitle: 'Enable or add a credit card in Settings.',
        savingsDifferenceInr: 0,
      );
    }

    final estimates = activeCards
        .map(
          (card) => _evaluateCard(
            card: card,
            amount: safeAmount,
            category: category,
            paymentMode: paymentMode,
            hasCrossedThreshold: hasCrossedIdfc20kThreshold,
            isBirthdaySpend: isBirthdaySpend,
          ),
        )
        .toList()
      ..sort((a, b) => b.rewardValueInr.compareTo(a.rewardValueInr));

    if (safeAmount <= 0) {
      return RewardRecommendation(
        recommendedCard: null,
        estimates: estimates,
        verdictTitle: 'Enter a spend amount',
        verdictSubtitle: 'Add your transaction amount to see which card earns more.',
        savingsDifferenceInr: 0,
      );
    }

    final top = estimates.first;
    if (top.rewardValueInr <= 0) {
      return RewardRecommendation(
        recommendedCard: null,
        estimates: estimates,
        verdictTitle: 'No rewards on active cards',
        verdictSubtitle:
            'Your enabled cards exclude this category or payment mode.',
        savingsDifferenceInr: 0,
      );
    }

    final secondValue =
        estimates.length > 1 ? estimates[1].rewardValueInr : 0.0;
    final diff = (top.rewardValueInr - secondValue).abs();
    final isTie = estimates.length > 1 && diff < 0.005;

    if (isTie) {
      final tied = estimates
          .where((e) => (e.rewardValueInr - top.rewardValueInr).abs() < 0.005)
          .toList();
      final tiedNames = tied.map((e) => e.card.shortName).join(' & ');
      final pronoun = tied.length == 2 ? 'Both' : 'All ${tied.length}';
      return RewardRecommendation(
        recommendedCard: null,
        estimates: estimates,
        verdictTitle: 'Tie: $tiedNames',
        verdictSubtitle:
            '$pronoun earn ₹${top.rewardValueInr.toStringAsFixed(2)} (${top.effectiveRatePercent.toStringAsFixed(2)}%). Use whichever card you prefer.',
        savingsDifferenceInr: 0,
      );
    }

    final subtitle = estimates.length == 1
        ? 'Earns ${top.rewardSummary} on ${top.card.shortName}.'
        : secondValue == 0
            ? 'Earns ${top.rewardSummary} while other active cards earn ₹0 here.'
            : 'Earns ₹${diff.toStringAsFixed(2)} more than ${estimates[1].card.shortName}.';

    return RewardRecommendation(
      recommendedCard: top.card,
      estimates: estimates,
      verdictTitle: 'Use ${top.card.name} Card',
      verdictSubtitle: subtitle,
      savingsDifferenceInr: diff,
    );
  }

  CardRewardEstimate _evaluateCard({
    required CreditCardRuleConfig card,
    required double amount,
    required MerchantCategory category,
    required PaymentMode paymentMode,
    required bool hasCrossedThreshold,
    required bool isBirthdaySpend,
  }) {
    if (card.excludedPaymentModes.contains(paymentMode.name)) {
      return CardRewardEstimate(
        card: card,
        rewardValueInr: 0,
        effectiveRatePercent: 0,
        rewardSummary:
            paymentMode == PaymentMode.upi ? 'Not applicable on UPI' : '0% (Excluded)',
        rewardPoints: card.rewardType == RewardModelType.rewardPoints ? 0 : null,
        isExcluded: true,
        reason:
            '${paymentMode.label} transactions are excluded on ${card.shortName}.',
      );
    }

    if (card.excludedCategories.contains(category.name)) {
      return CardRewardEstimate(
        card: card,
        rewardValueInr: 0,
        effectiveRatePercent: 0,
        rewardSummary: card.rewardType == RewardModelType.rewardPoints
            ? '0 RP (Excluded)'
            : '0% (Excluded)',
        rewardPoints: card.rewardType == RewardModelType.rewardPoints ? 0 : null,
        isExcluded: true,
        reason: '${category.label} is excluded on ${card.shortName}.',
      );
    }

    if (card.rewardType == RewardModelType.cashbackPercent) {
      final rate = card.categoryRates[category.name] ?? card.baseRate;
      final raw = amount * (rate / 100.0);
      final cap = card.quarterlyCapsInr[category.name];
      final capped = cap != null ? math.min(raw, cap) : raw;
      final isCapped = cap != null && raw > cap;

      return CardRewardEstimate(
        card: card,
        rewardValueInr: capped,
        effectiveRatePercent: amount > 0 ? (capped / amount) * 100 : rate,
        rewardSummary: '${_fmtRate(rate)}% Cashback',
        isExcluded: false,
        reason: card.categoryRates.containsKey(category.name)
            ? '${category.label} earns accelerated ${_fmtRate(rate)}% cashback.'
            : 'Standard eligible spends earn ${_fmtRate(rate)}% cashback.',
        capNote: cap == null
            ? null
            : isCapped
                ? 'Capped at ₹${cap.toStringAsFixed(0)} per statement quarter.'
                : 'Subject to ₹${cap.toStringAsFixed(0)} quarterly cap.',
      );
    }

    // Reward points card model (e.g., IDFC FIRST Select)
    final block = card.spendBlockInr > 0 ? card.spendBlockInr : 100.0;
    final ptValue = card.pointValueInr;

    // Fixed category multiplier override (e.g., 1X utilities, 3X education)
    if (card.categoryRates.containsKey(category.name) &&
        card.thresholdExcludedCategories.contains(category.name)) {
      final mult = card.categoryRates[category.name]!;
      final points = ((amount / block).floor() * mult).round();
      final valueInr = points * ptValue;
      final effective = amount > 0 ? (valueInr / amount) * 100 : 0.0;
      return CardRewardEstimate(
        card: card,
        rewardValueInr: valueInr,
        effectiveRatePercent: effective,
        rewardSummary: '${_fmtRate(mult)}X ($points RP)',
        rewardPoints: points,
        isExcluded: false,
        reason:
            'Earns ${_fmtRate(mult)}X (${_fmtRate(mult)} RP per ₹${block.toStringAsFixed(0)}, 1 RP = ₹$ptValue).',
      );
    }

    final threshold = card.thresholdAmountInr;
    final aboveMult = card.aboveThresholdRate;
    final bdayMult = card.birthdayRate;
    final baseMult = card.categoryRates[category.name] ?? card.baseRate;

    if (isBirthdaySpend && bdayMult != null) {
      final points = ((amount / block).floor() * bdayMult).round();
      final valueInr = points * ptValue;
      return CardRewardEstimate(
        card: card,
        rewardValueInr: valueInr,
        effectiveRatePercent: amount > 0 ? (valueInr / amount) * 100 : 0.0,
        rewardSummary: '${_fmtRate(bdayMult)}X ($points RP)',
        rewardPoints: points,
        isExcluded: false,
        reason:
            'Birthday spend earns ${_fmtRate(bdayMult)}X (${_fmtRate(bdayMult)} RP per ₹${block.toStringAsFixed(0)}).',
      );
    }

    if (hasCrossedThreshold && aboveMult != null) {
      final points = ((amount / block).floor() * aboveMult).round();
      final valueInr = points * ptValue;
      return CardRewardEstimate(
        card: card,
        rewardValueInr: valueInr,
        effectiveRatePercent: amount > 0 ? (valueInr / amount) * 100 : 0.0,
        rewardSummary: '${_fmtRate(aboveMult)}X ($points RP)',
        rewardPoints: points,
        isExcluded: false,
        reason:
            'Incremental spend above ₹${threshold?.toStringAsFixed(0) ?? ''} earns ${_fmtRate(aboveMult)}X.',
      );
    }

    if (threshold != null && aboveMult != null && amount > threshold) {
      final baseBlocks = (threshold / block).floor();
      final extraAmount = amount - threshold;
      final extraBlocks = (extraAmount / block).floor();
      final points =
          (baseBlocks * baseMult).round() + (extraBlocks * aboveMult).round();
      final valueInr = points * ptValue;
      return CardRewardEstimate(
        card: card,
        rewardValueInr: valueInr,
        effectiveRatePercent: amount > 0 ? (valueInr / amount) * 100 : 0.0,
        rewardSummary:
            '${_fmtRate(baseMult)}X + ${_fmtRate(aboveMult)}X ($points RP)',
        rewardPoints: points,
        isExcluded: false,
        reason:
            'First ₹${threshold.toStringAsFixed(0)} earns ${_fmtRate(baseMult)}X; remaining ₹${extraAmount.toStringAsFixed(0)} earns ${_fmtRate(aboveMult)}X.',
      );
    }

    final points = ((amount / block).floor() * baseMult).round();
    final valueInr = points * ptValue;
    return CardRewardEstimate(
      card: card,
      rewardValueInr: valueInr,
      effectiveRatePercent: amount > 0 ? (valueInr / amount) * 100 : 0.0,
      rewardSummary: '${_fmtRate(baseMult)}X ($points RP)',
      rewardPoints: points,
      isExcluded: false,
      reason:
          'Earns ${_fmtRate(baseMult)}X (${_fmtRate(baseMult)} RP per ₹${block.toStringAsFixed(0)}, 1 RP = ₹$ptValue).',
      capNote: threshold != null && aboveMult != null
          ? 'Unlocks ${_fmtRate(aboveMult)}X once monthly cycle spends cross ₹${threshold.toStringAsFixed(0)}.'
          : null,
    );
  }

  String _fmtRate(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
}
