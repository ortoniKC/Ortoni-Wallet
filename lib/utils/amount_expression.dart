import 'dart:math' as math;

/// Evaluates simple `+` and `-` arithmetic expressions for amount inputs
/// (e.g. `"5000+2000"` -> `7000.0`, `"5000 + 2000 - 500"` -> `6500.0`).
///
/// - Trailing operators while typing (e.g. `"5000+"`) evaluate the prefix (`5000.0`).
/// - Results are clamped to `>= 0.0` since expense/spend amounts are non-negative.
double evaluateAmountExpression(String raw) {
  final cleaned = raw.replaceAll(',', '').replaceAll(' ', '').trim();
  if (cleaned.isEmpty) return 0.0;

  double total = 0.0;
  int index = 0;
  int sign = 1;

  while (index < cleaned.length) {
    final ch = cleaned[index];
    if (ch == '+') {
      sign = 1;
      index++;
      continue;
    }
    if (ch == '-') {
      sign = -1;
      index++;
      continue;
    }

    final start = index;
    while (index < cleaned.length &&
        cleaned[index] != '+' &&
        cleaned[index] != '-') {
      index++;
    }
    final token = cleaned.substring(start, index);
    final value = double.tryParse(token);
    if (value != null) {
      total += sign * value;
    }
    sign = 1;
  }

  return math.max(0.0, total);
}

/// Returns true if [raw] contains an arithmetic operator (`+` or `-`)
/// after an initial digit.
bool hasAmountOperator(String raw) {
  final cleaned = raw.trim();
  if (cleaned.isEmpty) return false;
  return cleaned.contains('+') ||
      (cleaned.length > 1 && cleaned.substring(1).contains('-'));
}

/// Returns true if [raw] contains any malformed numeric term such as `100.5.2`.
/// Trailing partial decimal points while typing (e.g. `100.`) are allowed.
bool hasInvalidAmountToken(String raw) {
  final cleaned = raw.replaceAll(',', '').replaceAll(' ', '').trim();
  if (cleaned.isEmpty) return false;

  int index = 0;
  while (index < cleaned.length) {
    final ch = cleaned[index];
    if (ch == '+' || ch == '-') {
      index++;
      continue;
    }

    final start = index;
    while (index < cleaned.length &&
        cleaned[index] != '+' &&
        cleaned[index] != '-') {
      index++;
    }
    final token = cleaned.substring(start, index);
    if (token == '.' || double.tryParse(token) == null) {
      return true;
    }
  }

  return false;
}

/// Formats a numeric amount for editable text inputs without truncating
/// meaningful decimal precision or adding trailing `.00` to whole numbers.
String formatEditableAmount(double value) {
  if (value <= 0) return '';
  if (value == value.roundToDouble()) return value.toStringAsFixed(0);
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

