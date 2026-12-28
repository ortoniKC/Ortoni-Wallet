import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ortoni_wallet/main.dart';
import 'package:ortoni_wallet/models/expense_models.dart';
import 'package:ortoni_wallet/models/goal_models.dart';
import 'package:ortoni_wallet/services/android_bridge_service.dart';
import 'package:ortoni_wallet/services/biometric_auth_service.dart';
import 'package:ortoni_wallet/services/expense_storage_service.dart';
import 'package:ortoni_wallet/services/notification_service.dart';

class _AlwaysPassAuthService implements BiometricAuthService {
  @override
  Future<bool> authenticate() async => true;
}

Widget _buildTestApp(ExpenseStorageService storage) {
  return OrtoniWalletApp(
    storageService: storage,
    authService: _AlwaysPassAuthService(),
    notificationService: const NoopNotificationService(),
    androidBridgeService: const NoopAndroidBridgeService(),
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

  testWidgets('OrtoniWalletApp has 3 tabs, system theme default, and checklist categories',
      (WidgetTester tester) async {
    final storage = ExpenseStorageService();
    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    // App title and default month
    expect(find.text('Ortoni Wallet'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);

    // Exactly 3 navigation destinations
    expect(find.text('Expenses'), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('Rewards'), findsOneWidget);

    expect(find.byKey(const Key('expense_breakdown_chart')), findsOneWidget);

    // Scroll through checklist categories
    await _scrollTo(tester, find.text('EMI'));
    expect(find.text('EMI'), findsOneWidget);
    expect(find.text('Prepayment'), findsOneWidget);

    await _scrollTo(tester, find.text('Others'));
    expect(find.text('Savings'), findsWidgets);
    expect(find.text('Bills & utilities'), findsOneWidget);
    expect(find.text('Living & Groceries'), findsOneWidget);
    expect(find.text('Health & Insurance'), findsOneWidget);
    expect(find.text('Others'), findsOneWidget);

    // Switch to Rewards tab
    await tester.tap(find.text('Rewards'));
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
      find.text('My Credit Cards'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('My Credit Cards'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Axis Bank Flipkart'),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Axis Bank Flipkart'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('add_card_ai_btn')),
      100,
      scrollable: find.byType(Scrollable).last,
    );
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

    await tester.scrollUntilVisible(
      find.byKey(const Key('open_about_page_btn')),
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.byKey(const Key('open_about_page_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_about_page_btn')));
    await tester.pumpAndSettle();

    expect(find.text('About Ortoni Wallet'), findsOneWidget);
    expect(find.text('Version 1.0.0'), findsOneWidget);
    expect(find.text('Koushik Chatterjee'), findsOneWidget);
    expect(find.text('koushik350@gmail.com'), findsOneWidget);

    // Switch to Donate tab inside AboutPage
    await tester.tap(find.text('Donate'));
    await tester.pumpAndSettle();

    expect(find.text('ortoni@axl'), findsOneWidget);
    expect(find.text('Buy Me a Coffee'), findsOneWidget);
    expect(find.text('PayPal'), findsOneWidget);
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

    final singleInput = tester.widget<TextField>(
      find.byKey(const Key('amount_health_insurance')),
    );
    expect(
      singleInput.keyboardType,
      const TextInputType.numberWithOptions(decimal: true, signed: true),
    );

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

  testWidgets('Salary input does not regain focus after dismissing another input sheet',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    final salaryEditableFinder = find.descendant(
      of: find.byKey(const Key('salary_input')),
      matching: find.byType(EditableText),
    );

    await tester.tap(find.byKey(const Key('salary_input')));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(salaryEditableFinder).focusNode.hasFocus, isTrue);

    await _scrollTo(tester, find.byKey(const Key('health_insurance_row_tap')));
    await tester.tap(find.byKey(const Key('health_insurance_row_tap')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('amount_health_insurance')), findsOneWidget);

    // Simulate pressing the back button to close the category sheet
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('amount_health_insurance')), findsNothing);
    expect(tester.widget<EditableText>(salaryEditableFinder).focusNode.hasFocus, isFalse);
  });

  testWidgets('HomeScreen AppBar renders settings action without overflow',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('open_settings_btn')), findsOneWidget);
  });

  testWidgets('SettingsPage Backup & Restore section opens Export and Import sheets',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_settings_btn')));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('Backup & Restore'));
    expect(find.text('Backup & Restore'), findsOneWidget);

    await _scrollTo(tester, find.byKey(const Key('export_backup_btn')));
    expect(find.byKey(const Key('export_backup_btn')), findsOneWidget);

    await _scrollTo(tester, find.byKey(const Key('import_backup_btn')));
    expect(find.byKey(const Key('import_backup_btn')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('export_backup_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('export_backup_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('save_backup_file_btn')), findsOneWidget);
    expect(find.byKey(const Key('share_backup_file_btn')), findsOneWidget);
    expect(find.byKey(const Key('copy_backup_json_btn')), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('import_backup_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pick_backup_file_btn')), findsOneWidget);
    expect(find.byKey(const Key('import_backup_json_input')), findsOneWidget);

    final backupJson = (await storage.exportBackup()).toPrettyJsonString();
    await tester.enterText(
      find.byKey(const Key('import_backup_json_input')),
      backupJson,
    );
    await tester.tap(find.byKey(const Key('preview_backup_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('confirm_restore_backup_btn')), findsOneWidget);
    expect(find.text('Merge'), findsOneWidget);
    expect(find.text('Replace All'), findsOneWidget);
  });

  testWidgets(
      'Saving category shows snackbar only when current month is already saved',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    // Unsaved current month (2026-11): saving template updates it directly, so no snackbar.
    await tester.tap(find.byKey(const Key('open_settings_btn')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Savings').first);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('cat_save_btn')));
    await tester.pumpAndSettle();

    const msg =
        'Changes apply to new months. Current saved month remains unchanged.';
    expect(find.text(msg), findsNothing);

    // Go back and save a change in current month (2026-11).
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('salary_input')), '50000');
    await tester.pumpAndSettle();

    // Now current month is saved -> saving category shows the snackbar.
    await tester.tap(find.byKey(const Key('open_settings_btn')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Savings').first);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('cat_save_btn')));
    await tester.pumpAndSettle();

    expect(find.text(msg), findsOneWidget);
  });

  testWidgets(
      'Collapsible Spending Breakdown, Mark as Paid in sheet, and Pending filter work',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    // When ₹0 allocated, chart starts collapsed cleanly; tapping expands empty_chart.
    expect(find.byKey(const Key('empty_chart')), findsNothing);
    await tester.tap(find.byKey(const Key('toggle_spending_breakdown_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('empty_chart')), findsOneWidget);

    // Enter amount & mark Paid from inside _CategoryAmountSheet.
    await _scrollTo(tester, find.byKey(const Key('health_insurance_row_tap')));
    await tester.tap(find.byKey(const Key('health_insurance_row_tap')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('amount_health_insurance')),
      '3500',
    );
    await tester.tap(find.byKey(const Key('sheet_paid_toggle')));
    await tester.tap(find.byKey(const Key('sub_dialog_save')));
    await tester.pumpAndSettle();

    // Scroll back up to Monthly Checklist header and check completion & Pending filter.
    await tester.scrollUntilVisible(
      find.byKey(const Key('checklist_filter_pill')),
      -120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('1 / 7 done'), findsOneWidget);

    await tester.tap(find.byKey(const Key('checklist_filter_pill')));
    await tester.pumpAndSettle();

    expect(find.text('Pending'), findsOneWidget);
    expect(find.byKey(const Key('health_insurance_row_tap')), findsNothing);
  });

  testWidgets('Eye icon toggles summary amounts visibility',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('salary_input')), '60000');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hidden_balance_text')), findsNothing);

    await tester.tap(find.byKey(const Key('toggle_summary_privacy_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hidden_balance_text')), findsOneWidget);
    expect(find.text('••% used'), findsOneWidget);

    // Re-mount app and verify hidden state is persisted.
    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hidden_balance_text')), findsOneWidget);

    await tester.tap(find.byKey(const Key('toggle_summary_privacy_btn')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hidden_balance_text')), findsNothing);
  });

  testWidgets('Additional Income subcategories add to salary in summary',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('salary_input')), '50000');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('additional_income_row')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('income_sub_stock_profit')),
      '10000',
    );
    await tester.enterText(
      find.byKey(const Key('income_sub_dividend')),
      '2500',
    );
    await tester.tap(find.byKey(const Key('additional_income_save')));
    await tester.pumpAndSettle();

    expect(find.text('+₹12,500'), findsOneWidget);
    // Remaining balance should reflect 50000 + 12500 = 62500.
    expect(find.text('₹62,500'), findsOneWidget);
  });

  testWidgets('Hide summary masks evaluated salary expression suffix',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('salary_input')), '50000+5000');
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byKey(const Key('salary_input'))).decoration?.suffixText,
      ' = ₹55,000',
    );

    await tester.tap(find.byKey(const Key('toggle_summary_privacy_btn')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<TextField>(find.byKey(const Key('salary_input'))).decoration?.suffixText,
      isNull,
    );
  });

  testWidgets('Switching tabs preserves RewardsTab spend amount state',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('reward_amount_input')), '12345');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Expenses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(
      find.byKey(const Key('reward_amount_input')),
    );
    expect(field.controller?.text, '12345');
  });

  testWidgets('InsightsTab shows empty state, then renders multi-month trends and category history',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('insights_empty_state')), findsOneWidget);

    // Save two months of data and reload via Expenses -> Insights switch.
    var oct = MonthlyExpenseRecord(year: 2026, month: 10, salary: 100000);
    oct = oct.updateItem(
      oct.items.firstWhere((i) => i.categoryId == 'emi').copyWith(amount: 25000, isChecked: true),
    );
    oct = oct.updateItem(
      oct.items.firstWhere((i) => i.categoryId == 'savings').copyWith(amount: 20000, isChecked: true),
    );
    var nov = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
    nov = nov.updateItem(
      nov.items.firstWhere((i) => i.categoryId == 'emi').copyWith(amount: 20000, isChecked: true),
    );
    nov = nov.updateItem(
      nov.items.firstWhere((i) => i.categoryId == 'savings').copyWith(amount: 25000, isChecked: true),
    );
    await storage.saveMonthRecord(oct);
    await storage.saveMonthRecord(nov);

    await tester.tap(find.text('Expenses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('insights_empty_state')), findsNothing);
    expect(find.byKey(const Key('monthly_trend_chart')), findsOneWidget);
    expect(find.text('80.0%'), findsOneWidget); // (100k - 20k) / 100k

    // Toggle privacy mode on Insights tab.
    await tester.tap(find.byKey(const Key('insights_privacy_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('hidden_trend_chart')), findsOneWidget);
    await tester.tap(find.byKey(const Key('insights_privacy_btn')));
    await tester.pumpAndSettle();

    // Open category history drill-down sheet.
    await _scrollTo(tester, find.byKey(const Key('history_tile_emi')));
    await tester.tap(find.byKey(const Key('history_tile_emi')));
    await tester.pumpAndSettle();
    expect(find.text('Oct 2026'), findsOneWidget);
    expect(find.text('Nov 2026'), findsOneWidget);
  });

  testWidgets('Renders Expenses, Insights, Goals, and Rewards without overflow at 320px and 1.6x text scale',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();
    var nov = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
    nov = nov.updateItem(
      nov.items
          .firstWhere((i) => i.categoryId == 'emi')
          .copyWith(amount: 25000, dueDayOfMonth: 5),
    );
    nov = nov.updateItem(
      nov.items.firstWhere((i) => i.categoryId == 'savings').copyWith(amount: 15000),
    );
    await storage.saveMonthRecord(nov);
    await storage.saveSavingsGoals([
      SavingsGoal(
        id: 'ef',
        name: 'Emergency Fund',
        targetAmount: 150000,
        isEmergencyFund: true,
        links: const [GoalLink(categoryId: 'savings')],
        createdAt: DateTime(2026, 11, 1),
      ),
    ]);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 740),
          textScaler: TextScaler.linear(1.6),
        ),
        child: _buildTestApp(storage),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Rewards'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('InsightsTab Goals mode creates Emergency Fund, adjusts balance, and masks privacy',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();
    var nov = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
    nov = nov.updateItem(
      nov.items
          .firstWhere((i) => i.categoryId == 'emi')
          .copyWith(amount: 20000, isChecked: true),
    );
    nov = nov.updateItem(
      nov.items
          .firstWhere((i) => i.categoryId == 'savings')
          .copyWith(amount: 15000, isChecked: true),
    );
    await storage.saveMonthRecord(nov);

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('goals_empty_state')), findsOneWidget);

    await tester.tap(find.byKey(const Key('create_emergency_fund_btn')));
    await tester.pumpAndSettle();

    // Preset target = 6 * 20,000 = 1,20,000.
    final targetField = tester.widget<TextField>(
      find.byKey(const Key('goal_target_input')),
    );
    expect(targetField.controller?.text, '120000');

    // Link savings category.
    await tester.ensureVisible(find.byKey(const Key('goal_link_savings')));
    await tester.tap(find.byKey(const Key('goal_link_savings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('goal_save_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Emergency Fund'), findsOneWidget);
    expect(find.text('₹15,000'), findsOneWidget);

    // Add manual top-up of 5,000 -> total 20,000.
    final adjustBtn = find.text('Top-up / Withdraw');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -240));
    await tester.pumpAndSettle();
    await tester.ensureVisible(adjustBtn);
    await tester.pumpAndSettle();
    await tester.tap(adjustBtn);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('goal_adj_amount_input')),
      '5000',
    );
    await tester.tap(find.byKey(const Key('goal_adj_save_btn')));
    await tester.pumpAndSettle();
    expect(find.text('₹20,000'), findsOneWidget);

    // Toggle privacy mode on Goals.
    await tester.tap(find.byKey(const Key('insights_goals_privacy_btn')));
    await tester.pumpAndSettle();
    expect(find.text('₹ •••••'), findsOneWidget);
  });

  testWidgets('ExpensesTab displays due badge on unpaid bills and hides when paid',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();
    var nov = MonthlyExpenseRecord(year: 2026, month: 11, salary: 100000);
    nov = nov.updateItem(
      nov.items
          .firstWhere((i) => i.categoryId == 'emi')
          .copyWith(amount: 20000, dueDayOfMonth: 5, isChecked: false),
    );
    await storage.saveMonthRecord(nov);

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.byKey(const Key('due_badge_emi')));
    expect(find.text('Due 5th'), findsOneWidget);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 140));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('checkbox_emi')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('due_badge_emi')), findsNothing);
  });

  testWidgets('SettingsPage renders Reminders section and toggles Bill Due Reminders',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final storage = ExpenseStorageService();

    await tester.pumpWidget(_buildTestApp(storage));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_settings_btn')));
    await tester.pumpAndSettle();

    final remindersTitle = find.text('Reminders');
    await tester.scrollUntilVisible(
      remindersTitle,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(remindersTitle);
    await tester.pumpAndSettle();

    expect(find.text('Bill Due Reminders'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('reminder_bills_switch')),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('reminder_bills_switch')));
    await tester.pumpAndSettle();

    expect((await storage.loadReminderSettings()).billRemindersEnabled, isTrue);
    expect(find.text('On due day'), findsOneWidget);
  });
}
