import 'dart:convert';
import '../models/credit_card_models.dart';

/// Builds a copy-ready prompt for Gemini / ChatGPT and parses the JSON response
/// into a [CreditCardRuleConfig] for Save on Expense.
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
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
    final parsed = CreditCardRuleConfig.fromJson(decoded);
    if (parsed.name.trim().isEmpty) {
      throw const FormatException('Card name is missing in JSON.');
    }
    return parsed.copyWith(isBuiltIn: false, isEnabled: true);
  }
}
