# AGENTS.md — Ortoni Wallet

This document is the authoritative guide for AI coding agents working on **Ortoni Wallet** (`ortoni_wallet`). Read this before making changes so you understand all existing functionality, architectural invariants, and past bug-fix learnings.

> **Maintenance Rule for AI Agents:**
> Whenever you add a new feature, change storage/navigation/theme invariants, or resolve a non-obvious bug, **update this `AGENTS.md`** in the same task—recording the new capability under **Existing Functionality** and any root-cause lesson under **Learnings & Gotchas**.

---

## 1. Project Overview
- **App Name:** Ortoni Wallet (`OrtoniWalletApp` in `lib/main.dart`)
- **Stack:** Flutter (Material 3, `useMaterial3: true`), Dart `>=3.2.0 <4.0.0`
- **Storage:** 100% local via `SharedPreferences` (`ExpenseStorageService`) — no backend or cloud sync
- **Supported Targets:** Android, iOS, macOS, Web (`linux/` and `windows/` folders were intentionally removed)
- **Key Dependencies (`pubspec.yaml`):** `intl`, `local_auth`, `shared_preferences`, `share_plus`, `file_picker`, `path_provider`

---

## 2. Verification Commands
Always run tests after edits:
```sh
flutter test --reporter expanded
flutter analyze --no-fatal-infos
```
> Note: `flutter analyze` on newer Flutter SDKs may emit `info`-level `deprecated_member_use` notices for `package:flutter/material.dart`; treat errors, warnings, and project lints as blockers. CI runs both checks via `.github/workflows/flutter_ci.yml`.

---

## 3. Repository Structure

### `lib/`
- `lib/main.dart` — Entry point (`main`), loads initial `ThemeMode`, wraps `HomeScreen` in `AppLockGate`.
- `lib/theme/app_theme.dart` — Ultra-Minimal Editorial `AppTheme.lightTheme` & `AppTheme.darkTheme` (`logoNavy` `#0E3B36`, `logoMintTeal` `#5EEAD4`, `logoGold` `#F5B942`, `logoIvory` `#F6F4EE`, `inkDark` `#14181F`, Obsidian `#0B0D11`).
- `lib/models/expense_models.dart` — `RecurrenceRule` (`monthly`, `alternateMonth`, `oneTime`), `SubcategoryConfig`, `CategoryConfig`, `CategoryExpenseItem`, `MonthlyExpenseRecord` (including `additionalIncomeSources`), `defaultAdditionalIncomeSubcategories`, and `defaultExpenseTemplate()`.
- `lib/models/credit_card_models.dart` — `MerchantCategory`, `PaymentMode`, `RewardModelType`, `CreditCardRuleConfig`, `CardRewardEstimate`, `RewardRecommendation`, and `defaultCreditCards()` (Axis Bank Flipkart, IDFC FIRST Select, Amazon Pay ICICI).
- `lib/services/expense_storage_service.dart` — `ExpenseStorageService`, `LoadMonthResult`, `AppBackupData` (`schemaVersion`, `hideSummary`, `skippedCorruptCount`), `BackupImportMode` (`replaceAll`, `merge`).
- `lib/services/reward_calculator_service.dart` — `RewardCalculatorService` evaluating best card, ties (`recommendedCard: null`), & split-tier rewards (e.g. IDFC 20k threshold).
- `lib/services/ai_card_prompt_service.dart` — `AiCardPromptService` generating AI prompts and strictly validating JSON card rules (including markdown-fenced JSON).
- `lib/services/biometric_auth_service.dart` — `BiometricAuthService` & `LocalBiometricAuthService` (tracks lockout error messaging).
- `lib/utils/amount_expression.dart` — `evaluateAmountExpression`, `hasAmountOperator`, `hasInvalidAmountToken`, and `formatEditableAmount` for inline `+` / `-` calculations.
- `lib/utils/backup_file_helper.dart` (+ `_io.dart`, `_web.dart`) — Conditional helper writing backup `.json` files into `<Downloads or Documents>/Ortoni Wallet/` on native platforms and in-memory `XFile` on web.
- `lib/widgets/fintech_ui.dart` — Shared design tokens (`AppTokens`), contrast helpers (`readableAccentColor`, `contrastForegroundFor`), and accessible components (`FintechPill`, `FintechSwitch`, `FintechSegmentedControl`, `FintechBottomSheetFrame`, `FloatingPillNavBar`, `AnimatedCurrencyText`, `AnimatedCheckCircle`).
- `lib/widgets/expense_charts.dart` — `ExpenseBreakdownDonutChart` and `RewardComparisonBarChart`.
- `lib/widgets/app_lock_gate.dart` — `AppLockGate` biometric lock screen with a 30-second background grace period and exception-safe `try/finally` recovery.
- `lib/screens/home_screen.dart` — `HomeScreen` hosting the `IndexedStack` + `FloatingPillNavBar` (`ExpensesTab`, `RewardsTab`) and Settings navigation (flushing debounced salary saves).
- `lib/screens/expenses_tab.dart` — Monthly salary input (debounced save + privacy mask), Additional Income sheet, month/year picker, carry-forward indicator, donut chart, category checklist, `_CategoryAmountSheet`, and shared `_QuickMathBar`.
- `lib/screens/rewards_tab.dart` — Spend amount input, merchant picker (`_MerchantPickerSheet`), payment mode, dynamic threshold/birthday toggles, and card reward ranking.
- `lib/screens/settings_page.dart` — Full-screen **Personalize App** page (`Expense Categories` with icon picker & Undo/Reset confirm, `My Credit Cards` with ID dedup & Undo, `Backup & Restore` with error handling, `Appearance`, `About Ortoni Wallet`), plus `_CategoryEditorPage`, `_AiCardImportPage`, `_ExportBackupSheet`, and `_ImportBackupSheet`.
- `lib/screens/about_page.dart` — `AboutPage` with `FintechSegmentedControl<int>` switching between **About** (app info, author details, privacy) and **Donate** (UPI `ortoni@axl`, Buy Me a Coffee, PayPal).

### `test/`
- `test/amount_expression_test.dart` — Unit tests for `+` / `-` expression parsing, invalid tokens, and decimal formatting.
- `test/app_lock_test.dart` — Widget tests for `AppLockGate` auth, 30s grace period, and exception recovery.
- `test/expense_models_test.dart` — Unit tests for expense models.
- `test/expense_storage_test.dart` — Unit tests for carry-forward, flat-amount `alternateMonth`, template subcategory diff syncing, card upgrades, malformed backup validation, and `merge`/`replaceAll` backup semantics.
- `test/reward_calculator_test.dart` — Unit tests for reward calculation, tie verdicts, and strict AI card JSON validation.
- `test/widget_test.dart` — End-to-end widget tests for tabs, state retention, sheets, `+`/`-` inputs, privacy toggle, Additional Income, focus handling, AppBar layout, Settings, Backup & Restore, About/Donate, and `320px`/`1.6x` textScaler responsiveness.

---

## 4. Existing Functionality & Domain Rules

1. **Top-Level `HomeScreen` Layout**
   - Currently hosts 2 tabs (`Expenses` and `Credit Rewards`) in `FloatingPillNavBar` backed by `IndexedStack` so switching tabs preserves state (selected month, filters, scroll offset, reward inputs). Planned Phase 2 evolves this to 3 tabs (`Expenses · Insights · Rewards`).

2. **Monthly Expenses, Additional Income & Carry-Forward (`ExpensesTab` + `ExpenseStorageService`)**
   - Each saved month is stored under `monthly_expense_YYYY-MM`.
   - Salary edits are debounced (`300ms`) and flushed on focus loss, month change, opening sheets/Settings, and `dispose()`. Rapid month switching uses a `_loadRequestId` guard.
   - `Hide Summary` (`hide_summary_amounts`) masks balance, usage %, hero totals, chart totals, row amounts, Additional Income, `salary_input` text, and `salary_input` `= ₹...` `suffixText`.
   - `Additional Income` (`additionalIncomeSources`) supports `Stock Profit`, `Dividend`, `Bonus`, `Freelance`, and `Other` (while preserving unknown keys on save).
   - `ExpenseBreakdownDonutChart` collapses cleanly when `₹0` is allocated (and expands automatically when expenses exist or via `toggle_spending_breakdown_btn`).
   - Checklist supports an `All | Pending` filter pill (`checklist_filter_pill`), per-category proportion bars, and an inline `Mark as Paid` toggle (`sheet_paid_toggle`) inside `_CategoryAmountSheet`.
   - Once a month is saved, it keeps its own snapshot intact even if the category template is later edited.
   - `syncTemplateAdditionsToMonth` diffs subcategories by ID (not length) and appends newly added subcategories to the currently active saved month without dropping existing ones.
   - Unsaved/new months are built from `loadExpenseTemplate()` and carry forward from the most recent prior saved month using `RecurrenceRule` (honoring category recurrence for flat unsplit amounts as well):
     - `monthly`: carries forward every month.
     - `alternateMonth`: carries forward only when `(targetMonthIndex - sourceMonthIndex) % 2 == 0` (e.g., EB bill).
     - `oneTime`: resets to `0` on new months (e.g., Fuel).
   - `hasSavedMonth(year, month)` checks whether a snapshot already exists for that month.

3. **Inline `+` and `-` Amount Calculator (`amount_expression.dart`)**
   - `salary_input`, single-category amounts, subcategory amounts, additional income inputs, and rewards spend inputs accept digits, `.`, `+`, and `-` (`FilteringTextInputFormatter.allow(RegExp(r'[\d.+\-]'))`).
   - Live `= ₹...` preview appears via `hasAmountOperator(...)` and `evaluateAmountExpression(...)`; malformed tokens like `100.5.2` trigger inline validation feedback via `hasInvalidAmountToken(...)`.
   - `formatEditableAmount(...)` avoids truncating decimals when editing.
   - `_CategoryAmountSheet` and `_AdditionalIncomeSheet` share `_QuickMathBar` (`+`, `−`, `+₹500/+₹1000/+₹5000`).

4. **Credit Card Rewards Optimizer (`RewardsTab` + `RewardCalculatorService`)**
   - Uses a matte dark editorial Verdict card with a card accent stripe (`verdict_title`, reward value + effective `% back`), streamlined Spend Input card (dynamic threshold card label), `RewardComparisonBarChart`, and `Card Breakdown` comparison tiles.
   - Ties return `recommendedCard: null` with a clear `'Tie: ...'` verdict so no arbitrary card is crowned `'Best'`.
   - Evaluates enabled cards by merchant category, payment mode (e.g. UPI exclusion on Axis vs IDFC), threshold splits (e.g. IDFC `> ₹20,000` `3X + 10X`), birthday spend, and quarterly caps (`quarterlyCapsInr`).
   - Users can toggle cards, remove custom cards (with Undo), or add new cards via `_AiCardImportPage` (`AiCardPromptService`, deduplicating card IDs and strictly validating schema/keys/bounds).

5. **Personalize App (`SettingsPage`)**
   - Sections in order:
     1. **Expense Categories** (add/edit/delete with Undo, icon picker, subcategory ID deduplication, recurrence rules, Reset confirmation dialog).
     2. **My Credit Cards** (enable/disable, remove custom cards with Undo, **Add Card via AI Prompt**).
     3. **Backup & Restore** (directly below **My Credit Cards**).
     4. **Appearance** (`FintechSegmentedControl<ThemeMode>`: `Auto` | `Light` | `Dark`).
     5. **About Ortoni Wallet** (opens `AboutPage`).
   - **Template Save SnackBar Rule:** `_saveTemplate` only shows `'Changes apply to new months. Current saved month remains unchanged.'` when `hasSavedMonth(refDate.year, refDate.month)` is `true`, `isAddition` is `false`, and `syncTemplateAdditionsToMonth` returned `false`.

6. **Backup & Restore (`AppBackupData` + `SettingsPage`)**
   - Exports a single JSON containing `schemaVersion`/`version`, `monthlyRecords` (all historical `monthly_expense_*`), `expenseTemplate`, `creditCards`, `themeMode`, and `hideSummary`.
   - `AppBackupData.parseJsonString` and model `fromJson` factories validate nested types and month/year ranges (`month` `1..12`), throwing `FormatException` (never `TypeError`) on malformed inputs.
   - `merge` preserves local `themeMode` and `hideSummary`; `replaceAll` clears missing sections and restores `hideSummary` (defaulting to `false`).
   - Export sheet supports **Save .json File** (`FilePicker.saveFile`), **Share .json File** (written to `Ortoni Wallet/` via `createOrtoniBackupXFile` + `SharePlus`), and **Copy JSON to Clipboard**, with `try/catch` error SnackBars and corrupt-skip warnings.
   - Import sheet supports **Choose .json File** (`FilePicker.pickFiles`) or **Paste Backup JSON**, previews counts/date, and lets the user choose **Merge** or **Replace All**.

7. **About & Donate (`AboutPage`)**
   - Uses `FintechSegmentedControl<int>` (`About` | `Donate`).
   - **Donate** tab includes tap-to-copy cards for UPI (`ortoni@axl` / `Koushik Chatterjee`), Buy Me a Coffee (`https://buymeacoffee.com/letcode`), and PayPal (`https://paypal.me/koushik1677?country.x=IN&locale.x=en_GB`).

---

## 5. Learnings & Gotchas (Do Not Repeat These Mistakes)

1. **Salary Input Focus Retention Across Modals/Routes**
   - **Problem:** Tapping a category card, month picker, settings icon, or nav bar consumed the tap before the outer `GestureDetector` could unfocus `salary_input`. When a bottom sheet or page was dismissed via the back button, Flutter restored focus to `salary_input`, reopening its keyboard.
   - **Rule:** Keep `onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus()` on `salary_input`, and call `FocusManager.instance.primaryFocus?.unfocus()` (plus `flushPendingSalarySave()` when navigating to Settings) before opening modal sheets, navigating to Settings, or switching tabs.

2. **`AppBar` Trailing `RenderFlex` Overflow on Narrow Widths**
   - **Problem:** `AppBar` wraps `actions` in a `Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch)`. Fixed-width children can overflow horizontally on narrow viewports.
   - **Rule:** In `HomeScreen`'s `AppBar`, keep the trailing action wrapped in `Flexible` + `FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight)` and set `maxLines: 1, overflow: TextOverflow.ellipsis` on the title.

3. **`file_picker` v13.4.1 API & Web Compatibility**
   - **Problem:** `file_picker` 13.x removed `FilePicker.platform.pickFiles`, `withData`, and `PlatformFile.bytes`. Also, importing `dart:io` directly breaks web builds.
   - **Rule:** Use `FilePicker.pickFiles(...)` (returns `Future<List<PlatformFile>>`), read via `picked.xFile.readAsString()`, and use `FilePicker.saveFile(...)` for saving. Never import `dart:io` in shared UI files; use conditional imports (`lib/utils/backup_file_helper.dart`).

4. **Export Folder Naming (`Ortoni Wallet` vs `Saved shares`)**
   - **Problem:** Passing `XFile.fromData` directly to `SharePlus.instance.share` on Android writes into `share_plus`'s cache (`Saved shares`).
   - **Rule:** Write native share files into `<Downloads or Documents>/Ortoni Wallet/` via `createOrtoniBackupXFile`, and offer `FilePicker.saveFile` as the primary **Save .json File** action.

5. **`FintechSegmentedControl` Constructor Signature**
   - **Rule:** `FintechSegmentedControl<T>` takes `selected:` (not `value:`) and `items: List<({T value, String label, IconData? icon})>` (not `options:`).

6. **Biometric Lock in Chrome / Widget Tests**
   - `AppLockGate` triggers `BiometricAuthService.authenticate()` on cold launch. In widget tests, always inject a mock `BiometricAuthService` (like `_AlwaysPassAuthService` in `test/widget_test.dart`). Never add required members to `BiometricAuthService` without keeping mocks compatible.

7. **Widget Test Scroll Order in `SettingsPage`**
   - When scrolling `SettingsPage`'s `ListView` in tests, `scrollUntilVisible` with a large delta (`180`) can overshoot section headers above target buttons. Scroll in smaller steps (`100`) to headers/items in top-to-bottom order.

8. **Editorial UI, Contrast & Row Overflow Safety**
   - Header rows like `Monthly Checklist`, `REMAINING BALANCE`, `Merchant Category`, `Card Breakdown`, and chart rows must wrap text titles in `Expanded`/`Flexible` with `maxLines: 1, overflow: TextOverflow.ellipsis`.
   - Use `readableAccentColor` for custom card/category colors as text/icons on light surfaces, and `contrastForegroundFor` for foregrounds inside solid accent fills (`FintechSwitch` thumb, `AnimatedCheckCircle` checkmark).
   - Wrap `InkWell` inside a `Material` when placed inside colored containers so tap ripples remain visible.
   - `ExpensesTab` and `RewardsTab` use `108px` bottom padding to clear the frosted `FloatingPillNavBar`.

9. **JSON Deserialization Type Safety**
   - Always check `is Map<String, dynamic>` / `is List` before casting decoded JSON fields so `ImportBackupSheet` and `AiCardPromptService` throw catchable `FormatException`s rather than crashing with `TypeError`.

10. **Privacy Masking Must Cover Expression Previews**
    - `obscureText: _hideSummary` does **not** mask `InputDecoration.suffixText`; explicitly suppress `= ₹...` previews whenever `_hideSummary` is `true`.
