import 'package:flutter/material.dart';

/// How a category or subcategory carries forward across months.
enum RecurrenceRule {
  monthly(id: 'monthly', label: 'Monthly (Carry forward)'),
  alternateMonth(id: 'alternate_month', label: 'Alternate month'),
  oneTime(id: 'one_time', label: 'One-time (No carry forward)');

  const RecurrenceRule({
    required this.id,
    required this.label,
  });

  final String id;
  final String label;

  static RecurrenceRule fromId(String? id) {
    return RecurrenceRule.values.firstWhere(
      (r) => r.id == id,
      orElse: () => RecurrenceRule.monthly,
    );
  }
}

/// Whether a category represents a true living/debt expense or money set aside as savings.
enum CategoryType {
  expense(id: 'expense', label: 'Expense'),
  savings(id: 'savings', label: 'Savings');

  const CategoryType({
    required this.id,
    required this.label,
  });

  final String id;
  final String label;

  static CategoryType fromId(String? id) {
    return CategoryType.values.firstWhere(
      (t) => t.id == id,
      orElse: () => CategoryType.expense,
    );
  }

  /// Auto-classifies legacy categories missing an explicit `categoryType`.
  static CategoryType inferFrom({
    required String id,
    required String label,
    String iconKey = '',
  }) {
    final normId = id.trim().toLowerCase();
    final normLabel = label.trim().toLowerCase();
    if (normId == 'savings' || iconKey == 'savings') {
      return CategoryType.savings;
    }
    const keywords = ['saving', 'invest', 'sip', 'ppf', 'elss', 'nps'];
    if (keywords.any((k) => normId.contains(k) || normLabel.contains(k))) {
      return CategoryType.savings;
    }
    return CategoryType.expense;
  }
}

/// Tree-shakeable icon registry for configurable expense categories.
const Map<String, IconData> expenseIconRegistry = {
  'emi': Icons.account_balance_rounded,
  'prepayment': Icons.fast_forward_rounded,
  'savings': Icons.savings_rounded,
  'bills': Icons.receipt_long_rounded,
  'living': Icons.shopping_basket_rounded,
  'health': Icons.health_and_safety_rounded,
  'others': Icons.category_rounded,
  'shopping': Icons.shopping_bag_rounded,
  'travel': Icons.flight_takeoff_rounded,
  'education': Icons.school_rounded,
  'entertainment': Icons.movie_rounded,
  'subscriptions': Icons.subscriptions_rounded,
};

IconData resolveExpenseIcon(String iconKey) {
  return expenseIconRegistry[iconKey] ?? Icons.category_rounded;
}

/// Curated color options for custom categories.
const List<int> expenseColorPalette = [
  0xFFF43F5E, // Rose
  0xFF06B6D4, // Cyan
  0xFF10B981, // Emerald
  0xFFF59E0B, // Amber
  0xFF3B82F6, // Blue
  0xFF8B5CF6, // Violet
  0xFF64748B, // Slate
  0xFFEC4899, // Pink
  0xFF14B8A6, // Teal
];

/// Configurable subcategory inside a [CategoryConfig].
class SubcategoryConfig {
  const SubcategoryConfig({
    required this.id,
    required this.label,
    this.recurrence = RecurrenceRule.monthly,
  });

  final String id;
  final String label;
  final RecurrenceRule recurrence;

  SubcategoryConfig copyWith({
    String? id,
    String? label,
    RecurrenceRule? recurrence,
  }) {
    return SubcategoryConfig(
      id: id ?? this.id,
      label: label ?? this.label,
      recurrence: recurrence ?? this.recurrence,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'recurrence': recurrence.id,
      };

  factory SubcategoryConfig.fromJson(Map<String, dynamic> json) {
    return SubcategoryConfig(
      id: json['id'] as String? ?? 'sub',
      label: json['label'] as String? ?? 'Subcategory',
      recurrence: RecurrenceRule.fromId(json['recurrence'] as String?),
    );
  }
}

/// Configurable expense category in the user's personal template.
class CategoryConfig {
  const CategoryConfig({
    required this.id,
    required this.label,
    required this.subtitle,
    this.iconKey = 'others',
    this.colorValue = 0xFF64748B,
    this.recurrence = RecurrenceRule.monthly,
    this.categoryType = CategoryType.expense,
    this.dueDayOfMonth,
    this.subcategories = const [],
  });

  final String id;
  final String label;
  final String subtitle;
  final String iconKey;
  final int colorValue;
  final RecurrenceRule recurrence;
  final CategoryType categoryType;

  /// Optional day-of-month due date (`1..31`), clamped cleanly for shorter months.
  final int? dueDayOfMonth;
  final List<SubcategoryConfig> subcategories;

  IconData get icon => resolveExpenseIcon(iconKey);
  Color get color => Color(colorValue);
  bool get isSavings => categoryType == CategoryType.savings;

  CategoryConfig copyWith({
    String? id,
    String? label,
    String? subtitle,
    String? iconKey,
    int? colorValue,
    RecurrenceRule? recurrence,
    CategoryType? categoryType,
    int? dueDayOfMonth,
    bool clearDueDay = false,
    List<SubcategoryConfig>? subcategories,
  }) {
    return CategoryConfig(
      id: id ?? this.id,
      label: label ?? this.label,
      subtitle: subtitle ?? this.subtitle,
      iconKey: iconKey ?? this.iconKey,
      colorValue: colorValue ?? this.colorValue,
      recurrence: recurrence ?? this.recurrence,
      categoryType: categoryType ?? this.categoryType,
      dueDayOfMonth:
          clearDueDay ? null : (dueDayOfMonth ?? this.dueDayOfMonth),
      subcategories: subcategories ?? this.subcategories,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'subtitle': subtitle,
        'iconKey': iconKey,
        'colorValue': colorValue,
        'recurrence': recurrence.id,
        'categoryType': categoryType.id,
        if (dueDayOfMonth != null) 'dueDayOfMonth': dueDayOfMonth,
        if (subcategories.isNotEmpty)
          'subcategories': subcategories.map((s) => s.toJson()).toList(),
      };

  factory CategoryConfig.fromJson(Map<String, dynamic> json) {
    final rawSubsField = json['subcategories'];
    if (rawSubsField != null && rawSubsField is! List) {
      throw const FormatException('Category subcategories must be a list.');
    }
    final rawSubs = (rawSubsField as List<dynamic>?) ?? const [];
    final parsedSubs = <SubcategoryConfig>[];
    for (final entry in rawSubs) {
      if (entry is! Map<String, dynamic>) {
        throw const FormatException('Each subcategory must be a JSON object.');
      }
      parsedSubs.add(SubcategoryConfig.fromJson(entry));
    }
    final rawDue = json['dueDayOfMonth'];
    if (rawDue != null && (rawDue is! num || !rawDue.isFinite)) {
      throw const FormatException('dueDayOfMonth must be a number (1..31).');
    }
    final dueDay = rawDue?.toInt().clamp(1, 31);

    final id = json['id'] as String? ?? 'others';
    final label = json['label'] as String? ?? 'Category';
    final iconKey = json['iconKey'] as String? ?? 'others';
    final rawType = json['categoryType'] as String?;
    final categoryType = rawType != null
        ? CategoryType.fromId(rawType)
        : CategoryType.inferFrom(id: id, label: label, iconKey: iconKey);

    return CategoryConfig(
      id: id,
      label: label,
      subtitle: json['subtitle'] as String? ?? '',
      iconKey: iconKey,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF64748B,
      recurrence: RecurrenceRule.fromId(json['recurrence'] as String?),
      categoryType: categoryType,
      dueDayOfMonth: dueDay,
      subcategories: parsedSubs,
    );
  }
}

/// Default starter template shipped for all users (and matching the personalized setup).
List<CategoryConfig> defaultExpenseTemplate() => const [
      CategoryConfig(
        id: 'emi',
        label: 'EMI',
        subtitle: 'Loans, credit card EMIs & installments',
        iconKey: 'emi',
        colorValue: 0xFFF43F5E,
        recurrence: RecurrenceRule.monthly,
        subcategories: [
          SubcategoryConfig(id: 'house_loan', label: 'House loan'),
          SubcategoryConfig(id: 'gold_loan', label: 'Gold loan'),
          SubcategoryConfig(id: 'cc_bill', label: 'CC bill'),
        ],
      ),
      CategoryConfig(
        id: 'prepayment',
        label: 'Prepayment',
        subtitle: 'One-time house or gold loan prepayments',
        iconKey: 'prepayment',
        colorValue: 0xFF06B6D4,
        recurrence: RecurrenceRule.oneTime,
        subcategories: [
          SubcategoryConfig(
            id: 'house',
            label: 'House',
            recurrence: RecurrenceRule.oneTime,
          ),
          SubcategoryConfig(
            id: 'gold',
            label: 'Gold',
            recurrence: RecurrenceRule.oneTime,
          ),
        ],
      ),
      CategoryConfig(
        id: 'savings',
        label: 'Savings',
        subtitle: 'SIPs, RD, emergency fund & investments',
        iconKey: 'savings',
        colorValue: 0xFF10B981,
        recurrence: RecurrenceRule.monthly,
        categoryType: CategoryType.savings,
        subcategories: [
          SubcategoryConfig(id: 'mf', label: 'MF'),
          SubcategoryConfig(id: 'elss', label: 'ELSS'),
          SubcategoryConfig(id: 'nps', label: 'NPS'),
          SubcategoryConfig(id: 'rd', label: 'RD'),
          SubcategoryConfig(id: 'chit_fund', label: 'Chit fund'),
          SubcategoryConfig(id: 'gold', label: 'Gold'),
        ],
      ),
      CategoryConfig(
        id: 'bills_utilities',
        label: 'Bills & utilities',
        subtitle: 'Electricity, water, internet, mobile & gas',
        iconKey: 'bills',
        colorValue: 0xFFF59E0B,
        recurrence: RecurrenceRule.monthly,
        subcategories: [
          SubcategoryConfig(
            id: 'house_maintenance',
            label: 'House maintenance',
            recurrence: RecurrenceRule.monthly,
          ),
          SubcategoryConfig(
            id: 'eb_bill',
            label: 'EB bill',
            recurrence: RecurrenceRule.alternateMonth,
          ),
          SubcategoryConfig(
            id: 'gas_bill',
            label: 'Gas bill',
            recurrence: RecurrenceRule.monthly,
          ),
          SubcategoryConfig(
            id: 'fuel',
            label: 'Fuel',
            recurrence: RecurrenceRule.oneTime,
          ),
        ],
      ),
      CategoryConfig(
        id: 'living_groceries',
        label: 'Living & Groceries',
        subtitle: 'Rent, groceries, food & daily essentials',
        iconKey: 'living',
        colorValue: 0xFF3B82F6,
        recurrence: RecurrenceRule.monthly,
        subcategories: [
          SubcategoryConfig(
            id: 'grocery',
            label: 'Grocery',
            recurrence: RecurrenceRule.monthly,
          ),
          SubcategoryConfig(
            id: 'parents',
            label: 'Parents',
            recurrence: RecurrenceRule.monthly,
          ),
          SubcategoryConfig(
            id: 'others',
            label: 'Others',
            recurrence: RecurrenceRule.oneTime,
          ),
        ],
      ),
      CategoryConfig(
        id: 'health_insurance',
        label: 'Health & Insurance',
        subtitle: 'Medical, pharmacy & insurance premiums',
        iconKey: 'health',
        colorValue: 0xFF8B5CF6,
        recurrence: RecurrenceRule.monthly,
      ),
      CategoryConfig(
        id: 'others',
        label: 'Others',
        subtitle: 'Shopping, travel, leisure & miscellaneous',
        iconKey: 'others',
        colorValue: 0xFF64748B,
        recurrence: RecurrenceRule.monthly,
      ),
    ];

/// A single category row in a monthly expense checklist snapshot.
class CategoryExpenseItem {
  const CategoryExpenseItem({
    required this.categoryId,
    this.label = '',
    this.subtitle = '',
    this.iconKey = 'others',
    this.colorValue = 0xFF64748B,
    this.categoryType = CategoryType.expense,
    this.dueDayOfMonth,
    this.amount = 0,
    this.isChecked = false,
    this.subAmounts = const {},
    this.subcategories = const [],
  });

  factory CategoryExpenseItem.fromConfig(
    CategoryConfig config, {
    double amount = 0,
    bool isChecked = false,
    Map<String, double> subAmounts = const {},
  }) {
    return CategoryExpenseItem(
      categoryId: config.id,
      label: config.label,
      subtitle: config.subtitle,
      iconKey: config.iconKey,
      colorValue: config.colorValue,
      categoryType: config.categoryType,
      dueDayOfMonth: config.dueDayOfMonth,
      amount: amount,
      isChecked: isChecked,
      subAmounts: subAmounts,
      subcategories: config.subcategories,
    );
  }

  final String categoryId;
  final String label;
  final String subtitle;
  final String iconKey;
  final int colorValue;
  final CategoryType categoryType;
  final int? dueDayOfMonth;
  final double amount;
  final bool isChecked;
  final Map<String, double> subAmounts;
  final List<SubcategoryConfig> subcategories;

  IconData get icon => resolveExpenseIcon(iconKey);
  Color get color => Color(colorValue);
  bool get isSavings => categoryType == CategoryType.savings;

  CategoryExpenseItem copyWith({
    String? categoryId,
    String? label,
    String? subtitle,
    String? iconKey,
    int? colorValue,
    CategoryType? categoryType,
    int? dueDayOfMonth,
    bool clearDueDay = false,
    double? amount,
    bool? isChecked,
    Map<String, double>? subAmounts,
    List<SubcategoryConfig>? subcategories,
  }) {
    return CategoryExpenseItem(
      categoryId: categoryId ?? this.categoryId,
      label: label ?? this.label,
      subtitle: subtitle ?? this.subtitle,
      iconKey: iconKey ?? this.iconKey,
      colorValue: colorValue ?? this.colorValue,
      categoryType: categoryType ?? this.categoryType,
      dueDayOfMonth:
          clearDueDay ? null : (dueDayOfMonth ?? this.dueDayOfMonth),
      amount: amount ?? this.amount,
      isChecked: isChecked ?? this.isChecked,
      subAmounts: subAmounts ?? this.subAmounts,
      subcategories: subcategories ?? this.subcategories,
    );
  }

  Map<String, dynamic> toJson() => {
        'categoryId': categoryId,
        'label': label,
        'subtitle': subtitle,
        'iconKey': iconKey,
        'colorValue': colorValue,
        'categoryType': categoryType.id,
        if (dueDayOfMonth != null) 'dueDayOfMonth': dueDayOfMonth,
        'amount': amount,
        'isChecked': isChecked,
        if (subAmounts.isNotEmpty) 'subAmounts': subAmounts,
        if (subcategories.isNotEmpty)
          'subcategories': subcategories.map((s) => s.toJson()).toList(),
      };

  factory CategoryExpenseItem.fromJson(Map<String, dynamic> json) {
    final id = json['categoryId'] as String? ?? 'others';
    final fallback = defaultExpenseTemplate().firstWhere(
      (c) => c.id == id,
      orElse: () => CategoryConfig(
        id: id,
        label: json['label'] as String? ?? id,
        subtitle: json['subtitle'] as String? ?? '',
        categoryType: CategoryType.inferFrom(
          id: id,
          label: json['label'] as String? ?? id,
          iconKey: json['iconKey'] as String? ?? '',
        ),
      ),
    );

    final rawSubField = json['subAmounts'];
    if (rawSubField != null && rawSubField is! Map<String, dynamic>) {
      throw const FormatException('subAmounts must be a JSON object.');
    }
    final rawSub = rawSubField as Map<String, dynamic>?;
    final parsedSub = <String, double>{};
    if (rawSub != null) {
      for (final entry in rawSub.entries) {
        final val = (entry.value as num?)?.toDouble() ?? 0.0;
        if (val > 0) parsedSub[entry.key] = val;
      }
    }

    final rawSubConfigsField = json['subcategories'];
    if (rawSubConfigsField != null && rawSubConfigsField is! List) {
      throw const FormatException('Item subcategories must be a list.');
    }
    final rawSubConfigs = rawSubConfigsField as List<dynamic>?;
    final parsedSubConfigs = <SubcategoryConfig>[];
    if (rawSubConfigs != null) {
      for (final entry in rawSubConfigs) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException('Each subcategory must be a JSON object.');
        }
        parsedSubConfigs.add(SubcategoryConfig.fromJson(entry));
      }
    }

    final rawDue = json['dueDayOfMonth'];
    if (rawDue != null && (rawDue is! num || !rawDue.isFinite)) {
      throw const FormatException('dueDayOfMonth must be a number (1..31).');
    }
    final dueDay = rawDue?.toInt().clamp(1, 31);

    final resolvedLabel = (json['label'] as String?)?.isNotEmpty == true
        ? json['label'] as String
        : fallback.label;
    final resolvedIconKey = json['iconKey'] as String? ?? fallback.iconKey;
    final rawType = json['categoryType'] as String?;
    final resolvedType = rawType != null
        ? CategoryType.fromId(rawType)
        : (json['iconKey'] != null || json['label'] != null
            ? CategoryType.inferFrom(
                id: id,
                label: resolvedLabel,
                iconKey: resolvedIconKey,
              )
            : fallback.categoryType);

    return CategoryExpenseItem(
      categoryId: id,
      label: resolvedLabel,
      subtitle: (json['subtitle'] as String?)?.isNotEmpty == true
          ? json['subtitle'] as String
          : fallback.subtitle,
      iconKey: resolvedIconKey,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? fallback.colorValue,
      categoryType: resolvedType,
      dueDayOfMonth: dueDay,
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      isChecked: json['isChecked'] as bool? ?? false,
      subAmounts: parsedSub,
      subcategories:
          rawSubConfigs != null ? parsedSubConfigs : fallback.subcategories,
    );
  }
}

/// Default subcategories for additional monthly income sources.
const List<({String id, String label})> defaultAdditionalIncomeSubcategories = [
  (id: 'stock_profit', label: 'Stock Profit'),
  (id: 'dividend', label: 'Dividend'),
  (id: 'bonus', label: 'Bonus'),
  (id: 'freelance', label: 'Freelance'),
  (id: 'other_income', label: 'Other'),
];

/// Complete monthly salary & category checklist snapshot for a specific month/year.
class MonthlyExpenseRecord {
  MonthlyExpenseRecord({
    required this.year,
    required this.month,
    this.salary = 0,
    this.additionalIncomeSources = const {},
    List<CategoryExpenseItem>? items,
  }) : items = items ?? _defaultItems();

  final int year;
  final int month;
  final double salary;
  final Map<String, double> additionalIncomeSources;
  final List<CategoryExpenseItem> items;

  static List<CategoryExpenseItem> _defaultItems() {
    return defaultExpenseTemplate()
        .map((c) => CategoryExpenseItem.fromConfig(c))
        .toList();
  }

  /// Storage key formatted as `YYYY-MM`.
  String get monthKey => '$year-${month.toString().padLeft(2, '0')}';

  /// Total additional income (stock profit, dividend, bonus, etc.).
  double get totalAdditionalIncome =>
      additionalIncomeSources.values.fold(0.0, (sum, v) => sum + v);

  /// Combined monthly income: base salary + additional income.
  double get totalIncome => salary + totalAdditionalIncome;

  /// Total amount entered across all categories (expenses + savings).
  double get totalAllocated =>
      items.fold(0.0, (sum, item) => sum + item.amount);

  /// Total true expenses (excludes categories marked as [CategoryType.savings]).
  double get totalExpenses => items
      .where((item) => !item.isSavings)
      .fold(0.0, (sum, item) => sum + item.amount);

  /// Total explicitly allocated to [CategoryType.savings] categories.
  double get totalSavings => items
      .where((item) => item.isSavings)
      .fold(0.0, (sum, item) => sum + item.amount);

  /// Total amount across checked categories.
  double get totalChecked => items
      .where((item) => item.isChecked)
      .fold(0.0, (sum, item) => sum + item.amount);

  /// Remaining unallocated income after all expenses and savings.
  double get remainingBalance => totalIncome - totalAllocated;

  /// Share of total income explicitly allocated to savings categories.
  double get allocatedSavingsRate =>
      totalIncome > 0 ? totalSavings / totalIncome : 0.0;

  /// True savings rate: `(totalIncome - totalExpenses) / totalIncome`.
  /// Includes both explicitly allocated savings and unspent income.
  double get netSavingsRate =>
      totalIncome > 0 ? (totalIncome - totalExpenses) / totalIncome : 0.0;

  /// Count of checked items in the checklist.
  int get checkedCount => items.where((item) => item.isChecked).length;

  /// Ratio of allocated outflows (expenses + savings) to total income (clamped 0.0 to 1.0 for progress bar).
  double get utilizationRatio {
    if (totalIncome <= 0) return totalAllocated > 0 ? 1.0 : 0.0;
    return (totalAllocated / totalIncome).clamp(0.0, 1.0);
  }

  MonthlyExpenseRecord copyWith({
    int? year,
    int? month,
    double? salary,
    Map<String, double>? additionalIncomeSources,
    List<CategoryExpenseItem>? items,
  }) {
    return MonthlyExpenseRecord(
      year: year ?? this.year,
      month: month ?? this.month,
      salary: salary ?? this.salary,
      additionalIncomeSources:
          additionalIncomeSources ?? this.additionalIncomeSources,
      items: items ?? this.items,
    );
  }

  MonthlyExpenseRecord updateItem(CategoryExpenseItem updated) {
    final nextItems = items.map((item) {
      return item.categoryId == updated.categoryId ? updated : item;
    }).toList();
    return copyWith(items: nextItems);
  }

  Map<String, dynamic> toJson() => {
        'year': year,
        'month': month,
        'salary': salary,
        if (additionalIncomeSources.isNotEmpty)
          'additionalIncomeSources': additionalIncomeSources,
        'items': items.map((i) => i.toJson()).toList(),
      };

  factory MonthlyExpenseRecord.fromJson(
    Map<String, dynamic> json, {
    List<CategoryConfig>? templateFallback,
  }) {
    final rawYear = json['year'];
    final rawMonth = json['month'];
    if (rawYear is! num || !rawYear.isFinite) {
      throw const FormatException('Monthly record year is missing or invalid.');
    }
    if (rawMonth is! num || !rawMonth.isFinite) {
      throw const FormatException(
        'Monthly record month is missing or invalid.',
      );
    }
    final year = rawYear.toInt();
    final month = rawMonth.toInt();
    if (year < 1900 || year > 2200) {
      throw FormatException('Monthly record year out of range: $year.');
    }
    if (month < 1 || month > 12) {
      throw FormatException('Monthly record month must be 1..12: $month.');
    }

    final rawItemsField = json['items'];
    if (rawItemsField != null && rawItemsField is! List) {
      throw const FormatException('Monthly record items must be a list.');
    }
    final rawItems = (rawItemsField as List<dynamic>?) ?? const [];
    final parsedItems = <CategoryExpenseItem>[];
    for (final raw in rawItems) {
      if (raw is! Map<String, dynamic>) {
        throw const FormatException('Each expense item must be a JSON object.');
      }
      parsedItems.add(CategoryExpenseItem.fromJson(raw));
    }

    final rawAdditionalField = json['additionalIncomeSources'];
    if (rawAdditionalField != null &&
        rawAdditionalField is! Map<String, dynamic>) {
      throw const FormatException(
        'additionalIncomeSources must be a JSON object.',
      );
    }
    final rawAdditional =
        (rawAdditionalField as Map<String, dynamic>?) ?? const {};
    final parsedAdditional = rawAdditional.map(
      (k, v) => MapEntry(k, (v as num?)?.toDouble() ?? 0.0),
    );

    // If a record has items, preserve its historical snapshot;
    // if empty (corrupted/legacy), populate from templateFallback.
    final normalizedItems = parsedItems.isNotEmpty
        ? parsedItems
        : (templateFallback ?? defaultExpenseTemplate())
            .map((c) => CategoryExpenseItem.fromConfig(c))
            .toList();

    return MonthlyExpenseRecord(
      year: year,
      month: month,
      salary: (json['salary'] as num?)?.toDouble() ?? 0.0,
      additionalIncomeSources: parsedAdditional,
      items: normalizedItems,
    );
  }
}
