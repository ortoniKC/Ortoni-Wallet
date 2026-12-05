import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ortoni_wallet/main.dart';
import 'package:ortoni_wallet/services/biometric_auth_service.dart';
import 'package:ortoni_wallet/services/expense_storage_service.dart';

class _AlwaysPassAuthService implements BiometricAuthService {
  @override
  Future<bool> authenticate() async => true;
}

Widget _buildTestApp(ExpenseStorageService storage) {
  return SaveOnExpenseApp(
    storageService: storage,
    authService: _AlwaysPassAuthService(),
    initialDate: DateTime(2026, 11, 30),
  );
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    180,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('SaveOnExpenseApp has 2 tabs, system theme default, and checklist categories',
      (WidgetTester tester) async {
    final storage = ExpenseStorageService();
    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    // App title and default month
    expect(find.text('Ortoni Wallet'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);

    // Exactly 2 navigation destinations
    expect(find.text('Expenses'), findsOneWidget);
    expect(find.text('Credit Rewards'), findsOneWidget);

    expect(find.byKey(const Key('expense_breakdown_chart')), findsOneWidget);

    // Scroll through checklist categories
    await _scrollTo(tester, find.text('EMI'));
    expect(find.text('EMI'), findsOneWidget);
    expect(find.text('Prepayment'), findsOneWidget);

    await _scrollTo(tester, find.text('Others'));
    expect(find.text('Savings'), findsOneWidget);
    expect(find.text('Bills & utilities'), findsOneWidget);
    expect(find.text('Living & Groceries'), findsOneWidget);
    expect(find.text('Health & Insurance'), findsOneWidget);
    expect(find.text('Others'), findsOneWidget);

    // Switch to Credit Rewards tab
    await tester.tap(find.text('Credit Rewards'));
    await tester.pumpAndSettle();

    expect(find.text('Use Axis Bank Flipkart Card'), findsOneWidget);
    expect(find.text('Spend Amount'), findsOneWidget);
    expect(find.text('Merchant Category'), findsOneWidget);
    expect(find.text('Payment Mode'), findsOneWidget);
    expect(find.byKey(const Key('all_merchants_btn')), findsOneWidget);

    await _scrollTo(tester, find.byKey(const Key('reward_comparison_chart')));
    expect(find.byKey(const Key('reward_comparison_chart')), findsOneWidget);
  });

  testWidgets('Tapping Savings opens subcategory sheet with MF, ELSS, NPS, RD, Chit fund & Gold',
      (WidgetTester tester) async {
    final storage = ExpenseStorageService();
    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.byKey(const Key('savings_row_tap')));
    await tester.tap(find.byKey(const Key('savings_row_tap')));
    await tester.pumpAndSettle();

    expect(find.text('Savings Breakdown'), findsOneWidget);
    expect(find.text('MF'), findsOneWidget);
    expect(find.text('ELSS'), findsOneWidget);
    expect(find.text('NPS'), findsOneWidget);
    expect(find.text('RD'), findsOneWidget);
    expect(find.text('Chit fund'), findsOneWidget);
    expect(find.text('Gold'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('savings_sub_mf')), '5000');
    await tester.enterText(find.byKey(const Key('savings_sub_gold')), '2000');
    await tester.tap(find.byKey(const Key('sub_dialog_save')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('amount_display_savings')),
        matching: find.text('₹7,000'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Tapping EMI opens subcategory sheet with House loan, Gold loan & CC bill',
      (WidgetTester tester) async {
    final storage = ExpenseStorageService();
    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.byKey(const Key('emi_row_tap')));
    await tester.tap(find.byKey(const Key('emi_row_tap')));
    await tester.pumpAndSettle();

    expect(find.text('EMI Breakdown'), findsOneWidget);
    expect(find.text('House loan'), findsOneWidget);
    expect(find.text('Gold loan'), findsOneWidget);
    expect(find.text('CC bill'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('emi_sub_house_loan')), '20000');
    await tester.enterText(find.byKey(const Key('emi_sub_cc_bill')), '5000');
    await tester.tap(find.byKey(const Key('sub_dialog_save')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('amount_display_emi')),
        matching: find.text('₹25,000'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Tapping Prepayment opens subcategory sheet with House & Gold',
      (WidgetTester tester) async {
    final storage = ExpenseStorageService();
    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.byKey(const Key('prepayment_row_tap')));
    await tester.tap(find.byKey(const Key('prepayment_row_tap')));
    await tester.pumpAndSettle();

    expect(find.text('Prepayment Breakdown'), findsOneWidget);
    expect(find.text('House'), findsOneWidget);
    expect(find.text('Gold'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('prepayment_sub_house')),
      '30000',
    );
    await tester.enterText(
      find.byKey(const Key('prepayment_sub_gold')),
      '10000',
    );
    await tester.tap(find.byKey(const Key('sub_dialog_save')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('amount_display_prepayment')),
        matching: find.text('₹40,000'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Tapping Bills & utilities opens subcategory sheet with House maintenance, EB bill, Gas bill & Fuel',
      (WidgetTester tester) async {
    final storage = ExpenseStorageService();
    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.byKey(const Key('bills_utilities_row_tap')));
    await tester.tap(find.byKey(const Key('bills_utilities_row_tap')));
    await tester.pumpAndSettle();

    expect(find.text('Bills & utilities Breakdown'), findsOneWidget);
    expect(find.text('House maintenance'), findsOneWidget);
    expect(find.text('EB bill'), findsOneWidget);
    expect(find.text('Gas bill'), findsOneWidget);
    expect(find.text('Fuel'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('bills_utilities_sub_house_maintenance')),
      '3000',
    );
    await tester.enterText(
      find.byKey(const Key('bills_utilities_sub_eb_bill')),
      '2500',
    );
    await tester.tap(find.byKey(const Key('sub_dialog_save')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('amount_display_bills_utilities')),
        matching: find.text('₹5,500'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('Tapping Living & Groceries opens subcategory sheet and Clear ₹0 resets subAmounts',
      (WidgetTester tester) async {
    final storage = ExpenseStorageService();
    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.byKey(const Key('living_groceries_row_tap')));
    await tester.tap(find.byKey(const Key('living_groceries_row_tap')));
    await tester.pumpAndSettle();

    expect(find.text('Living & Groceries Breakdown'), findsOneWidget);
    expect(find.text('Grocery'), findsOneWidget);
    expect(find.text('Parents'), findsOneWidget);
    expect(find.text('Others'), findsWidgets);

    await tester.enterText(
      find.byKey(const Key('living_groceries_sub_grocery')),
      '8000',
    );
    await tester.enterText(
      find.byKey(const Key('living_groceries_sub_parents')),
      '7000',
    );
    await tester.tap(find.byKey(const Key('sub_dialog_save')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('amount_display_living_groceries')),
        matching: find.text('₹15,000'),
      ),
      findsOneWidget,
    );

    // Reopen and tap Clear ₹0 -> Save
    await tester.tap(find.byKey(const Key('living_groceries_row_tap')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear ₹0'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sub_dialog_save')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('living_groceries_row_tap')));
    await tester.pumpAndSettle();

    final groceryField = tester.widget<TextField>(
      find.byKey(const Key('living_groceries_sub_grocery')),
    );
    final parentsField = tester.widget<TextField>(
      find.byKey(const Key('living_groceries_sub_parents')),
    );
    expect(groceryField.controller?.text, isEmpty);
    expect(parentsField.controller?.text, isEmpty);
  });

  testWidgets('SettingsPage opens as full page with Categories, My Cards, and Appearance at bottom',
      (WidgetTester tester) async {
    final storage = ExpenseStorageService();
    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_settings_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Personalize App'), findsOneWidget);
    expect(find.text('Expense Categories'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('add_category_btn')),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byKey(const Key('add_category_btn')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('add_card_ai_btn')),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('My Credit Cards'), findsOneWidget);
    expect(find.text('Axis Bank Flipkart'), findsOneWidget);
    expect(find.text('IDFC FIRST Select'), findsOneWidget);
    expect(find.text('Amazon Pay ICICI'), findsOneWidget);
    expect(find.byKey(const Key('add_card_ai_btn')), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('theme_segmented_control')),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.byKey(const Key('theme_segmented_control')), findsOneWidget);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
    expect(find.text('Dark'), findsOneWidget);
  });

  testWidgets('Supports + and - inline calculations in category and subcategory inputs',
      (WidgetTester tester) async {
    final storage = ExpenseStorageService();
    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    // Test single category (Health & Insurance) with 5000+2000
    await _scrollTo(tester, find.byKey(const Key('health_insurance_row_tap')));
    await tester.tap(find.byKey(const Key('health_insurance_row_tap')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('amount_health_insurance')),
      '5000+2000',
    );
    await tester.pumpAndSettle();
    expect(find.text('= ₹7,000'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sub_dialog_save')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('amount_display_health_insurance')),
        matching: find.text('₹7,000'),
      ),
      findsOneWidget,
    );

    // Test subcategory (Savings -> MF) with 10000-2500
    await _scrollTo(tester, find.byKey(const Key('savings_row_tap')));
    await tester.tap(find.byKey(const Key('savings_row_tap')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('savings_sub_mf')),
      '10000-2500',
    );
    await tester.tap(find.byKey(const Key('sub_dialog_save')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byKey(const Key('amount_display_savings')),
        matching: find.text('₹7,500'),
      ),
      findsOneWidget,
    );
  });
}
