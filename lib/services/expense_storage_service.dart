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

/// How an imported backup interacts with existing local data.
enum BackupImportMode {
  replaceAll,
  merge,
}

/// Complete portable snapshot of Ortoni Wallet settings, cards, and monthly history.
class AppBackupData {
  const AppBackupData({
    this.version = 1,
    required this.exportedAt,
    required this.themeMode,
    required this.expenseTemplate,
    required this.creditCards,
    required this.monthlyRecords,
  });

  final int version;
  final DateTime exportedAt;
  final ThemeMode themeMode;
  final List<CategoryConfig> expenseTemplate;
  final List<CreditCardRuleConfig> creditCards;
  final List<MonthlyExpenseRecord> monthlyRecords;

  Map<String, dynamic> toJson() => {
        'app': 'ortoni_wallet',
        'version': version,
        'exportedAt': exportedAt.toIso8601String(),
        'themeMode': switch (themeMode) {
          ThemeMode.light => 'light',
          ThemeMode.dark => 'dark',
          ThemeMode.system => 'system',
        },
        'expenseTemplate': expenseTemplate.map((c) => c.toJson()).toList(),
        'creditCards': creditCards.map((c) => c.toJson()).toList(),
        'monthlyRecords': monthlyRecords.map((r) => r.toJson()).toList(),
      };

  String toPrettyJsonString() =>
      const JsonEncoder.withIndent('  ').convert(toJson());

  /// Parses and validates a backup JSON string. Throws [FormatException] on invalid input.
  static AppBackupData parseJsonString(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Backup JSON is empty.');
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (_) {
      throw const FormatException('Invalid JSON format.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup root must be a JSON object.');
    }

    final hasKnownSection = decoded.containsKey('monthlyRecords') ||
        decoded.containsKey('expenseTemplate') ||
        decoded.containsKey('creditCards');
    if (!hasKnownSection) {
      throw const FormatException(
        'Backup JSON is missing Ortoni Wallet data sections.',
      );
    }

    final version = (decoded['version'] as num?)?.toInt() ?? 1;
    final exportedAt = DateTime.tryParse(
          decoded['exportedAt']?.toString() ?? '',
        ) ??
        DateTime.now();

    final themeMode = switch (decoded['themeMode']?.toString()) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    final rawTemplate = decoded['expenseTemplate'];
    final expenseTemplate = rawTemplate is List
        ? rawTemplate
            .map((e) => CategoryConfig.fromJson(e as Map<String, dynamic>))
            .toList()
        : <CategoryConfig>[];

    final rawCards = decoded['creditCards'];
    final creditCards = rawCards is List
        ? rawCards
            .map(
              (e) => CreditCardRuleConfig.fromJson(e as Map<String, dynamic>),
            )
            .toList()
        : <CreditCardRuleConfig>[];

    final rawRecords = decoded['monthlyRecords'];
    final monthlyRecords = rawRecords is List
        ? rawRecords
            .map(
              (e) => MonthlyExpenseRecord.fromJson(
                e as Map<String, dynamic>,
                templateFallback: expenseTemplate,
              ),
            )
            .toList()
        : <MonthlyExpenseRecord>[];

    return AppBackupData(
      version: version,
      exportedAt: exportedAt,
      themeMode: themeMode,
      expenseTemplate: expenseTemplate,
      creditCards: creditCards,
      monthlyRecords: monthlyRecords,
    );
  }
}

/// Persists monthly expense snapshots, user's category template,
/// credit card rules, and theme preference locally.
class ExpenseStorageService {
  static const String _recordPrefix = 'monthly_expense_';
  static const String _themeModeKey = 'app_theme_mode';
  static const String _templateKey = 'expense_category_template';
  static const String _cardsKey = 'user_credit_cards';
  static const String _hideSummaryKey = 'hide_summary_amounts';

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

  /// Returns whether a snapshot for [year]-[month] has already been saved.
  Future<bool> hasSavedMonth(int year, int month) async {
    final prefs = await SharedPreferences.getInstance();
    final targetKey = '$year-${month.toString().padLeft(2, '0')}';
    final raw = prefs.getString('$_recordPrefix$targetKey');
    return raw != null && raw.isNotEmpty;
  }

  /// Appends any newly added categories (and subcategories) from [template]
  /// into an already-saved [year]-[month] snapshot without altering existing
  /// amounts, checked states, or past months.
  Future<void> syncTemplateAdditionsToMonth(
    int year,
    int month,
    List<CategoryConfig> template,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final targetKey = '$year-${month.toString().padLeft(2, '0')}';
    final raw = prefs.getString('$_recordPrefix$targetKey');
    if (raw == null || raw.isEmpty) return;

    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final record = MonthlyExpenseRecord.fromJson(
        decoded,
        templateFallback: template,
      );

      final existingById = {for (final i in record.items) i.categoryId: i};
      var changed = false;
      final updatedItems = List<CategoryExpenseItem>.from(record.items);

      for (final config in template) {
        final existing = existingById[config.id];
        if (existing == null) {
          updatedItems.add(CategoryExpenseItem.fromConfig(config));
          changed = true;
        } else if (config.subcategories.length >
            existing.subcategories.length) {
          final existingSubIds =
              existing.subcategories.map((s) => s.id).toSet();
          if (config.subcategories.any((s) => !existingSubIds.contains(s.id))) {
            final idx =
                updatedItems.indexWhere((i) => i.categoryId == config.id);
            updatedItems[idx] =
                existing.copyWith(subcategories: config.subcategories);
            changed = true;
          }
        }
      }

      if (changed) {
        await saveMonthRecord(record.copyWith(items: updatedItems));
      }
    } catch (_) {
      // Ignore corrupted snapshot.
    }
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

  Future<bool> loadHideSummary() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_hideSummaryKey) ?? false;
  }

  Future<void> saveHideSummary(bool hide) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hideSummaryKey, hide);
  }

  /// Exports all historical monthly records, expense category template,
  /// credit card rules, and theme preference into a portable [AppBackupData].
  Future<AppBackupData> exportBackup() async {
    final prefs = await SharedPreferences.getInstance();
    final template = await loadExpenseTemplate();
    final cards = await loadCreditCards();
    final themeMode = await loadThemeMode();

    final recordKeys = prefs
        .getKeys()
        .where((k) => k.startsWith(_recordPrefix))
        .toList()
      ..sort();

    final records = <MonthlyExpenseRecord>[];
    for (final key in recordKeys) {
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) continue;
      try {
        records.add(
          MonthlyExpenseRecord.fromJson(
            jsonDecode(raw) as Map<String, dynamic>,
            templateFallback: template,
          ),
        );
      } catch (_) {
        continue;
      }
    }

    return AppBackupData(
      exportedAt: DateTime.now(),
      themeMode: themeMode,
      expenseTemplate: template,
      creditCards: cards,
      monthlyRecords: records,
    );
  }

  /// Restores [backup] into local storage using either [BackupImportMode.replaceAll]
  /// or [BackupImportMode.merge].
  Future<void> importBackup(
    AppBackupData backup, {
    required BackupImportMode mode,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    if (mode == BackupImportMode.replaceAll) {
      final existingRecordKeys =
          prefs.getKeys().where((k) => k.startsWith(_recordPrefix)).toList();
      for (final key in existingRecordKeys) {
        await prefs.remove(key);
      }

      if (backup.expenseTemplate.isNotEmpty) {
        await saveExpenseTemplate(backup.expenseTemplate);
      }
      if (backup.creditCards.isNotEmpty) {
        await saveCreditCards(backup.creditCards);
      }
      await saveThemeMode(backup.themeMode);
      for (final record in backup.monthlyRecords) {
        await saveMonthRecord(record);
      }
      return;
    }

    // Merge mode: preserve non-conflicting categories, cards, and months.
    if (backup.expenseTemplate.isNotEmpty) {
      final existingTemplate = await loadExpenseTemplate();
      final byId = {for (final c in existingTemplate) c.id: c};
      for (final incoming in backup.expenseTemplate) {
        byId[incoming.id] = incoming;
      }
      await saveExpenseTemplate(byId.values.toList());
    }

    if (backup.creditCards.isNotEmpty) {
      final existingCards = await loadCreditCards();
      final byId = {for (final c in existingCards) c.id: c};
      for (final incoming in backup.creditCards) {
        byId[incoming.id] = incoming;
      }
      await saveCreditCards(byId.values.toList());
    }

    await saveThemeMode(backup.themeMode);
    for (final record in backup.monthlyRecords) {
      await saveMonthRecord(record);
    }
  }
}
