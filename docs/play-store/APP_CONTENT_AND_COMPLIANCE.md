# Aavija — Play Console App Content, Permissions & Data Safety

This document maps every Play Console **App content** section to the current implementation of `com.aartiq.aavija`.

---

## 1. Privacy Policy & Account Deletion URLs

Both pages are now implemented in `web/` (with `cleanUrls: true` in `web/vercel.json`) and linked in the website footer & in-app Settings:
- **Privacy Policy:** `web/privacy.html` (`/privacy`) and `PRIVACY.md`
- **Account & Data Deletion:** `web/account-deletion.html` (`/account-deletion`)
- **In-App Account Deletion:** `AavijaAuthManager.deleteAccount()` accessible via **Settings → Account, Privacy & Data → Delete Account & Data** (deletes Firebase Auth user, revokes Google Sign-In grant, and wipes local `aavija_auth_prefs` + `google_avatar.png`).

*(Make sure `latestinssan@icloud.com` in `web/privacy.html` and `web/account-deletion.html` routes to your monitored developer inbox before deploying `web/`.)*

---

## 2. Data Safety Form Mapping

The optional Gemini REST API has been removed (`GeminiAssistant.kt` & `GeminiSheet.kt` now run 100% on-device). The cloud SDKs active in the Android app are **optional Google Sign-In / Firebase Authentication** (`AavijaAuthManager.kt`) and **Google Analytics for Firebase** (`AavijaAnalytics.kt`). The macOS and Windows apps contain neither SDK; they send the same analytics events through the GA4 Measurement Protocol only when locally configured and enabled, and their optional sign-in uses the system browser plus Firebase Auth REST.

1. **Does your app collect or share any of the required user data types?**
   - **Yes** (Firebase Auth / Google Sign-In processes user identity data when the user optionally signs in; Firebase Analytics collects Android app-usage and device/app information).
2. **Is all user data collected by your app encrypted in transit?**
   - **Yes** (HTTPS/TLS for Firebase/Google Sign-In and Analytics; TLS 1.3 for local Wi-Fi transfers).
3. **Do you provide a way for users to request that their data is deleted?**
   - **Yes** — identity data can be deleted in-app (**Settings → Delete Account & Data**) and via web (`/account-deletion`). Analytics collection can be disabled in-app (**Settings → Account, Privacy & Data → Usage Analytics**), and deletion requests for pseudonymous analytics data are accepted at `latestinssan@icloud.com`. Analytics events are not linked to a signed-in account.

| Category | Data Type | Collected? | Shared? | Purpose | Optional? |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Personal info** | Name | Yes | No | Account management, App functionality | Yes (optional Google Sign-In) |
| **Personal info** | Email address | Yes | No | Account management, App functionality | Yes (optional Google Sign-In) |
| **Personal info** | User IDs | Yes (Firebase UID) | No | Account management, App functionality | Yes (optional Google Sign-In) |
| **Photos / Files** | User files & camera frames | **No** | No | Processed on-device / transferred only over local Wi-Fi | — |
| **Device / Other** | Assistant queries | **No** | No | 100% offline on-device assistant | — |
| **Device / Other** | App usage & interaction info (app opens, foreground session duration, transfer outcome, coarse file category/size/duration buckets, internet/local-Wi-Fi availability) | **Yes** (Android only) | **Yes** (Google Analytics for Firebase) | Analytics; optional, toggleable in Settings | Yes (Settings → Usage Analytics) |
| **Device / Other** | Device/app info and pseudonymous app instance ID (Android OS version, app version, random event/transfer IDs) | **Yes** (Android only) | **Yes** (Google Analytics for Firebase) | Analytics delivery and deduplication | Yes (Settings → Usage Analytics) |
| **Personal info** | Email / name / Google UID used for analytics | **No** | No | Analytics never reads Google Sign-In data | — |

---

## 3. Foreground Service Declarations (`camera` & `mediaProjection`)

`AndroidManifest.xml` and `GestureShareService.kt` declare:
- `FOREGROUND_SERVICE`
- `FOREGROUND_SERVICE_CAMERA`
- `FOREGROUND_SERVICE_MEDIA_PROJECTION`
- `android:foregroundServiceType="camera|mediaProjection"`

### Key User Protections Implemented
- Only starts when the user explicitly toggles **Gesture Mode** or **Magic Blackout Mode** ON.
- Displays a persistent ongoing notification (`"Aavija gesture sharing"`) with a one-tap **"Turn off"** action.
- **Auto-Stop Default (`autoStopOnBackground = true`):** Camera and screen capture automatically turn off when the user minimizes or closes the app (including task swipe-away via `onTaskRemoved`), unless the user explicitly disables auto-stop in Settings.
- `MediaProjection` captures a **single frame on GRAB** only after Android's system consent dialog; it never records continuous video.

### Demo Video Script for Play Console Foreground Service Form (30–60 sec)
1. Launch Aavija and toggle **Gesture Mode** ON.
2. Approve camera & Android screen-capture consent dialogs.
3. Open notification shade to show the persistent **"Aavija gesture sharing"** notification with **"Turn off"**.
4. Demonstrate a GRAB/RELEASE gesture or tap **"Turn off"** / minimize the app to show camera & screen capture stop automatically.

---

## 4. Permissions & Backup Rules

| Item | Reason |
| :--- | :--- |
| `CAMERA` | On-device MediaPipe hand tracking (`uses-feature` `required="false"`). |
| `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_MULTICAST_STATE` | Local Wi-Fi mDNS peer discovery (`MulticastLock`) + TLS 1.3 socket transfers + optional Firebase Auth. |
| `POST_NOTIFICATIONS` | Foreground service notification and incoming file alerts on Android 13+. |
| `WAKE_LOCK` | Keeps gesture detection responsive during active Gesture Mode (1-hour safeguard). |
| `WRITE_EXTERNAL_STORAGE` (`maxSdkVersion="28"`) | Legacy Downloads folder saving on Android 8.0–9.0 only. |
| `data_extraction_rules.xml` & `backup_rules.xml` | Excludes `aavija_auth_prefs.xml`, `aavija_pairing.xml`, `aavija_identity.xml`, `aavija_tls.xml`, `google_avatar.png`, and `outgoing/` from cloud backups. |

---

## 5. Other Play Console App Content Answers

- **App access:** Core local Wi-Fi file and gesture sharing works **without login**; Google Sign-In in Settings is optional.
- **Ads:** **No** (no ad SDKs).
- **Content rating (IARC):** Utility / Productivity; no mature content (`Everyone` / `3+`).
- **Target audience:** **13–15, 16–17, and 18+** (or **18+ only**).
- **News / Health / COVID-19 / Government / Financial features:** **No**.
- **Advertising ID:** **No** (both `com.google.android.gms.permission.AD_ID` and `android.permission.ACCESS_ADSERVICES_AD_ID` are removed from the merged manifest; verify the `.aab`).

---

## 6. Exact Google Play Data Safety changes required (manual, in Play Console)

The repository cannot submit the Data Safety form; the maintainer must update the
live declaration in **Play Console → App content → Data safety** before the next
release that includes `AavijaAnalytics`:

1. **Data collected and shared:** select **Yes**.
2. Add a data category **App activity / Usage data** (if offered; otherwise
   **Other device or app data**) with:
   - Data types: app open/open count, session duration, transfer outcome,
     coarse file category, coarse size/duration buckets, internet availability.
   - **Collected: Yes**, **Shared: Yes** (shared with Google Analytics for
     Firebase).
   - Purpose: **Analytics**.
   - **Optional: Yes** — users can turn it off in
     **Settings → Account, Privacy & Data → Usage Analytics**.
3. Add a data category **Device ID or other identifiers** with:
   - Data types: pseudonymous app instance ID, random event/transfer IDs,
     app version and Android OS version.
   - **Collected: Yes**, **Shared: Yes** (Google Analytics for Firebase).
   - Purpose: **Analytics**; **Optional: Yes**.
   - Do **not** declare Advertising ID,Email, Name or Google UID for analytics.
   - Do **not** declare Photos/Files, precise location, contacts or file names.
4. Keep the existing optional Firebase Auth rows (Name, Email, User ID) as
   **Collected: Yes / Shared: No / Optional: Yes / Purpose: App functionality,
   Account management**.
5. **Encryption in transit:** **Yes** (HTTPS/TLS for Firebase, TLS for local Wi-Fi).
6. **Deletion mechanism:** **Yes** — in-app account deletion plus web deletion
   page for identity data; in-app analytics opt-out plus email deletion request
   for pseudonymous analytics data. Update the "How users can request deletion"
   text to include `latestinssan@icloud.com`.
7. Re-check the **Privacy policy URL** points to the updated `/privacy` page
   (effective December 21, 2026).
8. Save the form and attach a release note. Do not claim analytics data is
   anonymous; it is pseudonymous.
