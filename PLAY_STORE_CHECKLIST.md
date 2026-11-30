# Google Play Store Release Checklist — Know Your Expense (`com.letcode.in`)

## 1. Pre-Configured in This Repo
- [x] **Application ID:** `com.letcode.in`
- [x] **App Name:** `Know Your Expense`
- [x] **Release Signing:** `android/upload-keystore.jks` + `android/key.properties` (git-ignored)
- [x] **Biometric Permission:** `USE_BIOMETRIC` + `FlutterFragmentActivity`
- [x] **Launcher Icons & 512×512 Icon:** `assets/icon/app_icon.png`
- [x] **Privacy Policy:** `PRIVACY_POLICY.md`

> ⚠️ **Important:** Back up `android/upload-keystore.jks` and `android/key.properties` in a safe password manager/cloud vault. If you lose the upload key, you will need Play App Signing key reset.

---

## 2. Build the Release App Bundle (`.aab`)
```bash
flutter test
flutter build appbundle --release
```
Output file:
`build/app/outputs/bundle/release/app-release.aab`

---

## 3. Google Play Console Setup Steps
1. **Create App:**
   - App name: `Know Your Expense`
   - Default language: `English (United States)` or `English (India)`
   - App or game: `App` | Free or paid: `Free`

2. **Store Listing Assets:**
   - **App icon:** Upload `assets/icon/app_icon.png` (512×512 PNG)
   - **Feature graphic:** 1024×500 PNG banner
   - **Phone screenshots:** At least 2–4 screenshots (Expenses tab, Donut chart, Credit Rewards tab, Personalize App)

3. **App Content Declarations:**
   - **Privacy Policy:** Host `PRIVACY_POLICY.md` on GitHub Pages (or Notion/website) and paste the public URL.
   - **Ads:** `No, my app does not contain ads`
   - **App Access:** `All functionality is available without special access` (note: biometric lock uses device PIN/fingerprint)
   - **Content Rating:** Complete the questionnaire (Finance / Utility → `Everyone` / `PEGI 3`)
   - **Target Audience:** `18 and over` (recommended for finance apps)
   - **Data Safety:**
     - Does your app collect or share any required user data types? → **`No`** (all data is stored locally on-device)
   - **Financial Features Declaration:**
     - Select **Personal finance / Budgeting / Expense tracking** (non-lending, informational credit card reward comparison only).

4. **Testing & Production Rollout:**
   - If using a **personal Play Console account** (created after Nov 2023), run a **Closed Testing** track with at least **12 testers opted-in for 14 continuous days** before applying for Production access.
   - Upload `build/app/outputs/bundle/release/app-release.aab` and submit for review!
