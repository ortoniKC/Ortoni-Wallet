import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/credit_card_models.dart';
import '../models/expense_models.dart';
import '../models/goal_models.dart';
import '../models/reminder_models.dart';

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

String _themeModeToString(ThemeMode mode) => switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };

ThemeMode _themeModeFromString(String? value) => switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

/// Complete portable snapshot of Ortoni Wallet settings, cards, goals, reminders, and monthly history.
class AppBackupData {
  const AppBackupData({
    this.version = 3,
    required this.exportedAt,
    required this.themeMode,
    this.hideSummary,
    required this.expenseTemplate,
    required this.creditCards,
    required this.monthlyRecords,
    this.savingsGoals = const [],
    this.reminderSettings,
    this.lastBackupAt,
    this.skippedCorruptCount = 0,
  });

  final int version;
  final DateTime exportedAt;
  final ThemeMode themeMode;
  final bool? hideSummary;
  final List<CategoryConfig> expenseTemplate;
  final List<CreditCardRuleConfig> creditCards;
  final List<MonthlyExpenseRecord> monthlyRecords;
  final List<SavingsGoal> savingsGoals;
  final ReminderSettings? reminderSettings;
  final DateTime? lastBackupAt;

  /// Runtime count of corrupted local records skipped during export.
  final int skippedCorruptCount;

  Map<String, dynamic> toJson() => {
        'app': 'ortoni_wallet',
        'version': version,
        'schemaVersion': version,
        'exportedAt': exportedAt.toIso8601String(),
        'themeMode': _themeModeToString(themeMode),
        if (hideSummary != null) 'hideSummary': hideSummary,
        'expenseTemplate': expenseTemplate.map((c) => c.toJson()).toList(),
        'creditCards': creditCards.map((c) => c.toJson()).toList(),
        'monthlyRecords': monthlyRecords.map((r) => r.toJson()).toList(),
        if (savingsGoals.isNotEmpty)
          'savingsGoals': savingsGoals.map((g) => g.toJson()).toList(),
        if (reminderSettings != null)
          'reminderSettings': reminderSettings!.toJson(),
        if (lastBackupAt != null)
          'lastBackupAt': lastBackupAt!.toIso8601String(),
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
        decoded.containsKey('creditCards') ||
        decoded.containsKey('savingsGoals');
    if (!hasKnownSection) {
      throw const FormatException(
        'Backup JSON is missing Ortoni Wallet data sections.',
      );
    }

    final rawVersion = decoded['schemaVersion'] ?? decoded['version'];
    final version = rawVersion is num ? rawVersion.toInt() : 1;
    final exportedAt = DateTime.tryParse(
          decoded['exportedAt']?.toString() ?? '',
        ) ??
        DateTime.now();

    final themeMode = _themeModeFromString(decoded['themeMode']?.toString());
    final rawHideSummary = decoded['hideSummary'];
    if (rawHideSummary != null && rawHideSummary is! bool) {
      throw const FormatException('hideSummary must be a boolean.');
    }
    final hideSummary = rawHideSummary as bool?;

    final rawTemplate = decoded['expenseTemplate'];
    if (rawTemplate != null && rawTemplate is! List) {
      throw const FormatException('expenseTemplate must be a JSON list.');
    }
    final templateMap = <String, CategoryConfig>{};
    if (rawTemplate is List) {
      for (final entry in rawTemplate) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException(
            'Each category in expenseTemplate must be a JSON object.',
          );
        }
        final cat = CategoryConfig.fromJson(entry);
        templateMap[cat.id] = cat;
      }
    }
    final expenseTemplate = templateMap.values.toList();

    final rawCards = decoded['creditCards'];
    if (rawCards != null && rawCards is! List) {
      throw const FormatException('creditCards must be a JSON list.');
    }
    final cardsMap = <String, CreditCardRuleConfig>{};
    if (rawCards is List) {
      for (final entry in rawCards) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException(
            'Each card in creditCards must be a JSON object.',
          );
        }
        final card = CreditCardRuleConfig.fromJson(entry);
        cardsMap[card.id] = card;
      }
    }
    final creditCards = cardsMap.values.toList();

    final rawRecords = decoded['monthlyRecords'];
    if (rawRecords != null && rawRecords is! List) {
      throw const FormatException('monthlyRecords must be a JSON list.');
    }
    final monthlyRecords = <MonthlyExpenseRecord>[];
    if (rawRecords is List) {
      for (final entry in rawRecords) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException(
            'Each entry in monthlyRecords must be a JSON object.',
          );
        }
        monthlyRecords.add(
          MonthlyExpenseRecord.fromJson(
            entry,
            templateFallback: expenseTemplate,
          ),
        );
      }
    }

    final rawGoals = decoded['savingsGoals'];
    if (rawGoals != null && rawGoals is! List) {
      throw const FormatException('savingsGoals must be a JSON list.');
    }
    final goalsMap = <String, SavingsGoal>{};
    if (rawGoals is List) {
      for (final entry in rawGoals) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException(
            'Each goal in savingsGoals must be a JSON object.',
          );
        }
        final goal = SavingsGoal.fromJson(entry);
        goalsMap[goal.id] = goal;
      }
    }
    final savingsGoals = goalsMap.values.toList();

    final rawReminders = decoded['reminderSettings'];
    if (rawReminders != null && rawReminders is! Map<String, dynamic>) {
      throw const FormatException('reminderSettings must be a JSON object.');
    }
    final reminderSettings = rawReminders is Map<String, dynamic>
        ? ReminderSettings.fromJson(rawReminders)
        : null;

    final rawLastBackup = decoded['lastBackupAt'];
    final lastBackupAt = rawLastBackup != null
        ? DateTime.tryParse(rawLastBackup.toString())
        : null;

    return AppBackupData(
      version: version,
      exportedAt: exportedAt,
      themeMode: themeMode,
      hideSummary: hideSummary,
      expenseTemplate: expenseTemplate,
      creditCards: creditCards,
      monthlyRecords: monthlyRecords,
      savingsGoals: savingsGoals,
      reminderSettings: reminderSettings,
      lastBackupAt: lastBackupAt,
    );
  }
}

/// Persists monthly expense snapshots, user's category template,
/// credit card rules, goals, reminder settings, and theme preference locally.
class ExpenseStorageService {
  static const String _recordPrefix = 'monthly_expense_';
  static const String _themeModeKey = 'app_theme_mode';
  static const String _templateKey = 'expense_category_template';
  static const String _cardsKey = 'user_credit_cards';
  static const String _hideSummaryKey = 'hide_summary_amounts';
  static const String _goalsKey = 'savings_goals_v1';
  static const String _remindersKey = 'reminder_settings_v1';
  static const String _lastBackupAtKey = 'last_backup_at';

  Future<List<CategoryConfig>> loadExpenseTemplate() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_templateKey);
    if (raw == null || raw.isEmpty) {
      return defaultExpenseTemplate();
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final parsedMap = <String, CategoryConfig>{};
      for (final entry in decoded) {
        if (entry is Map<String, dynamic>) {
          final cat = CategoryConfig.fromJson(entry);
          parsedMap[cat.id] = cat;
        }
      }
      return parsedMap.isNotEmpty
          ? parsedMap.values.toList()
          : defaultExpenseTemplate();
    } catch (e) {
      debugPrint('ExpenseStorageService: failed to load template ($e)');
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
      final parsedMap = <String, CreditCardRuleConfig>{};
      for (final entry in decoded) {
        if (entry is Map<String, dynamic>) {
          final card = CreditCardRuleConfig.fromJson(entry);
          parsedMap[card.id] = card;
        }
      }
      if (parsedMap.isEmpty) return defaultCreditCards();

      // Sync built-in card rules (preserving user's isEnabled toggle)
      // and append any newly added built-in cards.
      final builtInMap = {
        for (final c in defaultCreditCards()) c.id: c,
      };
      final synced = parsedMap.values.map((card) {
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
    } catch (e) {
      debugPrint('ExpenseStorageService: failed to load credit cards ($e)');
      return defaultCreditCards();
    }
  }

  Future<void> saveCreditCards(List<CreditCardRuleConfig> cards) async {
    final prefs = await SharedPreferences.getInstance();
    final deduped = <String, CreditCardRuleConfig>{
      for (final c in cards) c.id: c,
    };
    await prefs.setString(
      _cardsKey,
      jsonEncode(deduped.values.map((c) => c.toJson()).toList()),
    );
  }

  Future<MonthlyExpenseRecord> loadMonthRecord(int year, int month) async {
    final result = await loadMonthWithCarryForward(year, month);
    return result.record;
  }

  static String _formatMonthKey(int year, int month) =>
      '$year-${month.toString().padLeft(2, '0')}';

  /// Returns whether a snapshot for [year]-[month] has already been saved.
  Future<bool> hasSavedMonth(int year, int month) async {
    final prefs = await SharedPreferences.getInstance();
    final targetKey = _formatMonthKey(year, month);
    final raw = prefs.getString('$_recordPrefix$targetKey');
    return raw != null && raw.isNotEmpty;
  }

  /// Appends any newly added categories (and subcategories) from [template]
  /// into an already-saved [year]-[month] snapshot without altering existing
  /// amounts, checked states, existing subcategories, or past months.
  ///
  /// Returns `true` if the saved month snapshot was updated.
  Future<bool> syncTemplateAdditionsToMonth(
    int year,
    int month,
    List<CategoryConfig> template,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final targetKey = _formatMonthKey(year, month);
    final raw = prefs.getString('$_recordPrefix$targetKey');
    if (raw == null || raw.isEmpty) return false;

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
        } else {
          final existingSubIds =
              existing.subcategories.map((s) => s.id).toSet();
          final addedSubs = config.subcategories
              .where((s) => !existingSubIds.contains(s.id))
              .toList();
          final dueChanged = existing.dueDayOfMonth != config.dueDayOfMonth;
          if (addedSubs.isNotEmpty || dueChanged) {
            final idx =
                updatedItems.indexWhere((i) => i.categoryId == config.id);
            updatedItems[idx] = existing.copyWith(
              subcategories: addedSubs.isNotEmpty
                  ? [...existing.subcategories, ...addedSubs]
                  : existing.subcategories,
              dueDayOfMonth: config.dueDayOfMonth,
              clearDueDay: config.dueDayOfMonth == null,
            );
            changed = true;
          }
        }
      }

      if (changed) {
        await saveMonthRecord(record.copyWith(items: updatedItems));
      }
      return changed;
    } catch (e) {
      debugPrint(
        'ExpenseStorageService: skipped corrupt month $targetKey during sync ($e)',
      );
      return false;
    }
  }

  Future<LoadMonthResult> loadMonthWithCarryForward(
    int year,
    int month,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final template = await loadExpenseTemplate();
    final targetKey = _formatMonthKey(year, month);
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
      } catch (e) {
        debugPrint(
          'ExpenseStorageService: corrupt month snapshot $targetKey ($e)',
        );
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
      } catch (e) {
        debugPrint(
          'ExpenseStorageService: skipping corrupt prior month $priorKey ($e)',
        );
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

    // Category has configured subcategories: check if user tracked it as a flat amount
    // (no subcategory splits in any prior record) so alternateMonth resumes after a ₹0 month.
    final hasAnySubSplits = priorRecords.any((record) {
      final match = record.items.where((i) => i.categoryId == config.id);
      return match.isNotEmpty && match.first.subAmounts.isNotEmpty;
    });
    if (latestItem.subAmounts.isEmpty &&
        (latestItem.amount > 0 || !hasAnySubSplits)) {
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
    return _themeModeFromString(prefs.getString(_themeModeKey));
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, _themeModeToString(mode));
  }

  Future<bool> loadHideSummary() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_hideSummaryKey) ?? false;
  }

  Future<void> saveHideSummary(bool hide) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hideSummaryKey, hide);
  }

  Future<List<SavingsGoal>> loadSavingsGoals() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_goalsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      final parsedMap = <String, SavingsGoal>{};
      for (final entry in decoded) {
        if (entry is Map<String, dynamic>) {
          final goal = SavingsGoal.fromJson(entry);
          parsedMap[goal.id] = goal;
        }
      }
      return parsedMap.values.toList();
    } catch (e) {
      debugPrint('ExpenseStorageService: failed to load goals ($e)');
      return const [];
    }
  }

  Future<void> saveSavingsGoals(List<SavingsGoal> goals) async {
    final prefs = await SharedPreferences.getInstance();
    final deduped = <String, SavingsGoal>{for (final g in goals) g.id: g};
    await prefs.setString(
      _goalsKey,
      jsonEncode(deduped.values.map((g) => g.toJson()).toList()),
    );
  }

  Future<ReminderSettings> loadReminderSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_remindersKey);
    if (raw == null || raw.isEmpty) return const ReminderSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return ReminderSettings.fromJson(decoded);
      }
      return const ReminderSettings();
    } catch (e) {
      debugPrint('ExpenseStorageService: failed to load reminders ($e)');
      return const ReminderSettings();
    }
  }

  Future<void> saveReminderSettings(ReminderSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_remindersKey, jsonEncode(settings.toJson()));
  }

  Future<DateTime?> loadLastBackupAt() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastBackupAtKey);
    return raw == null || raw.isEmpty ? null : DateTime.tryParse(raw);
  }

  Future<void> saveLastBackupAt(DateTime timestamp) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastBackupAtKey, timestamp.toIso8601String());
  }

  Future<({List<MonthlyExpenseRecord> records, int skippedCorrupt})>
      _loadAllRecordsWithDiagnostics({
    List<CategoryConfig>? templateFallback,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final template = templateFallback ?? await loadExpenseTemplate();

    final recordKeys = prefs
        .getKeys()
        .where((k) => k.startsWith(_recordPrefix))
        .toList()
      ..sort();

    final records = <MonthlyExpenseRecord>[];
    var skippedCorrupt = 0;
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
      } catch (e) {
        skippedCorrupt += 1;
        debugPrint('ExpenseStorageService: skipped corrupt $key ($e)');
      }
    }

    records.sort((a, b) => a.monthKey.compareTo(b.monthKey));
    return (records: records, skippedCorrupt: skippedCorrupt);
  }

  /// Loads all saved monthly records sorted chronologically (oldest to newest).
  Future<List<MonthlyExpenseRecord>> loadAllMonthlyRecords() async {
    final result = await _loadAllRecordsWithDiagnostics();
    return result.records;
  }

  /// Exports all historical monthly records, expense category template,
  /// credit card rules, goals, reminder settings, privacy toggle, and theme preference.
  Future<AppBackupData> exportBackup() async {
    final template = await loadExpenseTemplate();
    final cards = await loadCreditCards();
    final themeMode = await loadThemeMode();
    final hideSummary = await loadHideSummary();
    final goals = await loadSavingsGoals();
    final reminders = await loadReminderSettings();
    final lastBackupAt = await loadLastBackupAt();
    final loaded = await _loadAllRecordsWithDiagnostics(
      templateFallback: template,
    );

    return AppBackupData(
      exportedAt: DateTime.now(),
      themeMode: themeMode,
      hideSummary: hideSummary,
      expenseTemplate: template,
      creditCards: cards,
      monthlyRecords: loaded.records,
      savingsGoals: goals,
      reminderSettings: reminders,
      lastBackupAt: lastBackupAt,
      skippedCorruptCount: loaded.skippedCorrupt,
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
      } else {
        await prefs.remove(_templateKey);
      }
      if (backup.creditCards.isNotEmpty) {
        await saveCreditCards(backup.creditCards);
      } else {
        await prefs.remove(_cardsKey);
      }
      if (backup.savingsGoals.isNotEmpty) {
        await saveSavingsGoals(backup.savingsGoals);
      } else {
        await prefs.remove(_goalsKey);
      }
      if (backup.reminderSettings != null) {
        await saveReminderSettings(backup.reminderSettings!);
      } else {
        await prefs.remove(_remindersKey);
      }
      if (backup.lastBackupAt != null) {
        await saveLastBackupAt(backup.lastBackupAt!);
      } else {
        await prefs.remove(_lastBackupAtKey);
      }
      await saveThemeMode(backup.themeMode);
      await saveHideSummary(backup.hideSummary ?? false);
      for (final record in backup.monthlyRecords) {
        await saveMonthRecord(record);
      }
      return;
    }

    // Merge mode: preserve non-conflicting categories, cards, goals, months, and local UI preferences.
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

    if (backup.savingsGoals.isNotEmpty) {
      final existingGoals = await loadSavingsGoals();
      final byId = {for (final g in existingGoals) g.id: g};
      for (final incoming in backup.savingsGoals) {
        byId[incoming.id] = incoming;
      }
      await saveSavingsGoals(byId.values.toList());
    }

    for (final record in backup.monthlyRecords) {
      await saveMonthRecord(record);
    }
  }
}
