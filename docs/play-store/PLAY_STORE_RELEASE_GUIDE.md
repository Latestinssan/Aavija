# Aavija — Google Play Store Release Guide

**App Name:** Aavija (`આવી જા`)  
**Package / Application ID:** `com.aartiq.aavija`  
**Current Version:** `versionName = "1.2.3"` (`versionCode = 10`)  
**SDK Versions:** `minSdk = 26` (Android 8.0), `compileSdk = 35`, `targetSdk = 35`  
**Play Console Developer ID:** `4845901713618324234`  
**Play Console App ID:** `4976283550898947248`  
**Local Repository:** `/Users/sandipkumarpatel/Developer/Aavija`

---

## 1. Repository Readiness Summary

| Item | Status | Notes |
| :--- | :--- | :--- |
| **Firebase `google-services.json`** | **Configured locally** | Installed at `android/app/google-services.json` (`com.aartiq.aavija`, project `aavija`). Remember to add Play App Signing SHA-1 in Firebase Console after your first Play upload. |
| **Android SDK & `local.properties`** | **Configured locally** | `android/local.properties` points to `~/Library/Android/sdk`. |
| **App Bundle (`.aab`) & Debug Symbols** | **Configured** | `android/app/build.gradle.kts` sets `ndk { debugSymbolLevel = "FULL" }` and `proguard-rules.pro`. `.github/workflows/release.yml` builds both `Aavija.apk` and `Aavija.aab`. |
| **Backup Exclusion Rules** | **Configured** | `data_extraction_rules.xml` & `backup_rules.xml` exclude auth/pairing/TLS prefs from cloud backup while preserving user preferences. |
| **Privacy Policy & Account Deletion** | **Configured** | `web/privacy.html`, `web/account-deletion.html`, `PRIVACY.md`, and in-app **Delete Account & Data** (`AavijaAuthManager.deleteAccount`) are ready. Deploy `web/` so `/privacy` and `/account-deletion` are live. |
| **Auto-Stop Camera & Capture** | **Configured** | Enabled by default (`autoStopOnBackground = true` in `AavijaSettingsStore`), turning off camera & MediaProjection when minimized/closed; toggleable in searchable Settings. |
| **On-Device Assistant** | **100% Offline** | Optional Gemini REST API was removed from `GeminiAssistant.kt` & `GeminiSheet.kt`; no external AI data is transmitted. |
| **Store Copy & Graphics** | **Ready (Screenshots needed)** | `short_description.txt` updated without `"AirDrop"`; `icon.png` (`512×512`) and `featureGraphic.png` (`1024×500`) generated in `fastlane/metadata/android/en-US/images/`. |
| **Release Keystore (`aavija-release.jks`)** | **Configured locally** | Generated gitignored upload keystore at `android/aavija-release.jks` (alias `aavija-key`) and built a signed `app-release.aab`. Back up `android/aavija-release.jks` safely! |

---

## 2. Create or Restore Your Upload Keystore

If you already have `aavija-release.jks` backed up, copy it to `/Users/sandipkumarpatel/Developer/Aavija/android/aavija-release.jks`.

To create a new upload keystore with JDK 17:
```bash
export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home

keytool -genkeypair -v \
  -keystore /Users/sandipkumarpatel/Developer/Aavija/android/aavija-release.jks \
  -alias aavija-key \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000
```
Back up `aavija-release.jks` and its passwords safely.

---

## 3. Build a Signed `.aab` Locally

```bash
export JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
export ANDROID_HOME=/Users/sandipkumarpatel/Library/Android/sdk
export KEYSTORE_PASSWORD="<your-store-password>"
export KEY_ALIAS="aavija-key"
export KEY_PASSWORD="<your-key-password>"

cd /Users/sandipkumarpatel/Developer/Aavija/android
./gradlew testDebugUnitTest bundleRelease
```
Upload the generated bundle at:
```text
/Users/sandipkumarpatel/Developer/Aavija/android/app/build/outputs/bundle/release/app-release.aab
```

### Add Play App Signing SHA-1 to Firebase
After uploading your first `.aab` to Play Console:
1. Open **Play Console → Test and release → Setup → App signing**.
2. Copy the **App signing key certificate** `SHA-1` and `SHA-256`.
3. Add them in **Firebase Console → Project Settings → Your apps (`com.aartiq.aavija`) → Add fingerprint**.
*(Required so Google Sign-In works for testers installing via Google Play.)*

---

## 4. Google Play Console Publishing Steps

### Phase 1: Deploy `web/` (Privacy Policy & Account Deletion URLs)
Deploy `/Users/sandipkumarpatel/Developer/Aavija/web` (e.g. via Vercel) so these URLs return HTTP 200:
- `https://aavija.ponsrischool.in/privacy`
- `https://aavija.ponsrischool.in/account-deletion`

### Phase 2: Internal Testing
1. Open **Test and release → Testing → Internal testing**.
2. Add your test Google accounts, upload `app-release.aab`, and roll out.
3. Install on a physical Android device via the opt-in link and verify:
   - Gesture Mode camera + `MediaProjection` screenshot flow
   - Minimizing/closing automatically stops camera & screen capture (when default setting is ON), and toggling it OFF in Settings preserves background scanning
   - Search in Settings works across all sections
   - Google Sign-In, Sign Out, and **Delete Account & Data** work cleanly

### Phase 3: Finish Setting Up Your App
Complete all items in **Dashboard → Set up your app** using `STORE_LISTING_METADATA.md` and `APP_CONTENT_AND_COMPLIANCE.md`, including:
- Privacy policy URL & Account deletion URL
- Data safety form
- Foreground service declarations (`camera` & `mediaProjection` + demo video)
- Store listing text, `icon.png` (`512×512`), `featureGraphic.png` (`1024×500`), and 2–8 phone screenshots

### Phase 4: Closed Testing (12 Testers for 14 Days)
1. Go to **Test and release → Testing → Closed testing**.
2. Select target **Countries and regions**.
3. Add a Google Group or email list with **15–20 testers** (buffer above the 12-tester minimum).
4. Create and roll out your release and submit App Content for review.
5. Ensure at least **12 testers opt in** and run the app for at least **14 continuous days** (ship at least 1–2 feedback-driven updates with incremented `versionCode`).

### Phase 5: Apply for Production Access
After 14 days with ≥12 opted-in testers:
1. Open **Dashboard → Apply for access to production**.
2. Answer the closed-test questionnaire describing tester recruitment, real tester feedback, improvements shipped, and pre-launch stability checks.
3. Roll out to **Production** once approved.
