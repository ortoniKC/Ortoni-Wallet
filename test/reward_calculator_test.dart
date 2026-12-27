import 'package:flutter_test/flutter_test.dart';
import 'package:ortoni_wallet/models/credit_card_models.dart';
import 'package:ortoni_wallet/services/ai_card_prompt_service.dart';
import 'package:ortoni_wallet/services/reward_calculator_service.dart';

void main() {
  const calculator = RewardCalculatorService();

  group('RewardCalculatorService', () {
    test('recommends Axis Flipkart on Flipkart (5% vs 0.5%)', () {
      final result = calculator.evaluate(
        amount: 10000,
        category: MerchantCategory.flipkart,
        paymentMode: PaymentMode.online,
      );

      expect(result.recommendedCard?.id, 'axis_flipkart');
      final axis = result.estimates.firstWhere((e) => e.card.id == 'axis_flipkart');
      final idfc = result.estimates.firstWhere((e) => e.card.id == 'idfc_select');
      expect(axis.rewardValueInr, 500.0);
      expect(axis.effectiveRatePercent, 5.0);
      expect(idfc.rewardValueInr, 49.5);
    });

    test('recommends Axis Flipkart on Myntra (7.5%) and respects ₹4,000 cap', () {
      final result = calculator.evaluate(
        amount: 100000,
        category: MerchantCategory.myntra,
        paymentMode: PaymentMode.online,
      );

      expect(result.recommendedCard?.id, 'axis_flipkart');
      final axis = result.estimates.firstWhere((e) => e.card.id == 'axis_flipkart');
      expect(axis.rewardValueInr, 4000.0);
      expect(axis.capNote, contains('Capped at ₹4000'));
    });

    test('recommends IDFC Select on Utilities when only Axis & IDFC are enabled (1X vs 0%)', () {
      final twoCards = defaultCreditCards()
          .where((c) => c.id == 'axis_flipkart' || c.id == 'idfc_select')
          .toList();
      final result = calculator.evaluate(
        amount: 3000,
        category: MerchantCategory.utilities,
        paymentMode: PaymentMode.online,
        cards: twoCards,
      );

      expect(result.recommendedCard?.id, 'idfc_select');
      final axis = result.estimates.firstWhere((e) => e.card.id == 'axis_flipkart');
      final idfc = result.estimates.firstWhere((e) => e.card.id == 'idfc_select');
      expect(axis.isExcluded, isTrue);
      expect(axis.rewardValueInr, 0.0);
      expect(idfc.rewardValueInr, 5.0);
      expect(idfc.rewardPoints, 20);
    });

    test('recommends IDFC Select on General Online when > ₹20k threshold crossed (10X vs 1%)', () {
      final result = calculator.evaluate(
        amount: 15000,
        category: MerchantCategory.generalOnline,
        paymentMode: PaymentMode.online,
        hasCrossedIdfc20kThreshold: true,
      );

      expect(result.recommendedCard?.id, 'idfc_select');
      final axis = result.estimates.firstWhere((e) => e.card.id == 'axis_flipkart');
      final idfc = result.estimates.firstWhere((e) => e.card.id == 'idfc_select');
      expect(idfc.rewardValueInr, 250.0);
      expect(axis.rewardValueInr, 150.0);
    });

    test('recommends IDFC Select on Birthday spend (10X)', () {
      final result = calculator.evaluate(
        amount: 6000,
        category: MerchantCategory.diningAndGroceries,
        paymentMode: PaymentMode.cardSwipe,
        isBirthdaySpend: true,
      );

      expect(result.recommendedCard?.id, 'idfc_select');
      final axis = result.estimates.firstWhere((e) => e.card.id == 'axis_flipkart');
      final idfc = result.estimates.firstWhere((e) => e.card.id == 'idfc_select');
      expect(idfc.rewardValueInr, 100.0);
      expect(axis.rewardValueInr, 60.0);
    });

    test('returns null recommendation when EMI mode is selected', () {
      final result = calculator.evaluate(
        amount: 20000,
        category: MerchantCategory.flipkart,
        paymentMode: PaymentMode.emi,
      );

      expect(result.recommendedCard, isNull);
      for (final est in result.estimates) {
        expect(est.isExcluded, isTrue);
      }
    });

    test('handles zero and negative spend amounts gracefully', () {
      final zeroResult = calculator.evaluate(
        amount: 0,
        category: MerchantCategory.flipkart,
        paymentMode: PaymentMode.online,
      );
      expect(zeroResult.recommendedCard, isNull);

      final negativeResult = calculator.evaluate(
        amount: -500,
        category: MerchantCategory.myntra,
        paymentMode: PaymentMode.online,
      );
      expect(negativeResult.recommendedCard, isNull);
    });

    test('handles UPI payment mode (Axis excluded, IDFC earns)', () {
      final result = calculator.evaluate(
        amount: 3000,
        category: MerchantCategory.diningAndGroceries,
        paymentMode: PaymentMode.upi,
      );

      expect(result.recommendedCard?.id, 'idfc_select');
      final axis = result.estimates.firstWhere((e) => e.card.id == 'axis_flipkart');
      final idfc = result.estimates.firstWhere((e) => e.card.id == 'idfc_select');
      expect(axis.isExcluded, isTrue);
      expect(idfc.rewardValueInr, 15.0);
    });

    test('splits single large spend above ₹20,000 into 3X + 10X on IDFC Select', () {
      final result = calculator.evaluate(
        amount: 50000,
        category: MerchantCategory.generalOnline,
        paymentMode: PaymentMode.online,
        hasCrossedIdfc20kThreshold: false,
      );

      expect(result.recommendedCard?.id, 'idfc_select');
      final idfc = result.estimates.firstWhere((e) => e.card.id == 'idfc_select');
      expect(idfc.rewardPoints, 2399);
      expect(idfc.rewardValueInr, 599.75);
    });

    test('evaluates custom AI-imported card alongside built-in cards', () {
      const sbiCashback = CreditCardRuleConfig(
        id: 'sbi_cashback',
        name: 'SBI Cashback',
        shortName: 'SBI Cashback',
        rewardType: RewardModelType.cashbackPercent,
        baseRate: 1.0,
        categoryRates: {
          'generalOnline': 5.0,
          'flipkart': 5.0,
        },
        excludedCategories: ['fuel', 'rent', 'utilities'],
        excludedPaymentModes: ['emi'],
      );

      final result = calculator.evaluate(
        amount: 10000,
        category: MerchantCategory.generalOnline,
        paymentMode: PaymentMode.online,
        cards: [...defaultCreditCards(), sbiCashback],
      );

      expect(result.recommendedCard?.id, 'sbi_cashback');
      expect(result.estimates.first.rewardValueInr, 500.0);
    });

    test('recommends Amazon Pay ICICI on Amazon (5% vs Axis 1%)', () {
      final result = calculator.evaluate(
        amount: 5000,
        category: MerchantCategory.amazon,
        paymentMode: PaymentMode.online,
      );

      expect(result.recommendedCard?.id, 'amazon_pay_icici');
      final amazon =
          result.estimates.firstWhere((e) => e.card.id == 'amazon_pay_icici');
      final axis =
          result.estimates.firstWhere((e) => e.card.id == 'axis_flipkart');
      expect(amazon.rewardValueInr, 250.0);
      expect(axis.rewardValueInr, 50.0);
    });
  });

  group('AiCardPromptService', () {
    test('builds prompt containing card name and schema', () {
      final prompt = AiCardPromptService.buildPrompt('HDFC Millennia');
      expect(prompt, contains('HDFC Millennia'));
      expect(prompt, contains('cashbackPercent'));
      expect(prompt, contains('rewardPoints'));
    });

    test('parses AI JSON wrapped in markdown fences', () {
      const raw = '''
```json
{
  "id": "hdfc_millennia",
  "name": "HDFC Millennia",
  "shortName": "Millennia",
  "tagline": "5% Cashback Card",
  "rewardType": "cashbackPercent",
  "baseRate": 1.0,
  "pointValueInr": 1.0,
  "categoryRates": {
    "flipkart": 5.0,
    "myntra": 5.0
  },
  "excludedCategories": ["fuel", "rent"],
  "excludedPaymentModes": ["emi"]
}
```
''';

      final card = AiCardPromptService.parseCardJson(raw);
      expect(card.id, 'hdfc_millennia');
      expect(card.name, 'HDFC Millennia');
      expect(card.categoryRates['flipkart'], 5.0);
      expect(card.isEnabled, isTrue);
      expect(card.isBuiltIn, isFalse);
    });

    test('returns null recommendation with tie verdict when top cards tie', () {
      final tiedCards = defaultCreditCards()
          .where((c) => c.id == 'axis_flipkart' || c.id == 'amazon_pay_icici')
          .toList();
      final result = calculator.evaluate(
        amount: 5000,
        category: MerchantCategory.generalOnline,
        paymentMode: PaymentMode.online,
        cards: tiedCards,
      );

      expect(result.recommendedCard, isNull);
      expect(result.verdictTitle, contains('Tie:'));
      expect(result.verdictSubtitle, contains('Both earn ₹50.00'));
    });

    test('throws FormatException on invalid AI response', () {
      expect(
        () => AiCardPromptService.parseCardJson('not valid json'),
        throwsFormatException,
      );
      expect(
        () => AiCardPromptService.parseCardJson(
          '{"name": "Bad Card", "rewardType": "miles"}',
        ),
        throwsFormatException,
      );
      expect(
        () => AiCardPromptService.parseCardJson(
          '{"name": "Bad Card", "categoryRates": {"unknownMerchant": 5}}',
        ),
        throwsFormatException,
      );
      expect(
        () => AiCardPromptService.parseCardJson(
          '{"name": "Bad Card", "baseRate": -1.0}',
        ),
        throwsFormatException,
      );
      expect(
        () => AiCardPromptService.parseCardJson(
          '{"name": "Bad Card", "spendBlockInr": 0}',
        ),
        throwsFormatException,
      );
      expect(
        () => AiCardPromptService.parseCardJson(
          '{"name": "Bad Card", "pointValueInr": 0}',
        ),
        throwsFormatException,
      );
    });
  });
}
