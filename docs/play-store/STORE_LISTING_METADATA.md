# Aavija — Google Play Store Listing Metadata & Assets

Ready-to-use copy and asset specifications for **Google Play Console → Grow users → Store presence → Main store listing**.

---

## 1. Basic App Details

- **App name (max 30 chars):** `Aavija — Gesture File Share` *(27 chars)* or `Aavija` *(6 chars)*
- **Default language:** English (United States) – `en-US`
- **Additional localization available in repo:** Gujarati – `gu` (`fastlane/metadata/android/gu/`)
- **App or game:** App
- **Free or paid:** Free
- **Category:** Tools *(or Productivity)*
- **Tags:** File Sharing, Utilities, Productivity, Local Transfer

---

## 2. Store Listing Text (`en-US`)

### Short Description (max 80 chars — updated in `fastlane/metadata/android/en-US/short_description.txt`)
```text
Hand-gesture file & screenshot sharing over Wi-Fi
```
*(49 characters — trademark-safe, no `"AirDrop"` reference)*

Gujarati (`gu`, from `fastlane/metadata/android/gu/short_description.txt`):
```text
વાઇ-ફાઇ પર હાથના ઇશારે ફાઇલ અને સ્ક્રીનશોટ શેરિંગ
```

### Full Description (`en-US`, max 4000 chars)
```text
Aavija (આવી જા) lets you share files, photos, and screenshots between your Android phone, Mac, and Windows PC over your local Wi-Fi network using natural mid-air hand gestures.

No cloud file relays, no cables, and no internet dependency for local transfers.

HOW HAND GESTURES WORK
• GRAB (Fist): Make a fist in front of your camera to hold a file, photo, or one-shot screenshot.
• RELEASE (Open Palm): Open your palm toward the receiving device within 10 seconds to send it over local Wi-Fi.
• On-Device Vision: Uses Google MediaPipe hand tracking locally — camera frames are processed in memory and never recorded or uploaded.

KEY FEATURES
• Cross-Platform Local Sharing: Pair Android phones with macOS, Windows PCs, or other Android devices on the same Wi-Fi network via mDNS discovery.
• One-Shot Screenshot & File Beam: Capture a single screenshot on GRAB (with explicit system consent) or stage any file to beam across devices.
• Auto-Stop Privacy Protection: Automatically turns off camera and screen capture when you minimize or close the app (customizable in Settings).
• Edge-to-Edge Photo Viewer: Received images unfold cleanly with pinch-to-zoom (1x–5x), double-tap zoom, swipe-to-dismiss, and one-tap Save to Photos.
• Magic Blackout Screen Mode: Dims/blacks out the display while gesture detection stays active, with a home-screen widget shortcut.
• Built-In Security:
  - 6-digit PIN pairing with brute-force lockout protection
  - End-to-end TLS 1.3 encryption with SHA-256 certificate fingerprint pinning
  - Safe local saving to Downloads/Aavija
• Searchable Settings & Bilingual UI: Supports English and Gujarati (ગુજરાતી), customizable camera lens & gesture sensitivity, on-device assistant, and optional Google Sign-In.

REQUIREMENTS
• Android 8.0 (API 26) or newer (Android 10+ recommended)
• Same local Wi-Fi network for peer discovery
• Desktop companion app on macOS or Windows (optional for phone-to-phone sharing)
```

---

## 3. Store Listing Graphic Assets Checklist

| Asset | Google Play Requirement | Status in Repo |
| :--- | :--- | :--- |
| **App Icon** | `512 × 512 px` PNG, max 1024 KB | **Generated:** `fastlane/metadata/android/en-US/images/icon.png` |
| **Feature Graphic** | `1024 × 500 px` PNG/JPEG, max 15 MB | **Generated:** `fastlane/metadata/android/en-US/images/featureGraphic.png` |
| **Phone Screenshots** | Min 2, max 8 screenshots (`16:9` or `9:16`, `320–3840 px`) | **Action Required:** Capture 4–6 device screenshots (Home/Radar, PIN Pairing, Gesture Mode, Photo Viewer, Searchable Settings). |
| **Promo Video** | Optional YouTube URL | `https://youtu.be/MzRZ1XpqWqM` |

---

## 4. Deep Links & Contact Details

- **Deep links (`AndroidManifest.xml`):** `aavija://` (`gemini`, `ai`, `unpair`, `guide`, `settings`, `devices`, `radar`) and the verified web link for `https://aavija.ponsrischool.in`.
- **Website:** `https://aavija.ponsrischool.in`
- **Privacy Policy URL:** `https://aavija.ponsrischool.in/privacy`
- **Account Deletion URL:** `https://aavija.ponsrischool.in/account-deletion`
- **Digital Asset Links:** `https://aavija.ponsrischool.in/.well-known/assetlinks.json`
- **Support Email:** `latestinssan@icloud.com`
