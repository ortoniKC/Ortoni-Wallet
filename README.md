# Know Your Expense (`com.letcode.in`)

A modern, offline-first Flutter app for tracking monthly expenses against your salary, managing recurring obligations with smart carry-forward rules, and picking the best credit card for every spend.

---

## Key Features

### 1. Security & Privacy
- **Always-On App Lock:** Protects your financial data on launch and when returning from background after a **30-second grace period** using **Fingerprint / Biometrics** with automatic **Device PIN / Pattern** fallback (`local_auth`).
- **100% Offline Storage:** All data stays locally on your device via `shared_preferences` (no backend, no analytics, no ads). See [PRIVACY_POLICY.md](PRIVACY_POLICY.md).

### 2. Two-Tab Floating Capsule Navigation
1. **Expenses Tab**
   - **Month & Year Selector:** Defaults to the current month, with quick month switching and a bottom-sheet Month/Year picker.
   - **Hero Budget Card:** Live animated **Remaining Balance** / **Over Budget**, **Monthly Salary** input, **Total Expenses**, **Checked Paid**, and utilization progress bar.
   - **Spending Breakdown Donut Chart:** Animated category-wise chart with percentage legend.
   - **Modular Checklist & Bottom-Sheet Entry:** Tap any row to enter amounts or split subcategories (`EMI`, `Prepayment`, `Savings`, `Bills & utilities`, `Living & Groceries`, `Health & Insurance`, `Others` by default).
   - **Smart Carry-Forward:**
     - **Monthly:** Carries forward every month (e.g., `EMI`, `Savings`, `House maintenance`, `Gas bill`, `Grocery`, `Parents`).
     - **Alternate Month:** Carries forward every 2nd month (e.g., `EB bill`).
     - **One-Time:** Resets to `₹0` each new month (e.g., `Prepayment`, `Fuel`, `Living → Others`).
     - **Historical Snapshots:** Past saved months stay intact when you edit your template.

2. **Credit Rewards Tab**
   - **Quick-Pick Merchant Pills + Searchable Sheet:** Pick top merchants (`Flipkart`, `Amazon`, `Myntra`, `Dining & Groceries`, `Bills & Utilities`, `General Online`) or search all 19 merchant categories.
   - **Built-In Cards:**
     - **Axis Bank Flipkart:** 7.5% Myntra, 5% Flipkart & Cleartrip (₹4,000/quarter cap each), 4% Preferred Partners, 1% general; 0% on utilities, insurance, fuel, rent, gold, gift cards, EMI, and UPI.
     - **IDFC FIRST Select:** 1 RP per ₹150 (`1 RP = ₹0.25`): 1X utilities/telecom/insurance/railway & FASTag, 3X up to ₹20,000/cycle & education/govt/wallet, 10X incremental > ₹20,000/cycle & birthday; 0 RP on fuel, rent, and EMI.
     - **Amazon Pay ICICI:** 5% Amazon, 2% utilities/telecom/insurance, 1% general; 0% on fuel, rent, gold, gift cards, EMI, and UPI.
   - **Animated Bar Chart & Breakdown:** Side-by-side `₹` reward and `%` return comparison.

### 3. Personalize App (`SettingsPage`)
Open via the top-right tune icon:
- **Expense Categories:** Add, edit, or delete categories, subcategories, colors, and carry-forward rules (or Reset to default).
- **My Credit Cards:** Enable/disable cards or **Add Card via AI Prompt** (generates a structured prompt for Gemini / ChatGPT and imports the returned JSON).
- **Appearance:** Switch between **Auto** (System Default), **Light**, and **Dark** themes.

---

## Getting Started

```bash
flutter pub get
flutter test
flutter run
```

## Release Build (Google Play Store)

See [PLAY_STORE_CHECKLIST.md](PLAY_STORE_CHECKLIST.md) for signing, store listing, and Play Console declarations:

```bash
flutter build appbundle --release
```
