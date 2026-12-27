import 'dart:convert';
import '../models/credit_card_models.dart';

/// Builds a copy-ready prompt for Gemini / ChatGPT and parses the JSON response
/// into a [CreditCardRuleConfig] for Ortoni Wallet.
class AiCardPromptService {
  const AiCardPromptService._();

  static String buildPrompt(String cardName) {
    final cleanName = cardName.trim();
    final categories = MerchantCategory.values.map((c) => c.name).join(', ');
    final modes = PaymentMode.values.map((m) => m.name).join(', ');

    return '''
Return ONLY valid JSON (no markdown, no explanation) describing the actual Indian credit card reward rules for "$cleanName" using this exact schema:

{
  "id": "snake_case_card_id",
  "name": "$cleanName",
  "shortName": "Short Name",
  "tagline": "Cashback or Reward Points Credit Card",
  "accentColorValue": 4283385573,
  "rewardType": "cashbackPercent" or "rewardPoints",
  "baseRate": 1.0,
  "spendBlockInr": 100.0,
  "pointValueInr": 1.0,
  "categoryRates": {
    "flipkart": 5.0
  },
  "quarterlyCapsInr": {
    "flipkart": 4000.0
  },
  "excludedCategories": ["fuel", "rent"],
  "excludedPaymentModes": ["emi"],
  "thresholdAmountInr": null,
  "aboveThresholdRate": null,
  "birthdayRate": null,
  "thresholdExcludedCategories": [],
  "notes": "Brief 1-line summary"
}

Rules:
- For cashback cards: set "rewardType": "cashbackPercent", "pointValueInr": 1.0, "baseRate": base % (e.g. 1.0 for 1%), and "categoryRates" as % values.
- For points cards: set "rewardType": "rewardPoints", "spendBlockInr": spend per block (e.g. 150), "pointValueInr": INR value per 1 point (e.g. 0.25), "baseRate": base points per block, and "categoryRates" as points per block.
- Valid category keys: $categories
- Valid payment mode keys: $modes
''';
  }

  /// Parses raw AI output (supports ```json ... ``` code fences or plain JSON).
  /// Throws [FormatException] for malformed JSON or invalid reward rule values.
  static CreditCardRuleConfig parseCardJson(String rawResponse) {
    var cleaned = rawResponse.trim();
    if (cleaned.startsWith('```')) {
      final firstNewline = cleaned.indexOf('\n');
      if (firstNewline != -1) {
        cleaned = cleaned.substring(firstNewline + 1);
      }
      if (cleaned.endsWith('```')) {
        cleaned = cleaned.substring(0, cleaned.length - 3);
      }
      cleaned = cleaned.trim();
    }

    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) {
      throw const FormatException('No valid JSON object found in AI response.');
    }

    final jsonString = cleaned.substring(start, end + 1);
    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonString);
    } catch (_) {
      throw const FormatException('Invalid JSON syntax in AI response.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('AI response must be a JSON object.');
    }

    final rawRewardType = decoded['rewardType']?.toString();
    if (rawRewardType != null && RewardModelType.tryParse(rawRewardType) == null) {
      throw FormatException(
        'Unknown rewardType "$rawRewardType". Use "cashbackPercent" or "rewardPoints".',
      );
    }

    final validCategories = MerchantCategory.values.map((c) => c.name).toSet();
    final validModes = PaymentMode.values.map((m) => m.name).toSet();

    void validateRateMap(dynamic rawMap, String field) {
      if (rawMap == null) return;
      if (rawMap is! Map<String, dynamic>) {
        throw FormatException('"$field" must be a JSON object.');
      }
      for (final entry in rawMap.entries) {
        if (!validCategories.contains(entry.key)) {
          throw FormatException('Unknown category "${entry.key}" in $field.');
        }
        final val = entry.value;
        if (val is! num || !val.isFinite || val < 0) {
          throw FormatException('Invalid rate for "${entry.key}" in $field.');
        }
      }
    }

    void validateKeyList(dynamic rawList, String field, Set<String> allowed) {
      if (rawList == null) return;
      if (rawList is! List) {
        throw FormatException('"$field" must be a JSON list.');
      }
      for (final item in rawList) {
        final key = item.toString();
        if (!allowed.contains(key)) {
          throw FormatException('Unknown key "$key" in $field.');
        }
      }
    }

    validateRateMap(decoded['categoryRates'], 'categoryRates');
    validateRateMap(decoded['quarterlyCapsInr'], 'quarterlyCapsInr');
    validateKeyList(
      decoded['excludedCategories'],
      'excludedCategories',
      validCategories,
    );
    validateKeyList(
      decoded['thresholdExcludedCategories'],
      'thresholdExcludedCategories',
      validCategories,
    );
    validateKeyList(
      decoded['excludedPaymentModes'],
      'excludedPaymentModes',
      validModes,
    );

    final parsed = CreditCardRuleConfig.fromJson(decoded);
    if (parsed.name.trim().isEmpty) {
      throw const FormatException('Card name is missing in JSON.');
    }
    if (parsed.baseRate < 0 || !parsed.baseRate.isFinite) {
      throw const FormatException('baseRate must be a non-negative number.');
    }
    if (parsed.spendBlockInr <= 0 || !parsed.spendBlockInr.isFinite) {
      throw const FormatException('spendBlockInr must be greater than 0.');
    }
    if (parsed.pointValueInr <= 0 || !parsed.pointValueInr.isFinite) {
      throw const FormatException('pointValueInr must be greater than 0.');
    }
    if (parsed.thresholdAmountInr != null && parsed.thresholdAmountInr! <= 0) {
      throw const FormatException('thresholdAmountInr must be greater than 0.');
    }
    if (parsed.aboveThresholdRate != null && parsed.aboveThresholdRate! < 0) {
      throw const FormatException('aboveThresholdRate cannot be negative.');
    }
    if (parsed.birthdayRate != null && parsed.birthdayRate! < 0) {
      throw const FormatException('birthdayRate cannot be negative.');
    }

    return parsed.copyWith(isBuiltIn: false, isEnabled: true);
  }
}
