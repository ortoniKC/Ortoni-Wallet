import 'package:flutter_test/flutter_test.dart';
import 'package:ortoni_wallet/utils/amount_expression.dart';

void main() {
  group('evaluateAmountExpression', () {
    test('evaluates addition and subtraction expressions', () {
      expect(evaluateAmountExpression('5000+2000'), 7000.0);
      expect(evaluateAmountExpression('5000 + 2000 - 500'), 6500.0);
      expect(evaluateAmountExpression('1500.50+499.50'), 2000.0);
    });

    test('handles trailing operators while typing and clamps negative totals to 0', () {
      expect(evaluateAmountExpression('5000+'), 5000.0);
      expect(evaluateAmountExpression('5000-'), 5000.0);
      expect(evaluateAmountExpression('500-1200'), 0.0);
      expect(evaluateAmountExpression(''), 0.0);
    });

    test('detects math operators correctly', () {
      expect(hasAmountOperator('5000+2000'), isTrue);
      expect(hasAmountOperator('5000-500'), isTrue);
      expect(hasAmountOperator('5000'), isFalse);
      expect(hasAmountOperator(''), isFalse);
    });
  });
}
