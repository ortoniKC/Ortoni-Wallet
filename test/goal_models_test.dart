import 'package:flutter_test/flutter_test.dart';
import 'package:ortoni_wallet/models/expense_models.dart';
import 'package:ortoni_wallet/models/goal_models.dart';

void main() {
  const calc = GoalProgressCalculator();

  MonthlyExpenseRecord makeRecord(
    int year,
    int month, {
    required double savingsAmount,
    bool savingsPaid = true,
    Map<String, double> subAmounts = const {},
  }) {
    var rec = MonthlyExpenseRecord(year: year, month: month, salary: 100000);
    rec = rec.updateItem(
      rec.items.firstWhere((i) => i.categoryId == 'savings').copyWith(
            amount: savingsAmount,
            subAmounts: subAmounts,
            isChecked: savingsPaid,
          ),
    );
    return rec;
  }

  group('GoalProgressCalculator', () {
    test('counts paid linked months idempotently without double-counting', () {
      final goal = SavingsGoal(
        id: 'ef',
        name: 'Emergency Fund',
        targetAmount: 100000,
        isEmergencyFund: true,
        links: const [GoalLink(categoryId: 'savings')],
        createdAt: DateTime(2026, 8, 1),
      );

      final recAug = makeRecord(2026, 8, savingsAmount: 15000);
      final recSepUnpaid =
          makeRecord(2026, 9, savingsAmount: 20000, savingsPaid: false);

      // First compute: only Aug paid.
      var snap = calc.compute(
        goal: goal,
        allRecords: [recAug, recSepUnpaid],
        now: DateTime(2026, 9, 15),
      );
      expect(snap.linkedTotal, 15000);
      expect(snap.currentBalance, 15000);

      // Mark Sep paid, then edited, then paid again — never double-counted.
      final recSepPaid1 = makeRecord(2026, 9, savingsAmount: 20000);
      final recSepPaid2 = makeRecord(2026, 9, savingsAmount: 25000);
      snap = calc.compute(
        goal: goal,
        allRecords: [recAug, recSepPaid1, recSepPaid2],
        now: DateTime(2026, 9, 15),
      );
      expect(snap.linkedTotal, 40000); // 15k + 25k (latest overwrites same key)
      expect(snap.remainingAmount, 60000);
    });

    test('deduplicates parent category link and its own subcategory link', () {
      final goal = SavingsGoal(
        id: 'g1',
        name: 'Goal',
        targetAmount: 50000,
        links: const [
          GoalLink(categoryId: 'savings'),
          GoalLink(categoryId: 'savings', subcategoryId: 'sip'),
        ],
        createdAt: DateTime(2026, 10, 1),
      );
      final rec = makeRecord(
        2026,
        10,
        savingsAmount: 20000,
        subAmounts: const {'sip': 12000, 'fd': 8000},
      );
      final snap = calc.compute(
        goal: goal,
        allRecords: [rec],
        now: DateTime(2026, 10, 20),
      );
      expect(snap.linkedTotal, 20000);
    });

    test('applies manual top-ups and withdrawals and clamps balance at zero', () {
      final goal = SavingsGoal(
        id: 'g2',
        name: 'Vacation',
        targetAmount: 30000,
        adjustments: [
          GoalAdjustment(
            id: 'a1',
            amount: 10000,
            date: DateTime(2026, 10, 5),
            note: 'Bonus',
          ),
          GoalAdjustment(
            id: 'a2',
            amount: -15000,
            date: DateTime(2026, 10, 20),
            note: 'Flight',
          ),
        ],
        createdAt: DateTime(2026, 10, 1),
      );
      final snap = calc.compute(
        goal: goal,
        allRecords: const [],
        now: DateTime(2026, 10, 25),
      );
      expect(snap.adjustmentTotal, -5000);
      expect(snap.currentBalance, 0);
      expect(snap.progressRatio, 0);
      expect(snap.remainingAmount, 30000);
    });

    test('computes trailing 3-month pace and projected completion month', () {
      final goal = SavingsGoal(
        id: 'g3',
        name: 'House',
        targetAmount: 120000,
        links: const [GoalLink(categoryId: 'savings')],
        createdAt: DateTime(2026, 8, 1),
      );
      final records = [
        makeRecord(2026, 9, savingsAmount: 15000),
        makeRecord(2026, 10, savingsAmount: 15000),
        makeRecord(2026, 11, savingsAmount: 30000),
      ];
      final snap = calc.compute(
        goal: goal,
        allRecords: records,
        now: DateTime(2026, 11, 20),
      );
      expect(snap.currentBalance, 60000);
      expect(snap.trailingMonthlyPace, 20000); // 60k / 3
      expect(snap.estimatedCompletion, DateTime(2027, 2, 1)); // 3 mos ahead
    });

    test('tracks specific subcategory link independently', () {
      final goal = SavingsGoal(
        id: 'g4',
        name: 'SIP Goal',
        targetAmount: 50000,
        links: const [GoalLink(categoryId: 'savings', subcategoryId: 'sip')],
        createdAt: DateTime(2026, 11, 1),
      );
      final rec = makeRecord(
        2026,
        11,
        savingsAmount: 20000,
        subAmounts: const {'sip': 12000, 'fd': 8000},
      );
      final snap = calc.compute(
        goal: goal,
        allRecords: [rec],
        now: DateTime(2026, 11, 20),
      );
      expect(snap.linkedTotal, 12000);
    });
  });

  group('SavingsGoal JSON validation', () {
    test('round-trips valid goal and throws FormatException on invalid JSON', () {
      final original = SavingsGoal(
        id: 'ef',
        name: 'Emergency Fund',
        targetAmount: 250000,
        isEmergencyFund: true,
        links: const [GoalLink(categoryId: 'savings', subcategoryId: 'fd')],
        adjustments: [
          GoalAdjustment(
            id: 'a1',
            amount: 5000,
            date: DateTime(2026, 11, 1),
            note: 'Init',
          ),
        ],
        createdAt: DateTime(2026, 10, 1),
      );

      final parsed = SavingsGoal.fromJson(original.toJson());
      expect(parsed.id, 'ef');
      expect(parsed.name, 'Emergency Fund');
      expect(parsed.targetAmount, 250000);
      expect(parsed.isEmergencyFund, isTrue);
      expect(parsed.links.single.linkKey, 'savings::fd');
      expect(parsed.adjustments.single.note, 'Init');

      expect(
        () => SavingsGoal.fromJson({'id': 'bad', 'name': '', 'targetAmount': 10}),
        throwsFormatException,
      );
      expect(
        () => SavingsGoal.fromJson({'id': 'bad', 'name': 'X', 'targetAmount': 0}),
        throwsFormatException,
      );
      expect(
        () => SavingsGoal.fromJson({
          'id': 'bad',
          'name': 'X',
          'targetAmount': 100,
          'links': 'not-a-list',
        }),
        throwsFormatException,
      );
      expect(
        () => SavingsGoal.fromJson({
          'id': 'bad',
          'name': 'X',
          'targetAmount': 100,
          'adjustments': [123],
        }),
        throwsFormatException,
      );
    });
  });
}
