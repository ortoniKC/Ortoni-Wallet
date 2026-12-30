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
- **Key Dependencies (`pubspec.yaml`):** `intl`, `local_auth`, `shared_preferences`, `share_plus`, `file_picker`, `path_provider`, `flutter_local_notifications`, `timezone`, `package_info_plus`

---

## 2. Verification Commands
Always run tests after edits:
```sh
flutter test --reporter expanded
flutter analyze --no-fatal-infos
flutter build web --release && (cd e2e && npm test)
```
> Note: `flutter analyze` on newer Flutter SDKs may emit `info`-level `deprecated_member_use` notices for `package:flutter/material.dart`; treat errors, warnings, and project lints as blockers. CI runs Flutter checks + `flutter build apk --debug` AND the Playwright Web E2E suite (uploading `e2e/ortoni-report/`) via `.github/workflows/flutter_ci.yml`, while `.github/workflows/release_apk.yml` builds & attaches an R8-minified release `.apk` on `v*` tags.

---

## 3. Repository Structure

### `lib/`
- `lib/main.dart` — Entry point (`main`), loads initial `ThemeMode`, wraps `HomeScreen` in `AppLockGate`, threads optional `NotificationService` & `AndroidBridgeService`.
- `lib/theme/app_theme.dart` — Ultra-Minimal Editorial `AppTheme.lightTheme` & `AppTheme.darkTheme` (`logoNavy` `#0E3B36`, `logoMintTeal` `#5EEAD4`, `logoGold` `#F5B942`, `logoIvory` `#F6F4EE`, `inkDark` `#14181F`, Obsidian `#0B0D11`).
- `lib/models/expense_models.dart` — `RecurrenceRule` (`monthly`, `alternateMonth`, `oneTime`), `CategoryType` (`expense`, `savings`, with legacy `inferFrom`), `SubcategoryConfig`, `CategoryConfig` (with optional `dueDayOfMonth`), `CategoryExpenseItem` (with optional `dueDayOfMonth`), `MonthlyExpenseRecord` (`totalExpenses`, `totalSavings`, `allocatedSavingsRate`, `netSavingsRate`, `additionalIncomeSources`), `defaultAdditionalIncomeSubcategories`, and `defaultExpenseTemplate()`.
- `lib/models/goal_models.dart` — `GoalLink`, `GoalAdjustment`, `SavingsGoal`, `GoalProgressSnapshot`, and `GoalProgressCalculator` (idempotent `monthKey::linkKey` keying, link dedup, trailing 3-month pace & ETA).
- `lib/models/reminder_models.dart` — `ReminderSettings`, `lastDayOfMonth`, `clampDueDate`, and `formatOrdinalDay`.
- `lib/models/credit_card_models.dart` — `MerchantCategory`, `PaymentMode`, `RewardModelType`, `CreditCardRuleConfig`, `CardRewardEstimate`, `RewardRecommendation`, and `defaultCreditCards()` (Axis Bank Flipkart, IDFC FIRST Select, Amazon Pay ICICI).
- `lib/services/expense_storage_service.dart` — `ExpenseStorageService` (`loadAllMonthlyRecords`, goals/reminders/`lastBackupAt` CRUD), `LoadMonthResult`, `AppBackupData` (`schemaVersion: 3`, `hideSummary`, `savingsGoals`, `reminderSettings`, `lastBackupAt`, `skippedCorruptCount`), `BackupImportMode` (`replaceAll`, `merge`).
- `lib/services/insights_service.dart` — `InsightsService`, `InsightsRange` (`3M`/`6M`/`12M`/`All`), `MonthlyInsightPoint`, `CategoryHistorySeries`, `InsightsSummary`.
- `lib/services/notification_service.dart` — Pure `ScheduledReminder` & `buildReminderSchedule`, `NotificationService`, `NoopNotificationService`, and Android `LocalNotificationService` (`flutter_local_notifications` v23.2.0 named-arg APIs, `AndroidScheduleMode.inexactAllowWhileIdle`).
- `lib/services/android_bridge_service.dart` — Pure `WidgetSnapshot` & `buildWidgetSnapshot`, `AndroidBridgeService`, `NoopAndroidBridgeService`, and `MethodChannelAndroidBridgeService` (`com.letcode.in/android_bridge`) communicating with native `MainActivity.kt` & `OrtoniWalletWidgetProvider.kt`.
- `lib/services/reward_calculator_service.dart` — `RewardCalculatorService` evaluating best card, ties (`recommendedCard: null`), & split-tier rewards (e.g. IDFC 20k threshold).
- `lib/services/ai_card_prompt_service.dart` — `AiCardPromptService` generating AI prompts and strictly validating JSON card rules (including markdown-fenced JSON).
- `lib/services/biometric_auth_service.dart` — `BiometricAuthService` & `LocalBiometricAuthService` (tracks lockout error messaging).
- `lib/utils/amount_expression.dart` — `evaluateAmountExpression`, `hasAmountOperator`, `hasInvalidAmountToken`, and `formatEditableAmount` for inline `+` / `-` calculations.
- `lib/utils/backup_file_helper.dart` (+ `_io.dart`, `_web.dart`) — Conditional helper writing backup `.json` files into `<Downloads or Documents>/Ortoni Wallet/` on native platforms and in-memory `XFile` on web.
- `lib/widgets/fintech_ui.dart` — Shared design tokens (`AppTokens`), contrast helpers (`readableAccentColor`, `contrastForegroundFor`), and accessible components (`FintechPill`, `FintechSwitch`, `FintechSegmentedControl`, `FintechBottomSheetFrame`, `FloatingPillNavBar`, `AnimatedCurrencyText`, `AnimatedCheckCircle`).
- `lib/widgets/expense_charts.dart` — `ExpenseBreakdownDonutChart` (with Expenses vs Savings split pills) and `RewardComparisonBarChart`.
- `lib/widgets/insights_charts.dart` — `MonthlyTrendBarChart` and `CategoryHistoryBars` (custom lightweight painters, privacy-aware).
- `lib/widgets/app_lock_gate.dart` — `AppLockGate` biometric lock screen with a 30-second background grace period and exception-safe `try/finally` recovery.
- `lib/screens/home_screen.dart` — `HomeScreen` hosting the 3-tab `IndexedStack` + `FloatingPillNavBar` (`ExpensesTab`, `InsightsTab`, `RewardsTab`), Settings navigation, and Android shortcut/widget routing (gated behind `AppLockGate`).
- `lib/screens/expenses_tab.dart` — Monthly salary input (debounced save + privacy mask), Additional Income sheet, hero true Expenses vs Saved split + savings rate line, month/year picker, carry-forward indicator, donut chart, category checklist (`Savings` and unpaid `Due Xth` pills in a responsive `Wrap`), `_CategoryAmountSheet`, shared `_QuickMathBar`, reminder re-sync, and privacy-safe home-screen widget sync.
- `lib/screens/insights_tab.dart` — `InsightsTab` with `Trends | Goals` switcher (`FintechSegmentedControl<int>`): Trends (`3M | 6M | 12M | All`, matte dark Net Savings Rate hero card, `MonthlyTrendBarChart`, tappable `Category History` drill-down sheets) and Goals (Emergency Fund `6× avgExpenses` preset, `_GoalEditorSheet`, `_GoalAdjustmentSheet`, pace/ETA, Undo delete, privacy masking).
- `lib/screens/rewards_tab.dart` — Spend amount input, merchant picker (`_MerchantPickerSheet`), payment mode, dynamic threshold/birthday toggles, and card reward ranking.
- `lib/screens/settings_page.dart` — Full-screen **Personalize App** page (`Expense Categories` with `CategoryType` & `dueDayOfMonth` picker, icon picker & Undo/Reset confirm, `My Credit Cards` with ID dedup & Undo, `Backup & Restore` recording `lastBackupAt`, `Reminders` opt-in local notifications, `Appearance`, `About Ortoni Wallet`), plus `_CategoryEditorPage`, `_AiCardImportPage`, `_ExportBackupSheet`, and `_ImportBackupSheet`.
- `lib/screens/about_page.dart` — `AboutPage` with dynamic `package_info_plus` version and `FintechSegmentedControl<int>` switching between **About** (app info, author `koushik350@gmail.com`, privacy) and **Donate** (UPI `ortoni@axl`, Buy Me a Coffee, PayPal).

### `test/`
- `test/amount_expression_test.dart` — Unit tests for `+` / `-` expression parsing, invalid tokens, and decimal formatting.
- `test/android_bridge_test.dart` — Unit & widget tests for `buildWidgetSnapshot` (visible, masked `₹••••`, over-budget, next due bill) and cold/warm launcher shortcut routing.
- `test/app_lock_test.dart` — Widget tests for `AppLockGate` auth, 30s grace period, and exception recovery.
- `test/expense_models_test.dart` — Unit tests for expense models, `CategoryType` inference/override, and true savings rates.
- `test/expense_storage_test.dart` — Unit tests for carry-forward, flat-amount `alternateMonth`, template subcategory & `dueDayOfMonth` diff syncing, `loadAllMonthlyRecords`, v1/v3 backup migration & round-trip, card upgrades, malformed backup validation, and `merge`/`replaceAll` backup semantics.
- `test/goal_models_test.dart` — Unit tests for `GoalProgressCalculator` idempotency, parent+subcategory dedup, top-ups/withdrawals, pace/ETA, and `SavingsGoal.fromJson` validation.
- `test/insights_service_test.dart` — Unit tests for multi-month aggregation, range slicing, zero-income months, and negative remaining balances.
- `test/notification_schedule_test.dart` — Unit tests for `clampDueDate`, `formatOrdinalDay`, and `buildReminderSchedule` (skipping paid bills, privacy-safe copy, rollover wrap, backup reminder).
- `test/reward_calculator_test.dart` — Unit tests for reward calculation, tie verdicts, and strict AI card JSON validation.
- `test/widget_test.dart` — End-to-end widget tests for 3 tabs, state retention, `InsightsTab` Trends & Goals flows, due-day badges, Settings Reminders, sheets, `+`/`-` inputs, privacy toggle, Additional Income, focus handling, AppBar layout, Backup & Restore, About/Donate, and `320px`/`1.6x` textScaler responsiveness.

---

## 4. Existing Functionality & Domain Rules

1. **Three-Tab `HomeScreen` Layout**
   - Hosts 3 tabs (`Expenses`, `Insights`, `Rewards`) in `FloatingPillNavBar` backed by `IndexedStack` so switching tabs preserves state (selected month, filters, scroll offset, reward inputs).
   - Switching to `Insights` flushes pending salary saves and calls `InsightsTabState.reload()`; switching back to `Expenses` syncs `_hideSummary` via `reloadHideSummary()`.
   - Secondary screens (`SettingsPage`, `AboutPage`) stay in the header / Settings stack.

2. **Monthly Expenses, Additional Income, Savings Separation & Carry-Forward (`ExpensesTab` + `ExpenseStorageService`)**
   - Each saved month is stored under `monthly_expense_YYYY-MM`.
   - `CategoryType` (`expense` | `savings`) separates living/debt expenses from money set aside as savings. Legacy v1 records/templates without `categoryType` auto-infer `CategoryType.savings` for `savings`/SIP/investment-named categories while preserving explicit user overrides.
   - `MonthlyExpenseRecord` exposes `totalExpenses` (expense items only), `totalSavings` (savings items only), `totalAllocated` (sum of both), `remainingBalance` (`totalIncome - totalAllocated`), `allocatedSavingsRate` (`totalSavings / totalIncome`), and `netSavingsRate` (`(totalIncome - totalExpenses) / totalIncome`).
   - Salary edits are debounced (`300ms`) and flushed on focus loss, month change, opening sheets/Settings, switching to `Insights`, and `dispose()`. Rapid month switching uses a `_loadRequestId` guard.
   - `Hide Summary` (`hide_summary_amounts`) masks balance, usage %, hero totals, chart totals, trend charts, savings rates, row amounts, Additional Income, `salary_input` text, and `salary_input` `= ₹...` `suffixText`.
   - `Additional Income` (`additionalIncomeSources`) supports `Stock Profit`, `Dividend`, `Bonus`, `Freelance`, and `Other` (while preserving unknown keys on save).
   - `ExpenseBreakdownDonutChart` collapses cleanly when `₹0` is allocated and shows `Expenses %` vs `Savings %` pills when savings are funded.
   - Checklist supports an `All | Pending` filter pill (`checklist_filter_pill`), per-category proportion bars, compact `Savings` pills on savings categories, and an inline `Mark as Paid` toggle (`sheet_paid_toggle`) inside `_CategoryAmountSheet`.
   - Once a month is saved, it keeps its own snapshot intact even if the category template is later edited.
   - `syncTemplateAdditionsToMonth` diffs subcategories by ID (not length) and appends newly added subcategories to the currently active saved month without dropping existing ones.
   - Unsaved/new months are built from `loadExpenseTemplate()` and carry forward from the most recent prior saved month using `RecurrenceRule` (honoring category recurrence for flat unsplit amounts as well):
     - `monthly`: carries forward every month.
     - `alternateMonth`: carries forward only when `(targetMonthIndex - sourceMonthIndex) % 2 == 0` (e.g., EB bill).
     - `oneTime`: resets to `0` on new months (e.g., Fuel).
   - `hasSavedMonth(year, month)` checks whether a snapshot already exists for that month.

3. **Insights, Trends & Savings Goals (`InsightsTab` + `InsightsService` + `GoalProgressCalculator`)**
   - `FintechSegmentedControl<int>` switches between **Trends** (`3M`, `6M`, `12M`, `All` ranges over all saved `monthly_expense_*` snapshots via `loadAllMonthlyRecords()`, matte dark **Net Savings Rate** hero card, `MonthlyTrendBarChart`, and tappable **Category History** drill-down sheets) and **Goals**.
   - **Goals** auto-feed from linked `CategoryType.savings` categories or subcategories (deduplicating parent+subcategory links and keying contributions deterministically as `monthKey::linkKey` so toggling paid/unpaid or editing amounts never double-counts). Supports manual **Top-up / Withdraw** adjustments, **Emergency Fund** preset (`6×` avg monthly expenses), trailing 3-month pace & projected completion month, Undo delete, and Privacy Mode masking.

4. **Inline `+` and `-` Amount Calculator (`amount_expression.dart`)**
   - `salary_input`, single-category amounts, subcategory amounts, additional income inputs, goal target/adjustment inputs, and rewards spend inputs accept digits, `.`, `+`, and `-` (`FilteringTextInputFormatter.allow(RegExp(r'[\d.+\-]'))`).
   - Live `= ₹...` preview appears via `hasAmountOperator(...)` and `evaluateAmountExpression(...)`; malformed tokens like `100.5.2` trigger inline validation feedback via `hasInvalidAmountToken(...)`.
   - `formatEditableAmount(...)` avoids truncating decimals when editing.
   - `_CategoryAmountSheet` and `_AdditionalIncomeSheet` share `_QuickMathBar` (`+`, `−`, `+₹500/+₹1000/+₹5000`).

5. **Credit Card Rewards Optimizer (`RewardsTab` + `RewardCalculatorService`)**
   - Uses a matte dark editorial Verdict card with a card accent stripe (`verdict_title`, reward value + effective `% back`), streamlined Spend Input card (dynamic threshold card label), `RewardComparisonBarChart`, and `Card Breakdown` comparison tiles.
   - Ties return `recommendedCard: null` with a clear `'Tie: ...'` verdict so no arbitrary card is crowned `'Best'`.
   - Evaluates enabled cards by merchant category, payment mode (e.g. UPI exclusion on Axis vs IDFC), threshold splits (e.g. IDFC `> ₹20,000` `3X + 10X`), birthday spend, and quarterly caps (`quarterlyCapsInr`).
   - Users can toggle cards, remove custom cards (with Undo), or add new cards via `_AiCardImportPage` (`AiCardPromptService`, deduplicating card IDs and strictly validating schema/keys/bounds).

6. **Due Dates & Opt-in Local Android Reminders (`ReminderSettings` + `NotificationService`)**
   - Categories carry an optional `dueDayOfMonth` (`1..31`), synced into the active saved month by `syncTemplateAdditionsToMonth`. Unpaid checklist items render `Due Xth` pills (rose accent if due today or overdue in the current month) inside a responsive `Wrap` alongside `Savings` pills.
   - Uses `flutter_local_notifications` v23.2.0 (named-arg APIs) with `AndroidScheduleMode.inexactAllowWhileIdle`, `POST_NOTIFICATIONS`, and `RECEIVE_BOOT_COMPLETED` (NO `SCHEDULE_EXACT_ALARM` permission; Android desugaring enabled via `desugar_jdk_libs:2.1.4`).
   - Notification permission is requested **only** when the user explicitly toggles a reminder ON in Settings.
   - `buildReminderSchedule` clamps due days `29..31` to valid calendar dates, skips already-paid categories in the current month, schedules month-start rollover & periodic backup reminders (from `lastBackupAt`), and omits exact rupee amounts when `hideSummary` is `true`.

7. **Personalize App (`SettingsPage`)**
   - Sections in order:
     1. **Expense Categories** (add/edit/delete with Undo, `CategoryType` selector, optional `dueDayOfMonth` picker, icon picker, subcategory ID deduplication, recurrence rules, Reset confirmation dialog).
     2. **My Credit Cards** (enable/disable, remove custom cards with Undo, **Add Card via AI Prompt**).
     3. **Backup & Restore** (directly below **My Credit Cards**; displays `Last backup:` date).
     4. **Reminders** (`Bill Due Reminders` with `0..3` lead days + time picker, `Month-Start Rollover`, `Periodic Backup Reminder`).
     5. **Appearance** (`FintechSegmentedControl<ThemeMode>`: `Auto` | `Light` | `Dark`).
     6. **About Ortoni Wallet** (opens `AboutPage`).
   - **Template Save SnackBar Rule:** `_saveTemplate` only shows `'Changes apply to new months. Current saved month remains unchanged.'` when `hasSavedMonth(refDate.year, refDate.month)` is `true`, `isAddition` is `false`, and `syncTemplateAdditionsToMonth` returned `false`.

8. **Backup & Restore (`AppBackupData` + `SettingsPage`)**
   - Exports a single JSON containing `schemaVersion: 3` / `version: 3`, `monthlyRecords` (all historical `monthly_expense_*`), `expenseTemplate`, `creditCards`, `savingsGoals`, `reminderSettings`, `lastBackupAt`, `themeMode`, and `hideSummary`.
   - Backward-compatible with v1/v2 backups (auto-infers `categoryType` and defaults missing Phase 3 fields safely).
   - `AppBackupData.parseJsonString` and model `fromJson` factories validate nested types and month/year ranges (`month` `1..12`), throwing `FormatException` (never `TypeError`) on malformed inputs.
   - `merge` merges `savingsGoals` by ID and preserves local `themeMode`, `hideSummary`, `reminderSettings`, and `lastBackupAt`; `replaceAll` clears missing sections and restores `hideSummary`/`savingsGoals`/`reminderSettings`/`lastBackupAt`.
   - Export sheet supports **Save .json File** (`FilePicker.saveFile`), **Share .json File** (written to `Ortoni Wallet/` via `createOrtoniBackupXFile` + `SharePlus`), and **Copy JSON to Clipboard**, recording `lastBackupAt` on each export with `try/catch` error SnackBars and corrupt-skip warnings.
   - Import sheet supports **Choose .json File** (`FilePicker.pickFiles`) or **Paste Backup JSON**, previews counts/date, and lets the user choose **Merge** or **Replace All**.

9. **About & Donate (`AboutPage`)**
   - Uses `FintechSegmentedControl<int>` (`About` | `Donate`).
   - Loads app version dynamically via `package_info_plus` (with safe `'1.0.0'` fallback).
   - Canonical contact email across `about_page.dart` and `PRIVACY_POLICY.md` is `koushik350@gmail.com`.
   - **Donate** tab includes tap-to-copy cards for UPI (`ortoni@axl` / `Koushik Chatterjee`), Buy Me a Coffee (`https://buymeacoffee.com/letcode`), and PayPal (`https://paypal.me/koushik1677?country.x=IN&locale.x=en_GB`).

10. **Android Home-Screen Widget, Launcher Shortcuts & Release Hardening**
    - Uses a lightweight native `MethodChannel('com.letcode.in/android_bridge')` (`AndroidBridgeService` + `MainActivity.kt` + `OrtoniWalletWidgetProvider.kt`) with zero third-party widget/shortcut plugins.
    - Enhanced matte dark editorial home-screen widget (`ortoni_wallet_widget.xml`, Obsidian `#14181F` + Mint Teal `#5EEAD4` / Amber Gold `#F5B942`, switching automatically to Rose `#881337` when over budget) displays current month, **`% used` pill + budget utilization bar**, **Remaining Balance**, **Pending / Paid summary**, highlighted **Next Due pill** (rose if due today/overdue), and bottom **Quick-Launch pills** (**Pending**, **Best Card**, **Insights**).
    - Responsive sizing via `onAppWidgetOptionsChanged`: compact `3x2` by default; resizing taller (`>= 170dp`, `4x3+`) reveals the top active **Savings Goal** progress card (prioritizing uncompleted Emergency Fund) when goals exist and Privacy Mode is off.
    - **Privacy Mode enforcement:** When `hideSummary` is `true`, Dart writes pre-masked `₹••••`, `••% used`, `utilizationPercent = 0`, and `hasGoal = false` directly so raw balances/utilization/goals never enter Android widget storage. Tapping the widget's **Eye button** sends `toggle_privacy` through `AppLockGate` (unlocks via biometrics/PIN first, then toggles `Hide Summary` and refreshes the widget).
    - Static launcher shortcuts (`res/xml/shortcuts.xml`: **Log Expense** → `expenses_pending`, **Best Card** → `rewards`, **Insights** → `insights`) and widget actions route via `HomeScreen` inside `AppLockGate`.
    - Release builds enable R8 shrinking (`isMinifyEnabled = true`, `isShrinkResources = true`, `android/app/proguard-rules.pro`) and fail fast if `android/key.properties` is missing (unless `-PallowDebugReleaseSigning=true` is passed).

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

6. **Biometric Lock, Notifications & Android Bridge in Chrome / Widget Tests**
   - `AppLockGate` triggers `BiometricAuthService.authenticate()` on cold launch. In widget tests, always inject mock `BiometricAuthService` (`_AlwaysPassAuthService`), `const NoopNotificationService()`, and `const NoopAndroidBridgeService()`. Never add required members to those interfaces without keeping mocks compatible.

7. **Widget Test Scroll Order in `SettingsPage`**
   - When scrolling `SettingsPage`'s `ListView` in tests, `scrollUntilVisible` with a large delta (`180`) can overshoot section headers above target buttons. Scroll in smaller steps (`100`) to headers/items in top-to-bottom order.

8. **Editorial UI, Contrast & Row Overflow Safety**
   - Header rows like `Monthly Checklist`, `REMAINING BALANCE`, `Merchant Category`, `Card Breakdown`, and chart rows must wrap text titles in `Expanded`/`Flexible` with `maxLines: 1, overflow: TextOverflow.ellipsis`.
   - Checklist `Savings` and `Due Xth` pills live inside a `Wrap` below the subtitle so `320px`/`1.6x` textScaler never overflows.
   - Use `readableAccentColor` for custom card/category colors as text/icons on light surfaces, and `contrastForegroundFor` for foregrounds inside solid accent fills (`FintechSwitch` thumb, `AnimatedCheckCircle` checkmark).
   - Wrap `InkWell` inside a `Material` when placed inside colored containers so tap ripples remain visible.
   - `ExpensesTab`, `InsightsTab`, and `RewardsTab` use `108px` bottom padding to clear the frosted `FloatingPillNavBar`.

9. **JSON Deserialization Type Safety**
   - Always check `is Map<String, dynamic>` / `is List` before casting decoded JSON fields so `ImportBackupSheet` and `AiCardPromptService` throw catchable `FormatException`s rather than crashing with `TypeError`.

10. **Privacy Masking Must Cover Expression Previews, Notifications & Home Widget**
    - `obscureText: _hideSummary` does **not** mask `InputDecoration.suffixText`; explicitly suppress `= ₹...` previews whenever `_hideSummary` is `true`, omit rupee amounts in `buildReminderSchedule`, and write pre-masked `₹••••` in `buildWidgetSnapshot`.

11. **`flutter_local_notifications` v23.2.0 Named Parameters, `compileSdk = 37` & Android Desugaring**
    - v23.2.0 uses named arguments for `initialize(settings: ...)`, `cancel(id: ...)`, and `zonedSchedule(id: ..., scheduledDate: ..., notificationDetails: ..., androidScheduleMode: ..., title: ..., body: ...)`, and requires `compileSdk = 37` (for `androidx.core:1.19.0` / plugin AAR metadata) plus `isCoreLibraryDesugaringEnabled = true` with `com.android.tools:desugar_jdk_libs:2.1.4` in `android/app/build.gradle.kts`.
    - Do not add `SCHEDULE_EXACT_ALARM` or request `POST_NOTIFICATIONS` on cold launch.

12. **Android Release Signing Guard & Backtick Package Name**
    - `android/app/build.gradle.kts` uses `package com.letcode.\`in\`` in Kotlin files because `in` is a Kotlin keyword — keep backticks in `MainActivity.kt` and `OrtoniWalletWidgetProvider.kt`.
    - Release tasks throw a `GradleException` when `android/key.properties` is absent unless `-PallowDebugReleaseSigning=true` is explicitly supplied.

13. **Undo `SnackBar` Auto-Dismiss (`persist: false`)**
    - On Flutter 3.35+, `SnackBar`s with an `action:` default to `persist: true` and never auto-dismiss. Always pass `persist: false` and an explicit `duration: const Duration(seconds: 4)` on Undo snackbars (`InsightsTab._deleteGoalWithUndo`, `SettingsPage`).

14. **Playwright Web UI Tests + `ortoni-report` (`e2e/`)**
    - `e2e/` houses the Playwright E2E suite (`tests/smoke.spec.ts`, `tests/expenses.spec.ts`, `tests/insights_goals.spec.ts`, `tests/rewards_settings.spec.ts`) using `channel: 'chrome'` against `build/web` and generating `e2e/ortoni-report/index.html` (`ortoni-report`).
    - **npm `sqlite3` script approval:** `ortoni-report` relies on `sqlite3` native bindings; `e2e/package.json` includes `allowScripts: { "sqlite3@5.1.7": true }` so `npm ci` / `npm install` builds `sqlite3` cleanly.
    - **Flutter Web CanvasKit Semantics:** On startup, click `flt-semantics-placeholder` to expose semantic DOM nodes (`launchOrtoniWallet` in `e2e/tests/helpers/flutter_web.ts`). Match combined containers via `.getByText(regex).or(page.getByLabel(regex))` with `\s+` for multiline labels (`Total Expenses\s+₹15,000`), use `en_IN` formatting (`₹1,00,000`), and scope modal sheet inputs to `page.getByRole('region', { name: 'Dialog' })`.
