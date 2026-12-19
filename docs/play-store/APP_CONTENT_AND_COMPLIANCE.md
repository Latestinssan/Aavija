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

The optional Gemini REST API has been removed (`GeminiAssistant.kt` & `GeminiSheet.kt` now run 100% on-device). The only cloud SDK active in the app is **optional Google Sign-In / Firebase Authentication** (`AavijaAuthManager.kt`).

1. **Does your app collect or share any of the required user data types?**
   - **Yes** (Firebase Auth / Google Sign-In processes user identity data when the user optionally signs in).
2. **Is all user data collected by your app encrypted in transit?**
   - **Yes** (HTTPS/TLS for Firebase/Google Sign-In; TLS 1.3 for local Wi-Fi transfers).
3. **Do you provide a way for users to request that their data is deleted?**
   - **Yes** — both in-app (**Settings → Delete Account & Data**) and via web (`/account-deletion`).

| Category | Data Type | Collected? | Shared? | Purpose | Optional? |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Personal info** | Name | Yes | No | Account management, App functionality | Yes (optional Google Sign-In) |
| **Personal info** | Email address | Yes | No | Account management, App functionality | Yes (optional Google Sign-In) |
| **Personal info** | User IDs | Yes (Firebase UID) | No | Account management, App functionality | Yes (optional Google Sign-In) |
| **Photos / Files** | User files & camera frames | **No** | No | Processed on-device / transferred only over local Wi-Fi | — |
| **Device / Other** | Assistant queries | **No** | No | 100% offline on-device assistant | — |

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
- **Advertising ID:** **No** (unless Analytics/Ad SDKs are added later; verify merged manifest of `.aab`).
