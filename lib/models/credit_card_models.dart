import 'package:flutter/material.dart';

/// Merchant categories used to evaluate credit card rewards.
enum MerchantCategory {
  flipkart(
    label: 'Flipkart (App / Website)',
    icon: Icons.shopping_bag_rounded,
  ),
  amazon(
    label: 'Amazon (App / Website)',
    icon: Icons.shopping_cart_rounded,
  ),
  myntra(
    label: 'Myntra',
    icon: Icons.checkroom_rounded,
  ),
  cleartrip(
    label: 'Cleartrip',
    icon: Icons.flight_takeoff_rounded,
  ),
  preferredPartners(
    label: 'Preferred Partners (Swiggy, Uber, PVR, Cult.fit)',
    icon: Icons.star_rounded,
  ),
  generalOnline(
    label: 'General Online Shopping',
    icon: Icons.public_rounded,
  ),
  diningAndGroceries(
    label: 'Dining & Groceries',
    icon: Icons.restaurant_rounded,
  ),
  offlineRetail(
    label: 'Offline Retail / Store POS',
    icon: Icons.storefront_rounded,
  ),
  travelAndHotels(
    label: 'Travel & Hotels',
    icon: Icons.hotel_rounded,
  ),
  utilities(
    label: 'Bills & Utilities (Electricity, Gas, Water)',
    icon: Icons.bolt_rounded,
  ),
  telecom(
    label: 'Telecom (Mobile / Broadband)',
    icon: Icons.wifi_rounded,
  ),
  insurance(
    label: 'Insurance Premium',
    icon: Icons.verified_user_rounded,
  ),
  railwayAndFastag(
    label: 'Railway & FASTag',
    icon: Icons.train_rounded,
  ),
  educationAndGovt(
    label: 'Education & Govt Services',
    icon: Icons.school_rounded,
  ),
  walletLoad(
    label: 'Wallet Load',
    icon: Icons.account_balance_wallet_rounded,
  ),
  fuel(
    label: 'Fuel / Petrol Pump',
    icon: Icons.local_gas_station_rounded,
  ),
  rent(
    label: 'Rent / Property',
    icon: Icons.home_work_rounded,
  ),
  goldAndJewelry(
    label: 'Gold & Jewelry',
    icon: Icons.diamond_rounded,
  ),
  giftCards(
    label: 'Gift Cards',
    icon: Icons.card_giftcard_rounded,
  );

  const MerchantCategory({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

/// Payment mode selected by the user.
enum PaymentMode {
  online(
    label: 'Online / App',
    icon: Icons.devices_rounded,
  ),
  cardSwipe(
    label: 'Card Swipe / Tap (POS)',
    icon: Icons.credit_card_rounded,
  ),
  upi(
    label: 'UPI',
    icon: Icons.qr_code_scanner_rounded,
  ),
  emi(
    label: 'EMI',
    icon: Icons.calendar_month_rounded,
  );

  const PaymentMode({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

/// Whether a card earns direct percentage cashback or multiplier reward points.
enum RewardModelType {
  cashbackPercent,
  rewardPoints;

  static RewardModelType fromString(String? value) {
    return tryParse(value) ?? RewardModelType.cashbackPercent;
  }

  static RewardModelType? tryParse(String? value) {
    if (value == 'rewardPoints' || value == 'points') {
      return RewardModelType.rewardPoints;
    }
    if (value == 'cashbackPercent' || value == 'cashback') {
      return RewardModelType.cashbackPercent;
    }
    return null;
  }
}

/// Data-driven credit card reward rule configuration.
/// Supports both built-in cards and user-imported cards via AI JSON prompt.
class CreditCardRuleConfig {
  const CreditCardRuleConfig({
    required this.id,
    required this.name,
    required this.shortName,
    this.tagline = 'Credit Card',
    this.accentColorValue = 0xFF4F46E5,
    this.isEnabled = true,
    this.isBuiltIn = false,
    this.rewardType = RewardModelType.cashbackPercent,
    this.baseRate = 1.0,
    this.spendBlockInr = 100.0,
    this.pointValueInr = 1.0,
    this.categoryRates = const {},
    this.quarterlyCapsInr = const {},
    this.excludedCategories = const [],
    this.excludedPaymentModes = const ['emi'],
    this.thresholdAmountInr,
    this.aboveThresholdRate,
    this.birthdayRate,
    this.thresholdExcludedCategories = const [],
    this.notes = '',
  });

  final String id;
  final String name;
  final String shortName;
  final String tagline;
  final int accentColorValue;
  final bool isEnabled;
  final bool isBuiltIn;
  final RewardModelType rewardType;

  /// For [cashbackPercent]: percentage (e.g. `1.0` = 1%).
  /// For [rewardPoints]: multiplier/points per [spendBlockInr] (e.g. `3.0` = 3X).
  final double baseRate;
  final double spendBlockInr;
  final double pointValueInr;

  /// Overrides keyed by [MerchantCategory.name].
  final Map<String, double> categoryRates;

  /// Optional per-category reward caps in INR keyed by [MerchantCategory.name].
  final Map<String, double> quarterlyCapsInr;

  /// [MerchantCategory.name] values earning 0 rewards.
  final List<String> excludedCategories;

  /// [PaymentMode.name] values earning 0 rewards.
  final List<String> excludedPaymentModes;

  /// Optional monthly spend threshold (e.g. ₹20,000 on IDFC Select).
  final double? thresholdAmountInr;
  final double? aboveThresholdRate;
  final double? birthdayRate;
  final List<String> thresholdExcludedCategories;
  final String notes;

  Color get accentColor => Color(accentColorValue);

  CreditCardRuleConfig copyWith({
    String? id,
    String? name,
    String? shortName,
    String? tagline,
    int? accentColorValue,
    bool? isEnabled,
    bool? isBuiltIn,
    RewardModelType? rewardType,
    double? baseRate,
    double? spendBlockInr,
    double? pointValueInr,
    Map<String, double>? categoryRates,
    Map<String, double>? quarterlyCapsInr,
    List<String>? excludedCategories,
    List<String>? excludedPaymentModes,
    double? thresholdAmountInr,
    double? aboveThresholdRate,
    double? birthdayRate,
    List<String>? thresholdExcludedCategories,
    String? notes,
  }) {
    return CreditCardRuleConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      shortName: shortName ?? this.shortName,
      tagline: tagline ?? this.tagline,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      isEnabled: isEnabled ?? this.isEnabled,
      isBuiltIn: isBuiltIn ?? this.isBuiltIn,
      rewardType: rewardType ?? this.rewardType,
      baseRate: baseRate ?? this.baseRate,
      spendBlockInr: spendBlockInr ?? this.spendBlockInr,
      pointValueInr: pointValueInr ?? this.pointValueInr,
      categoryRates: categoryRates ?? this.categoryRates,
      quarterlyCapsInr: quarterlyCapsInr ?? this.quarterlyCapsInr,
      excludedCategories: excludedCategories ?? this.excludedCategories,
      excludedPaymentModes: excludedPaymentModes ?? this.excludedPaymentModes,
      thresholdAmountInr: thresholdAmountInr ?? this.thresholdAmountInr,
      aboveThresholdRate: aboveThresholdRate ?? this.aboveThresholdRate,
      birthdayRate: birthdayRate ?? this.birthdayRate,
      thresholdExcludedCategories:
          thresholdExcludedCategories ?? this.thresholdExcludedCategories,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'shortName': shortName,
        'tagline': tagline,
        'accentColorValue': accentColorValue,
        'isEnabled': isEnabled,
        'isBuiltIn': isBuiltIn,
        'rewardType': rewardType.name,
        'baseRate': baseRate,
        'spendBlockInr': spendBlockInr,
        'pointValueInr': pointValueInr,
        'categoryRates': categoryRates,
        'quarterlyCapsInr': quarterlyCapsInr,
        'excludedCategories': excludedCategories,
        'excludedPaymentModes': excludedPaymentModes,
        if (thresholdAmountInr != null)
          'thresholdAmountInr': thresholdAmountInr,
        if (aboveThresholdRate != null)
          'aboveThresholdRate': aboveThresholdRate,
        if (birthdayRate != null) 'birthdayRate': birthdayRate,
        if (thresholdExcludedCategories.isNotEmpty)
          'thresholdExcludedCategories': thresholdExcludedCategories,
        if (notes.isNotEmpty) 'notes': notes,
      };

  factory CreditCardRuleConfig.fromJson(Map<String, dynamic> json) {
    final rawRates = (json['categoryRates'] as Map<String, dynamic>?) ?? {};
    final parsedRates = <String, double>{
      for (final e in rawRates.entries)
        e.key: (e.value as num?)?.toDouble() ?? 0.0,
    };

    final rawCaps = (json['quarterlyCapsInr'] as Map<String, dynamic>?) ?? {};
    final parsedCaps = <String, double>{
      for (final e in rawCaps.entries)
        e.key: (e.value as num?)?.toDouble() ?? 0.0,
    };

    return CreditCardRuleConfig(
      id: json['id'] as String? ??
          'card_${DateTime.now().millisecondsSinceEpoch}',
      name: json['name'] as String? ?? 'Custom Card',
      shortName: json['shortName'] as String? ??
          json['name'] as String? ??
          'Custom',
      tagline: json['tagline'] as String? ?? 'Credit Card',
      accentColorValue:
          (json['accentColorValue'] as num?)?.toInt() ?? 0xFF4F46E5,
      isEnabled: json['isEnabled'] as bool? ?? true,
      isBuiltIn: json['isBuiltIn'] as bool? ?? false,
      rewardType: RewardModelType.fromString(json['rewardType'] as String?),
      baseRate: (json['baseRate'] as num?)?.toDouble() ?? 1.0,
      spendBlockInr: (json['spendBlockInr'] as num?)?.toDouble() ?? 100.0,
      pointValueInr: (json['pointValueInr'] as num?)?.toDouble() ?? 1.0,
      categoryRates: parsedRates,
      quarterlyCapsInr: parsedCaps,
      excludedCategories: ((json['excludedCategories'] as List<dynamic>?) ?? [])
          .map((e) => e.toString())
          .toList(),
      excludedPaymentModes:
          ((json['excludedPaymentModes'] as List<dynamic>?) ?? ['emi'])
              .map((e) => e.toString())
              .toList(),
      thresholdAmountInr: (json['thresholdAmountInr'] as num?)?.toDouble(),
      aboveThresholdRate: (json['aboveThresholdRate'] as num?)?.toDouble(),
      birthdayRate: (json['birthdayRate'] as num?)?.toDouble(),
      thresholdExcludedCategories:
          ((json['thresholdExcludedCategories'] as List<dynamic>?) ?? [])
              .map((e) => e.toString())
              .toList(),
      notes: json['notes'] as String? ?? '',
    );
  }
}

/// Built-in default cards shipped with the app.
List<CreditCardRuleConfig> defaultCreditCards() => const [
      CreditCardRuleConfig(
        id: 'axis_flipkart',
        name: 'Axis Bank Flipkart',
        shortName: 'Axis Flipkart',
        tagline: 'Cashback Credit Card',
        accentColorValue: 0xFF97144D,
        isEnabled: true,
        isBuiltIn: true,
        rewardType: RewardModelType.cashbackPercent,
        baseRate: 1.0,
        categoryRates: {
          'myntra': 7.5,
          'flipkart': 5.0,
          'cleartrip': 5.0,
          'preferredPartners': 4.0,
        },
        quarterlyCapsInr: {
          'myntra': 4000.0,
          'flipkart': 4000.0,
          'cleartrip': 4000.0,
        },
        excludedCategories: [
          'utilities',
          'telecom',
          'insurance',
          'railwayAndFastag',
          'educationAndGovt',
          'walletLoad',
          'fuel',
          'rent',
          'goldAndJewelry',
          'giftCards',
        ],
        excludedPaymentModes: ['emi', 'upi'],
      ),
      CreditCardRuleConfig(
        id: 'idfc_select',
        name: 'IDFC FIRST Select',
        shortName: 'IDFC Select',
        tagline: 'Reward Points Credit Card',
        accentColorValue: 0xFF9D1D27,
        isEnabled: true,
        isBuiltIn: true,
        rewardType: RewardModelType.rewardPoints,
        baseRate: 3.0,
        spendBlockInr: 150.0,
        pointValueInr: 0.25,
        categoryRates: {
          'utilities': 1.0,
          'telecom': 1.0,
          'insurance': 1.0,
          'railwayAndFastag': 1.0,
          'educationAndGovt': 3.0,
          'walletLoad': 3.0,
        },
        excludedCategories: ['fuel', 'rent'],
        excludedPaymentModes: ['emi'],
        thresholdAmountInr: 20000.0,
        aboveThresholdRate: 10.0,
        birthdayRate: 10.0,
        thresholdExcludedCategories: [
          'utilities',
          'telecom',
          'insurance',
          'railwayAndFastag',
          'educationAndGovt',
          'walletLoad',
        ],
      ),
      CreditCardRuleConfig(
        id: 'amazon_pay_icici',
        name: 'Amazon Pay ICICI',
        shortName: 'Amazon Pay',
        tagline: 'Cashback Credit Card',
        accentColorValue: 0xFF146EB4,
        isEnabled: true,
        isBuiltIn: true,
        rewardType: RewardModelType.cashbackPercent,
        baseRate: 1.0,
        categoryRates: {
          'amazon': 5.0,
          'utilities': 2.0,
          'telecom': 2.0,
          'insurance': 2.0,
        },
        excludedCategories: [
          'fuel',
          'rent',
          'goldAndJewelry',
          'giftCards',
        ],
        excludedPaymentModes: ['emi', 'upi'],
      ),
    ];

/// Reward calculation output for a single credit card.
class CardRewardEstimate {
  const CardRewardEstimate({
    required this.card,
    required this.rewardValueInr,
    required this.effectiveRatePercent,
    required this.rewardSummary,
    required this.isExcluded,
    required this.reason,
    this.rewardPoints,
    this.capNote,
  });

  final CreditCardRuleConfig card;
  final double rewardValueInr;
  final double effectiveRatePercent;
  final String rewardSummary;
  final int? rewardPoints;
  final bool isExcluded;
  final String reason;
  final String? capNote;
}

/// Final recommendation comparing all enabled credit cards.
class RewardRecommendation {
  const RewardRecommendation({
    required this.recommendedCard,
    required this.estimates,
    required this.verdictTitle,
    required this.verdictSubtitle,
    required this.savingsDifferenceInr,
  });

  /// Null when neither card earns any rewards or no cards are enabled.
  final CreditCardRuleConfig? recommendedCard;
  final List<CardRewardEstimate> estimates;
  final String verdictTitle;
  final String verdictSubtitle;
  final double savingsDifferenceInr;
}
