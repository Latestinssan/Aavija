# Aavija — Setup & Onboarding Guide (research)

Read-only documentation of every first-run / install / setup flow across Android,
macOS, Windows and the website. Every string is verbatim with `file:line`. Gaps say
**NOT FOUND** with the closest alternative.

---

## 1. Android — 6-scene first-launch onboarding

**Gating:** `MainActivity.kt:328-336` reads pref `"has_completed_onboarding_v130"`
(fallback `"has_seen_startup_guide_v120"`); `showGuide = !hasCompletedOnboarding`.
Shown at `MainActivity.kt:863-876` (`FirstLaunchOnboarding`); completion writes both
prefs at `:869-872`. Splash shows first (`MainActivity.kt:223,255-266`) unless a deep
link (`enter_blackout` / `show_image_uri`, `:221-223`).

**The flow is documented in code** — `StartupGuideSheet.kt:121-135`:

```
 * Six full-screen scenes, in the order the product guide requires:
 *   1. Come here.                 (logo, Begin)
 *   2. Your camera sees the gesture. (Allow camera)
 *   3. Close your hand to grab.   (real camera practice)
 *   4. Open it to catch.          (fist → open within ten seconds)
 *   5. Find your device.          (real PIN pairing, or Pair later)
 *   6. You're ready.              (logo, Open the app)
```

Scene dispatch `StartupGuideSheet.kt:426-472`; captions `OnboardingCaption` `:890-967`;
buttons `primaryLabel()` `:509-529`; actions `:484-499`. Top bar: 6 progress segments
(`:563-577`), sound toggle (`contentDescription "Mute sounds"`/`"Unmute sounds"`, `:584`),
Skip label `if (scene == 4) "Pair later" else "Skip"` (`:595`).
Scene palette `:145-150`: `pad 24.dp`, `deep #04101C`, `sea #12495A`, `cyan #6FE0F2`,
`ice #EAF6FB`, `mist #93B4C2`.

### Scene 1 — Welcome ("Come here.")
- Composable `LogoScene` (`StartupGuideSheet.kt:604-649`), dispatched `:427`.
- Headline `"Come here."` (`:904`); body `"That's what Aavija means. Your files come to you, through the air."` (`:912`); button `"Begin"` (`:515`).
- Illustration `R.drawable.aavija_logo_wide` (`:634`), contentDescription `"આવી જા"` (`:635`) — Gujarati only as a11y label.
- Entrance `tween(1600, delay 300, FastOutSlowInEasing)` + spring `damping 0.80 / stiffness 160` (`:608-627`).
- Gujarati headline/body: **NOT FOUND** (English only).

### Scene 2 — Camera permission
- Composable `CameraPermissionScene` (`StartupGuideSheet.kt:651-729`), dispatched `:428-435`; runtime request via `ActivityResultContracts.RequestPermission()` (`:186-217`).
- Caption (always visible, `:913`): title `"Your camera sees the gesture."`, subtitle `"It runs only while you practise. No frames are recorded or sent."`
- Headline by state (`:692-704`): `"No camera found"` / `"Camera access is on"` / `"Camera access is off"`.
- Body by state (`:706-718`):
  - no camera: `"This device doesn't have a camera. You can still finish setup."`
  - granted: `"Aavija only looks for your hand while you practice. Frames are never recorded or sent."`
  - not granted (rationale): `"Aavija needs the camera to see your hand. It runs only while you practice, and frames are never recorded or sent."`
- Buttons: `"Allow camera"` / `"Continue"` (`:516`). Icon `R.drawable.ic_eye_transparent` in a 150.dp radial ring, tint `#7CF7C4` granted else cyan (`:664-690`); error line `#F59E0B` (`:719-727`).
- Gujarati: **NOT FOUND**.

### Scenes 3 & 4 — Gesture tutorial (GRAB / RELEASE / 10-second window)
- Composable `PracticeScene` (`StartupGuideSheet.kt:731-888`), dispatched `:436-461`; state machine `GesturePractice.kt:22-122`.
- **Constants:** `grabConfirmMs = 400L`, `releaseWindowMs = 10_000L` (`GesturePractice.kt:23-24`) — the 10-second window. 4-frame / 3-agreement rule (`StartupGuideSheet.kt:132-134`).
- Headlines (`:906-907`): scene 3 `"Close your hand to grab."` → success **Gujarati** `"જતું છે"`; scene 4 `"Open it to catch."` → success **Gujarati** `"આવતું છે"`.
- Body (`:914-915`): scene 3 `"Try it now. Close your fist in front of the camera."` / success `"Got it. You're holding the file."`; scene 4 `"Close your fist, then open your palm. You have ten seconds."` / success `"It's arriving. That's the whole trick."`
- Buttons (`:517-526`): `"Close your hand"` / `"Open your palm"` (else `"Continue"` / `"Allow camera"`).
- In-preview status (`:763-775`): scene3+held → `"જતું છે"`; scene4+opened → `"આવતું છે"`; scene4+held → `"Now open your palm"`; scene3 → `"Close your fist"`; else `"Close your fist, then open it"`.
- No-hand hint after 5 s (`:777-786`): `"Hold your hand about an arm's length from the camera."` (`#FDE68A`).
- 10-s countdown (`:874-886`): `"${n}s to open your palm"`; timeout `"Close your hand and try again."` (`#FCA5A5`).
- Fallback card (`:790-872`): headings `"Camera permission needed"` / `"No camera on this device"` / `"Hand tracking couldn't start"` (`:808-812`); bodies `:820-827`; buttons `"Allow camera"` (`:850`), `"Open settings"` (`:854`), `"Try camera again"` (`:861`), **`"Skip for now"`** (`:870`).
- **No camera preview by design** (`:761-762`); background is `CinematicBackdrop` (`:381-389`, `:1246-1462`).
- Gujarati: only the two success words above.

### Scene 5 — Pairing ("Find your device.")
- Composable `PairingScene` (`StartupGuideSheet.kt:969-1154`), dispatched `:462`. Full strings in `pairing-flow.md` §4.6.
- Headline `"Find your device."` (`:908`); success subtitle `"Paired. You can find this device again in Settings."`, else `"Open Aavija on your Mac or PC on the same Wi-Fi, then type the PIN it shows."` (`:916`).
- Primary button: paired → `"Continue"`, else **`"Pair later"`** (`:527`); top bar also `"Pair later"` (`:595`).

### Scene 6 — Finish ("You're ready.")
- `LogoScene` (`:471` → `:604-649`). Headline `"You're ready."` (`:909`); body `"No cloud. No cables. Just your hand."` (`:917`); button `"Open the app"` (`:528`) → `complete()` (`:219-223`).
- Illustration `R.drawable.aavija_logo_wide` (`:634`).
- **Literal "All set": NOT FOUND** — this scene is the closest equivalent.

### Permission inventory (runtime order)

| # | Permission | When | Ref | Rationale string |
|---|---|---|---|---|
| 0 | `WRITE_EXTERNAL_STORAGE` (SDK < Q) | `onCreate`, before onboarding | `MainActivity.kt:272-279` | none (raw system dialog) |
| 1 | `CAMERA` | onboarding scene 2 (first explicit ask) | `StartupGuideSheet.kt:186-217`; also `MainActivity.kt:531-545,1902-1976` | `"Aavija needs the camera to see your hand. It runs only while you practice, and frames are never recorded or sent."` (`:712`) |
| 2 | `POST_NOTIFICATIONS` (API 33+) | when Gesture Mode is switched ON | `MainActivity.kt:1888-1895` | none (system dialog only) |
| 3 | MediaProjection | when Gesture Mode starts + `screenCaptureEnabled` (default `true`, `AavijaSettingsStore.kt:28`), or entering blackout (`MainActivity.kt:550-552`) | `MainActivity.kt:976-1007,1897-1899` | `"Screen capture permission is needed to share screenshots."` (`:994`), `"Couldn't open the screen-capture dialog."` (`:1003`), warning `:925` |
| 4 | Accessibility | — | — | **NOT FOUND** — no `AccessibilityService` anywhere |
| 5 | Local network | — | — | **NOT FOUND** as runtime permission; install-time only `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_MULTICAST_STATE` (`AndroidManifest.xml:5-11`), `CAMERA` (`:19`), `POST_NOTIFICATIONS` (`:26`). `NEARBY_WIFI_DEVICES` **NOT FOUND** |

**No pre-permission rationale dialog exists** — rationale is rendered in-scene (camera) or not at all.

**Language selection step: NOT FOUND.** No locale picker in onboarding or settings; Gujarati comes from `values-gu/strings.xml` (system locale) plus hardcoded strings.

**Google Sign-In in onboarding: NOT FOUND** — sign-in lives only in Settings and is optional: `"Sign in with Google"` (`SettingsSheet.kt:525`), `"Optional identity verification via Firebase"` (`:532`), `"Sign In"` (`:545`); launcher `MainActivity.kt:345-352,901-908`.

---

## 2. Android — in-app help / how-to

### HelpSheet ("Help & Setup") — `StartupGuideSheet.kt:1477-1536`, opened from Settings (`SettingsSheet.kt:786-797,1040-1042`)
- Header `"Help & Setup"` (`:1519`), `"Close"` (`:1525`).
- `GuideSlidePlatforms` (`:1539-1577`), heading `"Install & Connect Across OS"` (`:1546`):
  - Apple: `"macOS (Apple Silicon & Intel)"` — `"Download the .dmg. Lives in your menu bar as 'આવી જા'. Grant Camera & Screen Capture permissions."` (`:1556-1557`)
  - Windows: `"Windows 10 / 11"` — `"Run Aavija for Windows. It stays in the tray and finds your phone on the same Wi-Fi."` (`:1564-1565`)
  - Android: `"Android (Phones & Tablets)"` — `"This app. Magic Blackout OLED mode and a full-screen photo viewer are included."` (`:1572-1573`)
  - icons `ic_apple_logo_clean` / `ic_windows_logo` / `ic_android_logo` (`:1554,1562,1570`)
- `GuideSlideTips` (`:1634-1658`), heading `"Pro Tips for Magic Sharing"` (`:1642`):
  - `"📶"` `"Same Wi-Fi Network"` — `"Devices must be on the same local router (disable VPNs on both)."` (`:1653`)
  - `"🪄"` `"Magic Blackout Mode"` — `"Tap Blackout Screen to turn the phone pitch-black while the hand camera stays active."` (`:1654`)
  - `"🔍"` `"Retina Active App"` — `"On Mac, choose 'Active App' to share only your focused window."` (`:1655`)

### "HOW TO SHARE" panel in Gesture Mode — `MainActivity.kt:2089-2109`
Header `"HOW TO SHARE"` (`:2091`), body (`:2099-2103`):
```
• To receive: GRAB on $targetName, then RELEASE here — the file arrives instantly!
• To send a file: GRAB here, then RELEASE on $targetName within 10s.
• To send a screenshot: GRAB here captures your screen, RELEASE on $targetName shares it.
• Gestures keep working when Aavija is in the background.
• Warning: leaving Gesture Mode on uses the camera in the background and may drain battery. Screen recording permission is required for screenshots.
```
(shown only when `targetName != null`, `:2082`)

### Dead but present help strings — `res/values/strings.xml:13-20` + `values-gu/strings.xml:13-20`
No `R.string` reference exists anywhere → **dead resources**. EN⇄GU pairs:

| en | gu | line |
|---|---|---|
| `How to share` | `કેવી રીતે શેર કરવું` | 13 |
| `To receive: GRAB on target, then RELEASE here.` | `પ્રાપ્ત કરવા: ટાર્ગેટ પર GRAB, પછી અહીં RELEASE.` | 14 |
| `To send: GRAB here, then RELEASE on target.` | `મોકલવા: અહીં GRAB, પછી ટાર્ગેટ પર RELEASE.` | 15 |
| `To send a screenshot: GRAB here captures your screen.` | `સ્ક્રીનશોટ મોકલવા: અહીં GRAB સ્ક્રીન કેપ્ચર કરે છે.` | 16 |
| `Gestures keep working in the background.` | `બેકગ્રાઉન્ડમાં પણ ગેસ્ચર કામ કરે છે.` | 17 |
| `Enable screenshot sharing` | `સ્ક્રીનશોટ શેરિંગ ચાલુ કરો` | 18 |
| `Screenshots ready` | `સ્ક્રીનશોટ તૈયાર` | 19 |
| `Screen capture is off` | `સ્ક્રીન કેપ્ચર બંધ છે` | 20 |
| `Aavija` | `આવી જા` | 3 |
| `Discoverable on this Wi-Fi` | `આ વાઇ-ફાઇ પર શોધી શકાય છે` | 4 |
| `Device` | `ઉપકરણ` | 5 |
| `Port` | `પોર્ટ` | 6 |
| `Available Macs` | `ઉપલબ્ધ મેક` | 7 |
| `Other Phones` | `અન્ય ફોન` | 8 |
| `Gesture Mode` | `ગેસ્ચર મોડ` | 9 |
| `Camera tracks hands in real-time` | `કેમેરા હાથ ટ્રેક કરે છે` | 10 |
| `Magic Blackout Screen` | `મેજિક બ્લેકઆઉટ સ્ક્રીન` | 11 |
| `Send file` | `ફાઇલ મોકલો` | 12 |

### Offline assistant gesture guide — `GeminiAssistant.kt`
`:193-196`: `"📖 **Aavija Gestures & Connection Guide**\n\n" + "• **✊ Grab Gesture**: Make a fist in front of the front camera to hold on to your current screen / file.\n" + "• **🖐️ Release Gesture**: Open your palm towards the target screen to throw the held item across!\n" + "• **TLS 1.3 Wi-Fi**: Peer-to-peer over your local network — no cloud servers, near-instant on local Wi-Fi."`
`:361-365`: `"1. **Grab (✊ Fist)**… 2. **Aim**… 3. **Release (🖐️ Open Palm)**: Open your hand. Your file transfers in milliseconds over TLS 1.3 Wi-Fi!\n\nNo cloud servers, no intermediaries. 100% peer-to-peer."`
> ⚠️ The phrase "transfers in milliseconds" is a **latency superlative** — forbidden by `POSITIONING.md:58`. Do not put it on screen.

---

## 3. macOS — 4-page setup guide + permissions

**File:** `mac/Aavija/ContentView.swift:329-372` (`private struct MacSetupGuide`), shown at `:16-19` when `@AppStorage("aavija.mac.setupGuideComplete")` is false (`:11`).

Pages array (`:333-338`), verbatim `(title, body, button)`:

| # | Title | Body | Button |
|---|---|---|---|
| 1 | `Come here.` | `Aavija brings files to you over your local Wi-Fi.` | `Let's begin` |
| 2 | `Find your phone.` | `Keep both devices on the same Wi-Fi. Open Aavija on your phone and tap this Mac.` | `Next` |
| 3 | `Confirm the PIN.` | `A secure one-time PIN appears here. Enter it on your phone to pair.` | `Next` |
| 4 | `Share with a gesture.` | `Enable Gesture mode when you want it. A fist grabs; an open palm releases within ten seconds.` | `Finish setup` |

- Progress `Text("\(step + 1) / \(pages.count)")` (`:353`) → `"1 / 4"`…`"4 / 4"` (`.cyan`, `.caption2`).
- Buttons `"Back"` (`:357`), primary = page button tint `Color(red:0.18, green:0.72, blue:0.82)` (`:359-363`), `"Skip"` (`:364`).
- Card `RoundedRectangle(cornerRadius: 16)` fill `Color(red:0.02, green:0.08, blue:0.13).opacity(0.78)` + `.cyan.opacity(0.24)` stroke (`:368-369`); radial bg (`:342`); particles `.cyan.opacity(0.55)` (`:345`); drift `.easeInOut(duration: 4).repeatForever` (`:352`).
- **"All set" literal: NOT FOUND** — closest is `"Finish setup"` (`:337`).

**Permissions (macOS):**

| Permission | Ref | Trigger / string |
|---|---|---|
| Screen Recording | `ScreenRecordingPermission.swift:22-32`; requested at launch `Connector.swift:897-901` (comment: *"Request Screen Recording permission upfront once so macOS registers Aavija in System Settings → Privacy & Security → Screen & System Audio Recording."*); also on gesture-mode ON `Connector.swift:506-509` | `NSScreenCaptureUsageDescription` = `"Aavija captures your screen when you grab with no file selected to share it."` (`Info.plist:34-35`) |
| Camera | `HandCamera.swift:50-69`; denied `:85` | `NSCameraUsageDescription` = `"Aavija uses the camera to detect hand gestures. The camera runs only while Gesture mode is on; no video is recorded or sent."` (`Info.plist:30-31`); denied → `"Camera access is off. Turn it on in System Settings → Privacy & Security → Camera."` |
| Local Network | `Info.plist:32-33`; `mac/project.yml:24-27,49-51` (bundle id changed `com.preet.aavija` → `com.aartiq.aavija.mac` because macOS had recorded a silent Local-Network DENY) | `NSLocalNetworkUsageDescription` = `"Aavija finds and shares files with your devices on this Wi-Fi."` |
| Notifications | — | **NOT FOUND** (no `UNUserNotification*` in repo) |
| Language selection | — | **NOT FOUND** (only `en.lproj/InfoPlist.strings`) |

**Gesture tutorial on macOS:** pose hints `HandCamera.swift:33-39` — `"Open hand — ready to grab"`, `"Fist — holding"`, `"Show your hand to the camera"`; event text `:105` `"GRAB ✊"` / `"RELEASE 🖐"`. In-panel guidance `ContentView.swift:223/229/234`: `"GRAB here, then RELEASE on your phone within 10 s."`, `"Target: Active App — GRAB captures the frontmost window, then RELEASE on your phone."`, `"Target: Entire Screen — GRAB captures your whole screen, then RELEASE on your phone."` — **no separate full-screen tutorial screen (NOT FOUND)**.

---

## 4. Windows — welcome banner + 4-page setup guide + permissions

### A) First-run banner — `MainWindow.xaml:338-364` (`SetupGuideBanner`), shown when `!Settings.HasSeenSetupGuide && _store.ActivePeer is null` (`MainWindow.xaml.cs:181-183`)
- Headline (`:345`): `"Welcome to Aavija on Windows"`
- Body (`:346`): `"Share photos, files, and screenshots to your phone over your Wi-Fi. No cables, no cloud, no account required."`
- Steps (`:349,352,355`): `"1. Open Aavija on your phone"`, `"2. Tap Connect & show PIN"`, `"3. Drop a file or make a fist"`
- Buttons (`:360-361`): `"Open Setup Guide"` (primary), `"Got it"` (secondary) → `DismissSetupBanner_Click` (`MainWindow.xaml.cs:386-391`) sets `HasSeenSetupGuide = true`.

### B) Setup Guide view (View 6) — `MainWindow.xaml:902-1019`
- Guide card (`:904-930`): `GuideProgress` default `"1 / 4"` (`:919`), `GuideTitle` default `"Come here."` (`:920`), `GuideBody` default `"Aavija brings files to you over your local Wi-Fi."` (`:922`), buttons `"Back"` (`:924`), `"Begin"` (`:925`), `"Skip"` (`:926`).
- Page content (`MainWindow.xaml.cs:43-49`):

| # | Title | Body | Button |
|---|---|---|---|
| 1 | `Come here.` | `Aavija brings files to you over your local Wi-Fi.` | `Begin` |
| 2 | `Find your phone.` | `Put both devices on the same Wi-Fi, then open Aavija on your phone.` | `Next` |
| 3 | `Confirm the PIN.` | `Choose this PC on your phone. Enter the one-time PIN shown here to pair securely.` | `Next` |
| 4 | `Share with a gesture.` | `Enable Gesture Eye when you want it. A fist grabs; an open palm releases within ten seconds.` | `Finish setup` |

- Page title (`:931`): `"Setup Guide"`; subtitle (`:932`): `"Get sharing in under a minute. No cables, no account required, no technical setup."`
- Quick start (`:936-968`): heading `"Quick start"`; 1 `"Connect to the same Wi-Fi"` / body `:942`; 2 `"Open Aavija on your phone"` / body `:950`; 3 `"Connect & confirm the code"` / body `:958`; ✓ `"Share!"` / body `:966`.
- Cards: `"Send from Windows"` (`:976`), `"Receive on Windows"` (`:982`), `"Hand gesture sharing (optional)"` (`:990`) with `"Open Gesture Eye"` (`:993`) / `"Open Devices & Pair"` (`:994`).
- `"Make it easy to open (Windows setup)"` (`:1001`) with `"Create Desktop Shortcut"` (`:1004`), `"Create Start Menu Shortcut"` (`:1005`), `"Choose Downloads Folder"` (`:1006`), `"Open Downloads Folder"` (`:1007`).
- `"Trouble connecting?"` (`:1015`) with 4 bullets incl. `"• Allow Aavija through Windows Firewall if asked (private networks)."` (`:1016`).
- **"All set" literal: NOT FOUND** — closest `"Finish setup"` / `"Share!"` / banner `"Got it"`.

**Permissions (Windows):**

| Permission | Ref | String |
|---|---|---|
| Camera consent (first enable) | `MainWindow.xaml.cs:878-896` | MessageBox title `"Allow Camera for Gestures"`, body: `"Aavija uses your camera only to detect hand gestures (fist = grab, open palm = send).\n\n• Camera runs only when Gesture Eye is on\n• No video is saved or uploaded\n• You can turn it off anytime\n\nAllow camera access for Gesture Eye?"` |
| Camera denied | `MainWindow.xaml.cs:890` | `"Gesture Eye needs camera permission. You can still send files with buttons or drag & drop."` |
| OS privacy error | `MainWindow.xaml.cs:919-923` | MessageBox `"Aavija needs camera access for Gesture Eye.\n\nOpen Windows Settings > Privacy & security > Camera and allow Desktop apps (and Aavija) to use the camera, then try again."` / title `"Camera permission needed"` |
| Runtime statuses | `GestureController.cs:88,111-134` | `"No camera found. Connect a webcam and try again."`; `$"Camera could not start ({status}). Check Windows camera privacy settings."`; `"Camera Gesture Eye active (native). Open hand = RELEASE, fist = GRAB."`; `"Camera permission denied. Allow camera access in Windows Settings."`; `"Camera unavailable: {ex.Message}"` |
| Persisted consent | `AppSettingsStore.cs:29` | `CameraPermissionGranted = false` |
| Local network | `Package.appxmanifest:27-28` | `internetClient`, `privateNetworkClientServer` (no OS prompt); `SETUP_WINDOWS.md:33-34`: `"If Windows asks, allow Aavija on **Private networks** so your phone can find this PC."` |
| Notifications | `MainWindow.xaml.cs:217` | tray balloon only: `"Aavija is still running"` / `"Click the tray icon anytime to send files or adjust Gesture Eye."` → permission flow **NOT FOUND** |
| Language selection | `Package.appxmanifest:16` | `<Resource Language="en-us" />` only → **NOT FOUND** |

**Gesture tutorial (Windows):** `"10-Second Handshake Rules"` card `MainWindow.xaml:730-760`:
- `"Phone ➔ Windows (Pull)"` / `"1. GRAB (fist) on your Phone\n2. RELEASE (open palm) on PC within 10s"` (`:741-742`)
- `"Windows ➔ Phone (Push)"` / `"1. Hold a file or GRAB to screenshot\n2. RELEASE (open palm) on Phone within 10s"` (`:747-748`)
- `"Quick Controls & Testing (even without a webcam)"` (`:753`) with `"Simulate GRAB (Closed)"`, `"Simulate RELEASE (Open)"`, `"Copy Python Setup Command"` (`:755-757`)

---

## 5. Website — install/setup content

### 5a. `web/index.html` (2029 lines) — no separate "setup guide" section
Body order: header (`:704-738`) → hero (`:742-867`) → `#trailer` (`:870-897`) → `#features` (`:900-979`) → `#compare` (`:982-1059`) → `#architecture` (`:1062-1094`) → `#creator` (`:1099-1164`) → `#download` (`:1167-1268`) → `#faq` (`:1271-1353`) → footer (`:1381-1394`). **Install steps live in the hero CTAs + `#download` cards.**

**Hero CTAs** (`:757-767`):
- `:761` `મેક માટે ડાઉનલોડ (.DMG)` → EN `:1553` `Download for macOS (.DMG)` (href `…/Aavija-macOS.dmg`, `:759`)
- `:765` `એન્ડ્રોઇડ APK (.APK)` → EN `:1554` `Download Android APK (.APK)` (href `…/Aavija.apk`, `:763`)
- `:773` pill `Google Play પર ટૂંક સમયમાં • Launching soon on Google Play` (EN `:1601` `Launching soon on Google Play • Coming soon`)

**`#download`** (`:1167-1268`):
- Heading `:1170` `આજે જ Aavija (આવી જા) ડાઉનલોડ કરો.` → EN `:1592` `Download Aavija Today.`
- Sub `:1173` → EN `:1593` `Free, open source, and ready to install on Android phones, Apple Silicon and Intel Macs, and Windows PCs.`
- **Mac card** (`:1179-1204`): badge `macOS 14.0+`, version `v1.2.3`; title `મેક માટે Aavija` → EN `Aavija for Mac`; desc → EN `:1595` `Menu-bar application with interactive Notch Eye HUD, ScreenCaptureKit active app capture, and sound effects.`; bullets `✓ Apple Silicon (M1/M2/M3/M4) અને Intel સપોર્ટ` / `✓ સરળ ડ્રેગ-એન્ડ-ડ્રોપ DMG ઇન્સ્ટોલેશન` / `✓ સ્ક્રીન અને સક્રિય એપ કેપ્ચર મોડ્સ`; buttons `ડાઉનલોડ .DMG (ભલામણ કરેલ)` (EN `:1598` `Download .DMG (Recommended)`), `ડાઉનલોડ .app.zip`.
- **Android card** (`:1206-1237`): badge `Android 8.0+`, `v1.2.3`; title `એન્ડ્રોઇડ માટે Aavija` → EN `Aavija for Android`; badge `Google Play પર ટૂંક સમયમાં • Coming soon` (EN `:1602` `Coming soon on Google Play`); desc → EN `:1597` `Modern Jetpack Compose app with Light/Dark themes, Magic Blackout Mode, and edge-to-edge pinch-to-zoom viewer.`; bullets `✓ ARM64 / યુનિવર્સલ APK સપોર્ટ` / `✓ ડબલ-ટેપ અને પિંચ-ટુ-ઝૂમ વ્યુઅર` / `✓ વીડિયો ડેમો માટે મેજિક બ્લેકઆઉટ મોડ`; buttons `ડાઉનલોડ .APK (સીધું ઇન્સ્ટોલ)` (EN `:1599` `Download .APK (Direct Download)`), `macOS વર્ઝન ડાઉનલોડ (.DMG)`.
- **Windows card** (`:1239-1265`): badge `Windows 10 2004+ (build 19041)`, `v1.2.3`; title `Windows માટે Aavija <span>(બીટા)</span>` → **`(બીટા)` = beta**; desc `નેટિવ WPF ક્લાયન્ટ જેમાં PIN પેરિંગ, ફાઇલ શેરિંગ, સ્ક્રીનશોટ અને ગેસ્ચર ડિટેક્શન (બીટા) છે.`; bullets `✓ .EXE અને .MSIX ઇન્સ્ટોલર` / `✓ લિસનર મોડ (ડેસ્કટોપ-ટુ-ડેસ્કટોપ)` / `✓ MediaPipe ગેસ્ચર સાઇડકાર <b>(બીટા)</b>`; buttons `ડાઉનલોડ .MSIX` (`…/Aavija-windows.msix`), `ડાઉનલોડ .EXE (પોર્ટેબલ)`; `:1263` `Microsoft Store: ટૂંક સમયમાં • Coming soon`.

### 5b. `#architecture` — 4 steps, Gujarati badge digits ૧–૪ (`:1062-1094`)
- Heading `:1065` `હાથના ઇશારાનું બ્રિજ કેવી રીતે કાર્ય કરે છે?` → EN `:1577` `How The Gesture Bridge Works`
- Sub `:1068` → EN `:1578` `Cross-device handshake orchestrated via mDNS and encrypted sockets.`

| Badge | Gujarati title / body | English (i18n `en`) |
|---|---|---|
| **૧** (`:1074`) | `:1075` `બોન્જૂર ડિસ્કવરી` / `:1076` `Android, Windows અને Mac એકબીજાને લોકલ વાઇ-ફાઇ પર શોધે છે. ૬ અંકના PIN થી જોડાણ.` | `:1579` `Bonjour Discovery` / `:1580` `Android, Windows and Mac find each other over local Wi-Fi. Paired with a 6-digit PIN.` |
| **૨** (`:1079`) | `:1080` `GRAB ✊` / `:1081` `એક ડિવાઇસના કેમેરા સામે મુઠ્ઠી વાળો — ફાઇલ અથવા સ્ક્રીનશોટ પકડાય છે.` | `:1581` `GRAB ✊` / `:1582` `Close your fist in front of one device's camera — the file or screenshot is held.` |
| **૩** (`:1084`) | `:1085` `RELEASE 🖐` / `:1086` `બીજા ડિવાઇસ સામે ૧૦ સેકન્ડની વિન્ડોમાં હથેળી ખોલો — ઇશારો મેચ થાય છે.` | `:1583` `RELEASE 🖐` / `:1584` `Open your palm on the other device within the 10-second window — the gesture matches.` |
| **૪** (`:1089`) | `:1090` `આવતું છે ✨` / `:1091` `ફાઇલ સીધી લોકલ વાઇ-ફાઇ પર TLS સોકેટથી આવે છે અને ફોટો વ્યુઅર તુરંત ખૂલી જાય છે.` | `:1585` `Instant Unfold` / `:1586` `The file arrives over TLS on local Wi-Fi and the photo viewer springs open with 'આવતું છે ✨'.` |

Badge animation delays `.55s / 1.1s / 1.65s`, `fxPing 3s ease-out infinite` (`:673-677`).

### 5c. `#compare` table (Gujarati `:992-1058`; English i18n `:1624-1676`; source `docs/marketing/COMPARISON.md:6-16`)
- Heading `:985` → EN `:1624` `What's the difference between Aavija and other sharing apps?`
- Columns `:996-1000`: `લાક્ષણિકતા | Aavija | AirDrop | Quick Share | LocalSend` (EN `:1626` `Feature`)
- Legend `:1057` / EN `:1676`: `✅ = available • ❌ = not available • — = Aavija makes no claim about this. AirDrop is for Apple devices, Quick Share for the Google/Android ecosystem, and LocalSend is an open-source cross-platform app.`
- Rows (EN `:1627-1675`): 1 `Hand-gesture GRAB / RELEASE transfer` — Aavija ✅, others `—`; 2 `Android + Windows + macOS in one app` — Aavija `✅ … (Mac↔Windows coming soon)` (`:1636`), AirDrop ❌, Quick Share ❌, LocalSend ✅; 3 `Works without an account` — all ✅; 4 `No cloud — direct peer-to-peer` — all ✅; 5 `TLS 1.3 + certificate fingerprint pinning` — Aavija ✅, others `—`; 6 `Open source (MIT)` — Aavija ✅, AirDrop ❌, Quick Share ❌, LocalSend ✅; 7 `Gujarati UI` — Aavija ✅, others `—`.

### 5d. `web/docs.html` (202 lines)
- Title `:6` `Aavija Documentation — Setup, Protocol & Security`; theme-color `:11` `#080B11`.
- **Getting Started** (`:97-105`), ordered verbatim:
  1. `:100` `Install Aavija on two devices on the same Wi-Fi.`
  2. `:101` `On Android, open the app (it becomes discoverable).`
  3. `:102` `On macOS/Windows, open Aavija and select the phone.`
  4. `:103` `Enter the 6-digit PIN shown on the desktop into the phone.`
  5. `:104` `Turn on Gesture Mode. GRAB to hold, RELEASE to send within 10s.`
- `:107-108` `First-time pairing walkthrough`: `When you tap a Mac/Windows device on Android, the desktop generates a 6-digit PIN and displays it. The phone shows a PIN entry dialog. Type the PIN and press Submit. Five wrong attempts lock pairing for 5 minutes. Once paired, a token is stored and the PIN is never needed again.`
- `:111-112` `Gesture Mode tips`: `Hold your hand 30–60 cm from the camera. GRAB = close fist, RELEASE = open palm. The hand must be visible for ~0.5s to register. Gesture Mode uses the front camera at ~10 fps; nothing is recorded.`
- **Build from Source** (`:116-121`): `Android: cd android && ./gradlew assembleDebug` / `macOS: cd mac && xcodegen generate --spec project.yml && xcodebuild ...` / `Windows: dotnet build windows/AavijaWindows/AavijaWindows.csproj`
- **Releases** (`:174-179`): `Android: Aavija.apk`, `macOS: Aavija-macOS.dmg / .app.zip`, `Windows: Aavija-windows.msix / .exe`
- **Known Limitations** (`:152-170`): `Mac ↔ Windows direct sharing` → `Not available yet. Android works with Android, macOS and Windows; pair a phone with either desktop. Mac ↔ Windows support is planned.` (`:156`); `Mac↔Mac` → `macOS cannot run the listener (Network.framework listener fails). Use a phone or Windows listener as a relay.` (`:160`); `Windows gesture tracking (beta)` → `Uses a Python/MediaPipe sidecar. A native C++ MediaPipe DLL is scaffolded but requires a local MediaPipe build.` (`:164`)
- **Security** (`:138-145`): `TLS 1.3 with self-signed certs and fingerprint pinning.` / `Token auth before any file byte.` / `Path traversal rejected; writes only under Downloads/GestureShare.` / `200 MB file cap.` / `No silent plaintext fallback.` / `5 PIN attempts then 5-minute lockout.`

### 5e. `web/llms.txt` (89 lines)
`:14` `Platforms: Android 8.0 (API 26)+, macOS 14.0+, Windows 10 version 2004 (build 19041)+`; `:15` `Support matrix: Android ↔ Android, Android ↔ macOS, Android ↔ Windows. Mac ↔ Windows: not yet.`; `:17` `Google Play: coming soon (currently in closed testing)`; `:18` `Microsoft Store: coming soon`; `:22` GRAB/RELEASE + 10-second + 6-digit PIN; `:46-52` download URLs.

---

## 6. Docs — first-run guidance (verbatim)

**`README.md:36-44` (`## 🚀 Getting started`):**
- `:38` `**Install** Aavija on two devices connected to the same Wi-Fi network (see the download table above).`
- `:39` `**Pair** — open Aavija on both devices, pick the other device, and enter the 6-digit PIN once. Devices remember each other after that.`
- `:40` `**GRAB** — close your fist in front of one device's camera to hold a file, photo, or one-shot screenshot.`
- `:41` `**RELEASE** — open your palm on the other device within 10 seconds. The file lands over local Wi-Fi in seconds.`
- `:44` `First time on Windows? See windows/SETUP_WINDOWS.md …`
- `:50-53` `Camera runs only while Gesture mode is active. No frames are ever recorded or transmitted.`

**`windows/SETUP_WINDOWS.md` (39 lines):**
- `:15` `## 2) First-time setup (under 1 minute)`; `:16` `1. Connect your **phone and Windows PC to the same Wi-Fi**.`; `:17` `2. Open **Aavija** on your Android phone.`; `:18` `3. On Windows Aavija, go to **Devices & Pair** and click **Connect & Show PIN**.`; `:19` `4. Enter the 6-digit code on your phone. (One-time only.)`
- `:24` `**Hand gestures (optional):** open **Gesture Eye** and allow camera permission. Make a fist to GRAB, open palm to RELEASE/send. No video is saved or uploaded.`
- `:34` `If Windows asks, allow Aavija on **Private networks** so your phone can find this PC.`
- `:39` `install Python 3 + \`pip install mediapipe opencv-python\` for the webcam sidecar`

**`docs/PROTOCOL.md`:** `:24` `First connection: **Mac shows a 6-digit PIN**, user types it on the phone.`; `:41` `Wrong PIN: allowed **5 attempts**, then lockout for 5 minutes.`; `:177-180` `GRAB (open→fist) and RELEASE (fist→open) are matched **across the two devices**: one side grabs, the other releases, within **10 s**.`; `:169` `Camera runs only when **Gesture mode** is ON (default OFF).`; `:160` `Max file size: **200 MB**.`

**`docs/play-store/STORE_LISTING_METADATA.md:38-41`** (identical in `fastlane/metadata/android/en-US/full_description.txt:5-8`):
`HOW HAND GESTURES WORK` / `• GRAB (Fist): Make a fist in front of your camera to hold a file, photo, or one-shot screenshot.` / `• RELEASE (Open Palm): Open your palm toward the receiving device within 10 seconds to send it over local Wi-Fi.` / `• On-Device Vision: … never recorded or uploaded.`

**`docs/marketing/PRODUCTHUNT.md:162-173`** FAQ answers (cloud/PIN/Windows beta/Mac↔Windows/Play status).

---

## 7. Setup flows at a glance (for the video)

| Platform | First-run surface | Pages | Finish button | Reopen |
|---|---|---|---|---|
| Android | `FirstLaunchOnboarding` 6 scenes | `StartupGuideSheet.kt:121-135` | `"Open the app"` (`:528`) | Settings → `"Replay Intro"` (`SettingsSheet.kt:773-780`) — `"Watch the six-scene first-launch walkthrough again."` (`:775-776`) |
| macOS | `MacSetupGuide` card | `ContentView.swift:333-338` | `"Finish setup"` (`:337`) | NOT FOUND (no replay) |
| Windows | banner + Setup Guide view | `MainWindow.xaml.cs:43-49` | `"Finish setup"` (`:48`) / banner `"Got it"` | nav rail `"Setup Guide"` (`MainWindow.xaml:296`) |
| Web | `#download` cards + `#architecture` 4 steps | `index.html:1167-1268,1062-1094` | n/a | — |
| Docs | `docs.html` Getting Started 5 steps | `docs.html:97-105` | n/a | — |
