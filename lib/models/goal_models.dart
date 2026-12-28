import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'expense_models.dart';

/// Links a [CategoryType.savings] category (or specific subcategory) to a [SavingsGoal].
class GoalLink {
  const GoalLink({
    required this.categoryId,
    this.subcategoryId,
  });

  final String categoryId;
  final String? subcategoryId;

  /// Deterministic link key used for deduplication and UI matching.
  String get linkKey =>
      subcategoryId != null ? '$categoryId::$subcategoryId' : categoryId;

  Map<String, dynamic> toJson() => {
        'categoryId': categoryId,
        if (subcategoryId != null) 'subcategoryId': subcategoryId,
      };

  factory GoalLink.fromJson(Map<String, dynamic> json) {
    final categoryId = json['categoryId'] as String?;
    if (categoryId == null || categoryId.trim().isEmpty) {
      throw const FormatException('GoalLink categoryId is missing.');
    }
    final sub = json['subcategoryId'] as String?;
    return GoalLink(
      categoryId: categoryId.trim(),
      subcategoryId: (sub != null && sub.trim().isNotEmpty) ? sub.trim() : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GoalLink &&
          categoryId == other.categoryId &&
          subcategoryId == other.subcategoryId;

  @override
  int get hashCode => Object.hash(categoryId, subcategoryId);
}

/// Manual top-up (`amount > 0`) or withdrawal (`amount < 0`) applied to a [SavingsGoal].
class GoalAdjustment {
  const GoalAdjustment({
    required this.id,
    required this.amount,
    required this.date,
    this.note = '',
  });

  final String id;
  final double amount;
  final DateTime date;
  final String note;

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'date': date.toIso8601String(),
        if (note.isNotEmpty) 'note': note,
      };

  factory GoalAdjustment.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['amount'];
    if (rawAmount is! num || !rawAmount.isFinite) {
      throw const FormatException('GoalAdjustment amount is invalid.');
    }
    final date = DateTime.tryParse(json['date']?.toString() ?? '');
    if (date == null) {
      throw const FormatException('GoalAdjustment date is invalid.');
    }
    return GoalAdjustment(
      id: json['id'] as String? ?? 'adj_${date.millisecondsSinceEpoch}',
      amount: rawAmount.toDouble(),
      date: date,
      note: json['note'] as String? ?? '',
    );
  }
}

/// A savings target (e.g. Emergency Fund, Home Down Payment) fed by linked
/// savings categories and/or manual adjustments.
class SavingsGoal {
  const SavingsGoal({
    required this.id,
    required this.name,
    required this.targetAmount,
    this.iconKey = 'savings',
    this.colorValue = 0xFF10B981,
    this.isEmergencyFund = false,
    this.links = const [],
    this.adjustments = const [],
    required this.createdAt,
  });

  final String id;
  final String name;
  final double targetAmount;
  final String iconKey;
  final int colorValue;
  final bool isEmergencyFund;
  final List<GoalLink> links;
  final List<GoalAdjustment> adjustments;
  final DateTime createdAt;

  IconData get icon => resolveExpenseIcon(iconKey);
  Color get color => Color(colorValue);

  SavingsGoal copyWith({
    String? id,
    String? name,
    double? targetAmount,
    String? iconKey,
    int? colorValue,
    bool? isEmergencyFund,
    List<GoalLink>? links,
    List<GoalAdjustment>? adjustments,
    DateTime? createdAt,
  }) {
    return SavingsGoal(
      id: id ?? this.id,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      iconKey: iconKey ?? this.iconKey,
      colorValue: colorValue ?? this.colorValue,
      isEmergencyFund: isEmergencyFund ?? this.isEmergencyFund,
      links: links ?? this.links,
      adjustments: adjustments ?? this.adjustments,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'targetAmount': targetAmount,
        'iconKey': iconKey,
        'colorValue': colorValue,
        'isEmergencyFund': isEmergencyFund,
        if (links.isNotEmpty) 'links': links.map((l) => l.toJson()).toList(),
        if (adjustments.isNotEmpty)
          'adjustments': adjustments.map((a) => a.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory SavingsGoal.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String?;
    if (name == null || name.trim().isEmpty) {
      throw const FormatException('SavingsGoal name is missing.');
    }
    final rawTarget = json['targetAmount'];
    if (rawTarget is! num || !rawTarget.isFinite || rawTarget <= 0) {
      throw const FormatException('SavingsGoal targetAmount must be > 0.');
    }

    final rawLinks = json['links'];
    if (rawLinks != null && rawLinks is! List) {
      throw const FormatException('SavingsGoal links must be a list.');
    }
    final parsedLinks = <GoalLink>[];
    if (rawLinks is List) {
      for (final entry in rawLinks) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException('Each GoalLink must be a JSON object.');
        }
        parsedLinks.add(GoalLink.fromJson(entry));
      }
    }

    final rawAdj = json['adjustments'];
    if (rawAdj != null && rawAdj is! List) {
      throw const FormatException('SavingsGoal adjustments must be a list.');
    }
    final parsedAdj = <GoalAdjustment>[];
    if (rawAdj is List) {
      for (final entry in rawAdj) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException(
            'Each GoalAdjustment must be a JSON object.',
          );
        }
        parsedAdj.add(GoalAdjustment.fromJson(entry));
      }
    }

    return SavingsGoal(
      id: json['id'] as String? ??
          'goal_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      targetAmount: rawTarget.toDouble(),
      iconKey: json['iconKey'] as String? ?? 'savings',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF10B981,
      isEmergencyFund: json['isEmergencyFund'] as bool? ?? false,
      links: parsedLinks.toSet().toList(),
      adjustments: parsedAdj,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Computed progress summary for a [SavingsGoal] from paid records & manual adjustments.
class GoalProgressSnapshot {
  const GoalProgressSnapshot({
    required this.goal,
    required this.linkedTotal,
    required this.adjustmentTotal,
    required this.currentBalance,
    required this.progressRatio,
    required this.remainingAmount,
    required this.trailingMonthlyPace,
    this.estimatedCompletion,
  });

  final SavingsGoal goal;
  final double linkedTotal;
  final double adjustmentTotal;
  final double currentBalance;
  final double progressRatio;
  final double remainingAmount;
  final double trailingMonthlyPace;
  final DateTime? estimatedCompletion;

  bool get isCompleted => currentBalance >= goal.targetAmount;
}

/// Deterministically derives goal balances from saved paid monthly snapshots
/// so toggling paid/unpaid or editing amounts never double-counts contributions.
class GoalProgressCalculator {
  const GoalProgressCalculator();

  GoalProgressSnapshot compute({
    required SavingsGoal goal,
    required List<MonthlyExpenseRecord> allRecords,
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();

    // Keyed deterministically by `monthKey::linkKey` to prevent double-counting.
    final linkedContributions = <String, double>{};
    final monthlyLinkedSums = <String, double>{};

    // Deduplicate links by category/subcategory to prevent duplicate sums when both
    // a parent category and its own subcategory are somehow present.
    final fullCategoryIds = goal.links
        .where((l) => l.subcategoryId == null)
        .map((l) => l.categoryId)
        .toSet();
    final effectiveLinks = goal.links.where((l) {
      if (l.subcategoryId == null) return true;
      return !fullCategoryIds.contains(l.categoryId);
    }).toList();

    for (final record in allRecords) {
      for (final link in effectiveLinks) {
        final match = record.items.where((i) => i.categoryId == link.categoryId);
        if (match.isEmpty) continue;
        final item = match.first;
        if (!item.isChecked) continue;

        final amount = link.subcategoryId == null
            ? item.amount
            : (item.subAmounts[link.subcategoryId!] ?? 0.0);
        if (amount <= 0) continue;

        final contributionKey = '${record.monthKey}::${link.linkKey}';
        linkedContributions[contributionKey] = amount;
      }
    }

    for (final entry in linkedContributions.entries) {
      final monthKey = entry.key.split('::').first;
      monthlyLinkedSums[monthKey] =
          (monthlyLinkedSums[monthKey] ?? 0.0) + entry.value;
    }

    final linkedTotal =
        linkedContributions.values.fold(0.0, (sum, v) => sum + v);
    final adjustmentTotal =
        goal.adjustments.fold(0.0, (sum, a) => sum + a.amount);
    final currentBalance = math.max(0.0, linkedTotal + adjustmentTotal);
    final remaining = math.max(0.0, goal.targetAmount - currentBalance);
    final ratio = goal.targetAmount > 0
        ? (currentBalance / goal.targetAmount).clamp(0.0, 1.0)
        : 0.0;

    // Trailing 3-month contribution pace combining linked paid months and positive adjustments.
    final trailingMonths = <String>[
      for (var i = 2; i >= 0; i--)
        _monthKeyFor(DateTime(reference.year, reference.month - i, 1)),
    ];
    final trailingSet = trailingMonths.toSet();
    double trailingSum = 0.0;
    for (final key in trailingMonths) {
      trailingSum += monthlyLinkedSums[key] ?? 0.0;
    }
    for (final adj in goal.adjustments) {
      final key = _monthKeyFor(adj.date);
      if (trailingSet.contains(key)) {
        trailingSum += adj.amount;
      }
    }
    final pace = math.max(0.0, trailingSum / trailingMonths.length);

    DateTime? eta;
    if (remaining > 0 && pace > 0) {
      final monthsNeeded = (remaining / pace).ceil();
      eta = DateTime(reference.year, reference.month + monthsNeeded, 1);
    }

    return GoalProgressSnapshot(
      goal: goal,
      linkedTotal: linkedTotal,
      adjustmentTotal: adjustmentTotal,
      currentBalance: currentBalance,
      progressRatio: ratio,
      remainingAmount: remaining,
      trailingMonthlyPace: pace,
      estimatedCompletion: eta,
    );
  }

  static String _monthKeyFor(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';
}
