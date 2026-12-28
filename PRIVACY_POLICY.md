# Privacy Policy for Ortoni Wallet

**Effective Date:** December 28, 2026  
**Developer:** Koushik Chatterjee (`com.letcode.in`)

## 1. Overview
**Ortoni Wallet** is an offline-first personal expense tracker, savings goals manager, and credit card reward helper. We respect your privacy and do **not** collect, transmit, sell, or share any of your personal or financial data.

## 2. Data Storage
- All data you enter (monthly salary, additional income, expense categories, subcategories, savings goals, due dates, reminder settings, custom credit card rules, privacy toggle, and theme preferences) is stored **locally on your device** using standard device storage (`SharedPreferences`).
- We do **not** operate any backend servers, analytics SDKs, or advertising trackers.

## 3. Biometric Authentication
- **Ortoni Wallet** uses Android's system biometric prompt (`local_auth`) to lock the app using your fingerprint or device PIN/pattern.
- Biometric data is processed solely by your device's operating system. The app never accesses, reads, or stores your fingerprint or biometric templates.

## 4. Optional Local Notifications
- If you explicitly opt in under **Settings → Reminders**, the app requests `POST_NOTIFICATIONS` permission on Android 13+ solely to schedule on-device reminders for unpaid bills, month-start rollover, and periodic backups.
- We do **not** request `SCHEDULE_EXACT_ALARM`, and notifications never leave your device.
- When **Hide Summary** privacy mode is enabled, lock-screen notification bodies omit exact rupee amounts.

## 5. Home-Screen Widget & Launcher Shortcuts
- The optional Android home-screen widget reads a local summary stored on your device.
- When **Hide Summary** privacy mode is enabled, the widget displays a masked balance (`₹••••`) and never stores the raw balance in widget storage.
- App launcher shortcuts open the app through the biometric lock gate.

## 6. Third-Party Services
- If you choose to use the optional **AI Card Prompt** feature, you manually copy a text prompt to an external AI assistant of your choice (such as Gemini or ChatGPT). No personal expense or salary data is included in that prompt.

## 7. Data Deletion
- You can clear all app data at any time by uninstalling **Ortoni Wallet** or clearing app storage in your device settings.

## 8. Contact
For any privacy questions, contact: **koushik350@gmail.com**
