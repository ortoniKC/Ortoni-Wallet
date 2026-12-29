# Ortoni Wallet (`com.letcode.in`)

A modern, offline-first Flutter app for tracking monthly expenses against your salary, managing recurring obligations with smart carry-forward rules, and picking the best credit card for every spend.

---

## Key Features

### 1. Security & Privacy
- **Always-On App Lock:** Protects your financial data on launch and when returning from background after a **30-second grace period** using **Fingerprint / Biometrics** with automatic **Device PIN / Pattern** fallback (`local_auth`).
- **100% Offline Storage:** All data stays locally on your device via `shared_preferences` (no backend, no analytics, no ads). See [PRIVACY_POLICY.md](PRIVACY_POLICY.md).

### 2. Three-Tab Floating Capsule Navigation
1. **Expenses Tab**
   - **Month & Year Selector:** Defaults to the current month, with quick month switching, a `Today` pill, and a bottom-sheet Month/Year picker.
   - **Hero Budget Card:** Live animated **Remaining Balance** / **Over Budget**, **Hide Summary** privacy toggle (eye icon), **Monthly Salary** input, **Additional Income** sheet (`Stock Profit`, `Dividend`, `Bonus`, `Freelance`, `Other`), true **Total Expenses** (excluding savings), **Saved**, **Checked Paid**, savings rate, and utilization progress bar.
   - **Collapsible Spending Breakdown Donut Chart:** Animated category-wise chart with percentage legend and Expenses vs Savings split pills.
   - **Inline `+` / `−` Calculator:** Type expressions like `5000+2000-500` directly in salary, category, subcategory, income, and reward inputs with live `= ₹...` previews and quick-math pills.
   - **Modular Checklist & Bottom-Sheet Entry:** `All | Pending` filter pill, inline `Mark as Paid` toggle inside sheets, `Savings` badges, unpaid `Due Xth` pills, and subcategory splitting (`EMI`, `Prepayment`, `Savings`, `Bills & utilities`, `Living & Groceries`, `Health & Insurance`, `Others` by default).
   - **Smart Carry-Forward:**
     - **Monthly:** Carries forward every month (e.g., `EMI`, `Savings`, `House maintenance`, `Gas bill`, `Grocery`, `Parents`).
     - **Alternate Month:** Carries forward every 2nd month (e.g., `EB bill`).
     - **One-Time:** Resets to `₹0` each new month (e.g., `Prepayment`, `Fuel`, `Living → Others`).
     - **Historical Snapshots:** Past saved months stay intact when you edit your template.

2. **Insights Tab (`Trends` | `Goals`)**
   - **Trends:** Filter analytics across `3M`, `6M`, `12M`, and `All` saved months with the **Net Savings Rate** hero card `(Income − Expenses) / Income`, allocated savings rate, trailing average, MoM delta, grouped **Monthly Trend Chart**, and tappable **Category History** drill-downs (all Privacy Mode aware).
   - **Goals:** Create custom savings goals or start the **Emergency Fund** preset (`6×` avg monthly expenses). Link `Savings` categories or individual subcategories so paid monthly amounts update goals automatically without double-counting, record manual **Top-up / Withdraw** adjustments, and track trailing 3-month pace & projected completion month.

3. **Rewards Tab**
   - **Quick-Pick Merchant Pills + Searchable Sheet:** Pick top merchants (`Flipkart`, `Amazon`, `Myntra`, `Dining & Groceries`, `Bills & Utilities`, `General Online`) or search all 19 merchant categories.
   - **Built-In Cards:**
     - **Axis Bank Flipkart:** 7.5% Myntra, 5% Flipkart & Cleartrip (₹4,000/quarter cap each), 4% Preferred Partners, 1% general; 0% on utilities, insurance, fuel, rent, gold, gift cards, EMI, and UPI.
     - **IDFC FIRST Select:** 1 RP per ₹150 (`1 RP = ₹0.25`): 1X utilities/telecom/insurance/railway & FASTag, 3X up to ₹20,000/cycle & education/govt/wallet, 10X incremental > ₹20,000/cycle & birthday; 0 RP on fuel, rent, and EMI.
     - **Amazon Pay ICICI:** 5% Amazon, 2% utilities/telecom/insurance, 1% general; 0% on fuel, rent, gold, gift cards, EMI, and UPI.
   - **Animated Bar Chart & Breakdown:** Side-by-side `₹` reward and `%` return comparison, including clear tie verdicts.

### 3. Personalize App (`SettingsPage`)
Open via the top-right tune icon:
- **Expense Categories:** Add, edit, or delete (with Undo) categories, type (**Expense** | **Savings**), optional **Due Day of Month** (`1..31`), icons, subcategories, colors, and carry-forward rules (or Reset with confirmation).
- **My Credit Cards:** Enable/disable cards, remove custom cards (with Undo), or **Add Card via AI Prompt** (generates a structured prompt for Gemini / ChatGPT and strictly validates the imported JSON).
- **Backup & Restore:** Export/import full local `.json` backups (Save file, Share file, or Copy/Paste JSON) including history, categories, goals, reminders, card rules & theme, with **Merge** and **Replace All** modes.
- **Reminders:** Opt-in local Android notifications (inexact alarms, no `SCHEDULE_EXACT_ALARM`, permission requested only when enabled): **Bill Due Reminders** (`0..3` days lead time + time picker), **Month-Start Rollover**, and **Periodic Backup Reminder**. Exact rupee amounts stay hidden when Privacy Mode is on.
- **Appearance:** Switch between **Auto** (System Default), **Light**, and **Dark** themes.
- **About Ortoni Wallet:** Author details (`koushik350@gmail.com`), dynamic app version, privacy info, and Donate tab.

### 4. Android Native Features & Release Hardening
- **Home-Screen Widget:** Matte dark editorial widget (turning rose when over budget) with **Remaining Balance**, **`% used` pill + utilization bar**, **Pending/Paid count**, highlighted **Next Due pill**, **Quick-Launch pills** (`Pending`, `Best Card`, `Insights`), **Privacy Eye toggle** (unlocks via `AppLockGate` then flips Hide Summary), and an expanded **Top Savings Goal** bar when resized (`4x3+`). Masked as `₹••••` / `••% used` with goals hidden when Hide Summary is enabled.
- **Launcher Shortcuts:** Long-press the app icon for **Log Expense** (Pending filter active), **Best Card**, or **Insights** — all routed through `AppLockGate`.
- **Release Safety:** R8 shrinking with ProGuard keep rules and a fail-fast signing guard requiring `android/key.properties` for release builds.

---

## Getting Started

```bash
flutter pub get
flutter test
flutter run
```

## Web UI E2E Tests (Playwright + Ortoni Report)

End-to-end browser UI tests live in `e2e/` and generate an interactive **Ortoni Report** (`e2e/ortoni-report/index.html`):

```bash
flutter build web --release
cd e2e
npm install
npm test
npm run report
```

## Release Build (Google Play Store)

See [PLAY_STORE_CHECKLIST.md](PLAY_STORE_CHECKLIST.md) for signing, store listing, and Play Console declarations:

```bash
flutter build appbundle --release
```
