import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/credit_card_models.dart';
import '../models/expense_models.dart';

/// Result of loading a month's expense record, including optional carry-forward info.
class LoadMonthResult {
  const LoadMonthResult({
    required this.record,
    this.carriedFromDate,
  });

  final MonthlyExpenseRecord record;

  /// Non-null when this month had no saved data yet and was pre-filled
  /// from the most recent prior month.
  final DateTime? carriedFromDate;
}

/// Persists monthly expense snapshots, user's category template,
/// credit card rules, and theme preference locally.
class ExpenseStorageService {
  static const String _recordPrefix = 'monthly_expense_';
  static const String _themeModeKey = 'app_theme_mode';
  static const String _templateKey = 'expense_category_template';
  static const String _cardsKey = 'user_credit_cards';

  Future<List<CategoryConfig>> loadExpenseTemplate() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_templateKey);
    if (raw == null || raw.isEmpty) {
      return defaultExpenseTemplate();
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final parsed = decoded
          .map((e) => CategoryConfig.fromJson(e as Map<String, dynamic>))
          .toList();
      return parsed.isNotEmpty ? parsed : defaultExpenseTemplate();
    } catch (_) {
      return defaultExpenseTemplate();
    }
  }

  Future<void> saveExpenseTemplate(List<CategoryConfig> template) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _templateKey,
      jsonEncode(template.map((c) => c.toJson()).toList()),
    );
  }

  Future<List<CreditCardRuleConfig>> loadCreditCards() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cardsKey);
    if (raw == null || raw.isEmpty) {
      return defaultCreditCards();
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final parsed = decoded
          .map((e) => CreditCardRuleConfig.fromJson(e as Map<String, dynamic>))
          .toList();
      if (parsed.isEmpty) return defaultCreditCards();

      // Sync built-in card rules (preserving user's isEnabled toggle)
      // and append any newly added built-in cards.
      final builtInMap = {
        for (final c in defaultCreditCards()) c.id: c,
      };
      final synced = parsed.map((card) {
        final builtIn = builtInMap[card.id];
        if (builtIn != null) {
          return builtIn.copyWith(isEnabled: card.isEnabled);
        }
        // Upgrade legacy AI-imported Amazon Pay cards created before `amazon` existed.
        if (card.name.toLowerCase().contains('amazon pay') &&
            !card.categoryRates.containsKey('amazon')) {
          return card.copyWith(
            categoryRates: {...card.categoryRates, 'amazon': 5.0},
          );
        }
        return card;
      }).toList();

      final existingIds = synced.map((c) => c.id).toSet();
      final missingBuiltIns = defaultCreditCards()
          .where((c) => !existingIds.contains(c.id))
          .toList();
      return [...synced, ...missingBuiltIns];
    } catch (_) {
      return defaultCreditCards();
    }
  }

  Future<void> saveCreditCards(List<CreditCardRuleConfig> cards) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cardsKey,
      jsonEncode(cards.map((c) => c.toJson()).toList()),
    );
  }

  Future<MonthlyExpenseRecord> loadMonthRecord(int year, int month) async {
    final result = await loadMonthWithCarryForward(year, month);
    return result.record;
  }

  Future<LoadMonthResult> loadMonthWithCarryForward(
    int year,
    int month,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final template = await loadExpenseTemplate();
    final targetKey = '$year-${month.toString().padLeft(2, '0')}';
    final raw = prefs.getString('$_recordPrefix$targetKey');

    // Already-saved months keep their own historical snapshot intact.
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        return LoadMonthResult(
          record: MonthlyExpenseRecord.fromJson(
            decoded,
            templateFallback: template,
          ),
        );
      } catch (_) {
        // Fall through to carry-forward / empty template record if corrupted.
      }
    }

    // Collect prior saved months (most recent first).
    final priorKeys = prefs
        .getKeys()
        .where((k) => k.startsWith(_recordPrefix))
        .map((k) => k.substring(_recordPrefix.length))
        .where((k) => k.compareTo(targetKey) < 0)
        .toList()
      ..sort((a, b) => b.compareTo(a));

    final priorRecords = <MonthlyExpenseRecord>[];
    for (final priorKey in priorKeys) {
      final priorRaw = prefs.getString('$_recordPrefix$priorKey');
      if (priorRaw == null || priorRaw.isEmpty) continue;
      try {
        final parsed = MonthlyExpenseRecord.fromJson(
          jsonDecode(priorRaw) as Map<String, dynamic>,
          templateFallback: template,
        );
        if (parsed.salary > 0 || parsed.totalAllocated > 0) {
          priorRecords.add(parsed);
        }
      } catch (_) {
        continue;
      }
    }

    if (priorRecords.isEmpty) {
      return LoadMonthResult(
        record: MonthlyExpenseRecord(
          year: year,
          month: month,
          items: template
              .map((c) => CategoryExpenseItem.fromConfig(c))
              .toList(),
        ),
      );
    }

    final latest = priorRecords.first;
    final items = template.map((config) {
      return _carryForwardCategory(
        config: config,
        targetYear: year,
        targetMonth: month,
        latestRecord: latest,
        priorRecords: priorRecords,
      );
    }).toList();

    return LoadMonthResult(
      record: MonthlyExpenseRecord(
        year: year,
        month: month,
        salary: latest.salary,
        items: items,
      ),
      carriedFromDate: DateTime(latest.year, latest.month, 1),
    );
  }

  CategoryExpenseItem _carryForwardCategory({
    required CategoryConfig config,
    required int targetYear,
    required int targetMonth,
    required MonthlyExpenseRecord latestRecord,
    required List<MonthlyExpenseRecord> priorRecords,
  }) {
    if (config.recurrence == RecurrenceRule.oneTime) {
      return CategoryExpenseItem.fromConfig(config);
    }

    final latestItem = latestRecord.items.firstWhere(
      (i) => i.categoryId == config.id,
      orElse: () => CategoryExpenseItem.fromConfig(config),
    );

    if (config.subcategories.isEmpty) {
      final amount = _resolveRecurrenceAmount(
        rule: config.recurrence,
        targetYear: targetYear,
        targetMonth: targetMonth,
        latestAmount: latestItem.amount,
        findActiveAmount: (record) {
          final match = record.items.where((i) => i.categoryId == config.id);
          return match.isNotEmpty ? match.first.amount : 0.0;
        },
        priorRecords: priorRecords,
      );
      return CategoryExpenseItem.fromConfig(
        config,
        amount: amount,
        isChecked: false,
      );
    }

    // Category has configured subcategories: evaluate each subcategory's recurrence rule.
    if (latestItem.subAmounts.isEmpty && latestItem.amount > 0) {
      // User entered a flat amount without splitting subcategories.
      return CategoryExpenseItem.fromConfig(
        config,
        amount: latestItem.amount,
        isChecked: false,
      );
    }

    final nextSub = <String, double>{};
    for (final sub in config.subcategories) {
      final latestVal = latestItem.subAmounts[sub.id] ?? 0.0;
      final carriedVal = _resolveRecurrenceAmount(
        rule: sub.recurrence,
        targetYear: targetYear,
        targetMonth: targetMonth,
        latestAmount: latestVal,
        findActiveAmount: (record) {
          final match = record.items.where((i) => i.categoryId == config.id);
          return match.isNotEmpty
              ? (match.first.subAmounts[sub.id] ?? 0.0)
              : 0.0;
        },
        priorRecords: priorRecords,
      );
      if (carriedVal > 0) {
        nextSub[sub.id] = carriedVal;
      }
    }

    final total = nextSub.values.fold(0.0, (sum, v) => sum + v);
    return CategoryExpenseItem.fromConfig(
      config,
      amount: total,
      isChecked: false,
      subAmounts: nextSub,
    );
  }

  double _resolveRecurrenceAmount({
    required RecurrenceRule rule,
    required int targetYear,
    required int targetMonth,
    required double latestAmount,
    required double Function(MonthlyExpenseRecord) findActiveAmount,
    required List<MonthlyExpenseRecord> priorRecords,
  }) {
    switch (rule) {
      case RecurrenceRule.oneTime:
        return 0.0;
      case RecurrenceRule.monthly:
        return latestAmount;
      case RecurrenceRule.alternateMonth:
        final targetIndex = targetYear * 12 + targetMonth;
        for (final record in priorRecords) {
          final val = findActiveAmount(record);
          if (val > 0) {
            final sourceIndex = record.year * 12 + record.month;
            final diff = targetIndex - sourceIndex;
            return (diff > 0 && diff % 2 == 0) ? val : 0.0;
          }
        }
        return 0.0;
    }
  }

  Future<void> saveMonthRecord(MonthlyExpenseRecord record) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_recordPrefix${record.monthKey}';
    await prefs.setString(key, jsonEncode(record.toJson()));
  }

  Future<ThemeMode> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_themeModeKey);
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await prefs.setString(_themeModeKey, value);
  }
}
