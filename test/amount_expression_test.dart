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
      expect(hasAmountOperator('-'), isFalse);
    });

    test('detects malformed numeric tokens', () {
      expect(hasInvalidAmountToken('100.5.2'), isTrue);
      expect(hasInvalidAmountToken('500+100.5.2'), isTrue);
      expect(hasInvalidAmountToken('100.'), isFalse);
      expect(hasInvalidAmountToken('500+200.50'), isFalse);
      expect(hasInvalidAmountToken(''), isFalse);
    });

    test('formats editable amounts without truncating decimals', () {
      expect(formatEditableAmount(0), '');
      expect(formatEditableAmount(5000), '5000');
      expect(formatEditableAmount(1500.5), '1500.5');
      expect(formatEditableAmount(1500.25), '1500.25');
    });
  });
}
