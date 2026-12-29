# Google Play Store Release Checklist — Ortoni Wallet (`com.letcode.in`)

## 1. Pre-Configured in This Repo
- [x] **Application ID:** `com.letcode.in`
- [x] **App Name:** `Ortoni Wallet`
- [x] **Release Signing Guard:** `android/upload-keystore.jks` + `android/key.properties` (git-ignored). Release Gradle tasks fail fast when `key.properties` is missing (use `-PallowDebugReleaseSigning=true` only for local unsigned checks).
- [x] **R8 Shrinking & ProGuard Rules:** `isMinifyEnabled = true`, `isShrinkResources = true`, `android/app/proguard-rules.pro`
- [x] **Permissions:** `USE_BIOMETRIC`, opt-in `POST_NOTIFICATIONS` (requested only when user enables reminders), `RECEIVE_BOOT_COMPLETED` (no `SCHEDULE_EXACT_ALARM`, no SMS/storage-all-files)
- [x] **Android Native Features:** Privacy-aware home-screen widget (`OrtoniWalletWidgetProvider`) and static launcher shortcuts (`shortcuts.xml`)
- [x] **Launcher Icons & 512×512 Icon:** `assets/icon/app_icon.png`
- [x] **Privacy Policy:** `PRIVACY_POLICY.md` (contact: `koushik350@gmail.com`)

> ⚠️ **Important:** Back up `android/upload-keystore.jks` and `android/key.properties` in a safe password manager/cloud vault. If you lose the upload key, you will need Play App Signing key reset.

---

## 2. Build & Smoke-Test the Release App Bundle (`.aab`)
```bash
flutter analyze --no-fatal-infos
flutter test --reporter expanded
flutter build appbundle --release
```
Output file:
`build/app/outputs/bundle/release/app-release.aab`

Before uploading, install a minified release APK on a real Android device (or tag `v1.0.0-beta.1` to trigger `.github/workflows/release_apk.yml`, which attaches `ortoni-wallet-<tag>.apk` directly to a GitHub Release) and verify:
- Biometric / PIN unlock (`AppLockGate`)
- Backup Export / Save / Share & Import (`file_picker`, `share_plus`)
- Scheduled notification firing after toggling Reminders ON
- Home-screen widget updates (both visible and Hide Summary masked `₹••••`)
- Launcher shortcuts (`Log Expense`, `Best Card`, `Insights`)

---

## 3. Google Play Console Setup Steps
1. **Create App:**
   - App name: `Ortoni Wallet`
   - Default language: `English (United States)` or `English (India)`
   - App or game: `App` | Free or paid: `Free`

2. **Store Listing Assets:**
   - **App icon:** Upload `assets/icon/app_icon.png` (512×512 PNG)
   - **Feature graphic:** 1024×500 PNG banner
   - **Phone screenshots:** Expenses tab, Insights (Trends & Goals), Credit Rewards tab, Personalize App, and Home-Screen Widget preview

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
