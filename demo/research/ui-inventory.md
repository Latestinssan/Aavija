# Aavija — UI Inventory (research)

Read-only catalogue of every screen worth showing in a video, across Android, macOS,
Windows and the web. Each entry: file:line, purpose, states, and verbatim strings.
Gaps say **NOT FOUND**. Pairing/setup screens live in `pairing-flow.md` and
`setup-guide.md`; this file covers everything else.

---

## 1. Android — home / dashboard

**`AdvertiserScreen`** — `MainActivity.kt:299-938`. Layout order (`:670-846`):
`HeaderBar` → `DashboardIntro` → `DiscoverabilityCard` → `STEP 1` → `UnifiedDevicesCard`
→ status pills → `STEP 2` → `QuickShareCard` → `OPTIONAL` → `GestureModeSection` →
`MoreToolsCard`.

| Block | Ref | Verbatim strings |
|---|---|---|
| Header | `HeaderBar` `MainActivity.kt:1168-1209`; logo `R.drawable.logo_wide_header_bright` (`:1174`); settings icon `ic_header_settings` contentDescription `"Settings"` (`:1202-1203`) | — |
| Intro | `DashboardIntro` `:1009-1027` | `"Share across your devices."` (27.sp Bold, `:1014`); `"A simple, private way to move things around."` (14.sp, `:1022`) |
| Section headings | `DashboardSectionHeading` `:1029-1059` | `:703-705` `"STEP 1"` / `"Choose a destination"` / `"Tap the device you want to send your file to."`; `:793-795` `"STEP 2"` / `"Share a file"` / `"Choose a file or photo to send over your local Wi-Fi."`; `:813-815` `"OPTIONAL"` / `"Gesture sharing"` / `"Use an open hand or fist to move files through the air."` |
| Discoverability | `DiscoverabilityCard` `:1211-1299` | `"Ready to share"` / `"Connecting to Wi-Fi…"` (`:1265`), `"$name is visible nearby"` / `"Nearby devices will appear here automatically."` (`:1273-1275`), badge `"LIVE"`/`"WAIT"` (`:1289`), pulse `tween(1_200, FastOutSlowInEasing, Reverse)` (`:1219`) |
| Device radar | `UnifiedDevicesCard` — see `pairing-flow.md` §4.4 | `"Devices nearby"`, `"Choose where your file should go"`, `"$n online"`/`"Searching"`, `"Unpair ✕"`, empty `"Looking for your devices"` + `"📡"` |
| Quick share | `QuickShareCard` `:1061-1131`, radius `22.dp` (`:1071`) | `"Choose a file"` (`:1101`); sub-copy `:1110-1116` `"$size · Ready for gesture sharing"`, `"Send to $target over your local Wi-Fi."`, `"Pick a file now, then connect to a nearby device."`, `"Choose a file to prepare a gesture handoff."`; trailing `"→"`/`"Change"` (`:1124`) |
| Blackout entry | `MoreToolsCard` `:1133-1166`, radius `18.dp` (`:1138`), glyph `"◐"` (`:1156`) | `"Magic blackout"` (14.sp SemiBold, `:1160`), `"Black out the screen for demos and presentations."` (11.5.sp, `:1161`), `"→"` (`:1163`) |
| Gesture section | `GestureModeSection` (pose badges `:2050-2057`, HOW TO SHARE `:2089-2109`, screenshot toggle `:2113-2148`) | pose `"✊ Gripped $file — Aim & open hand 🖐"`, `"🖐 Direct Beaming $file!"`, `"Aim at $target: ✊ Fist to hold • 🖐 Palm to throw"`, `"Open hand — ready to grab"`, `"Fist — holding screenshot"`, `"Show your hand to the camera"`; screenshot on `"Screenshots ready • GRAB captures your screen, RELEASE shares it"` (`:2117`), off `captureProblem ?: "Screen capture is off. Enable it to GRAB screenshots."` (`:2132-2133`) + `"Enable screenshot sharing"` (`:2143`) |
| Exit warning | `:921-936` | title `"Gesture sharing is on"`; text `"Closing the app while Gesture Mode is on keeps the camera running in the background and may drain battery. Screen recording permission is required for screenshots."`; buttons `"Stop & exit"` / `"Keep running"` |
| Dead cards | `AvailableMacsCard` `:1301-1441`, `AvailablePhonesCard` `:1457-1658` — **no call sites** | would show `"AVAILABLE MACS"`, `"OTHER PHONES"`, `"Searching for Macs on this network…"` — do not use |

**Transfer status pill** — `TransferStatusPill` `MainActivity.kt:1698-1727` (13.sp SemiBold, radius `14.dp`); pairing pill `StatusPill` `:1660-1696`.

---

## 2. Android — transfer progress

**`TransferOrbOverlay`** — `TransferAnimation.kt:55-288`, shown while `state.isReceiving || state.isSending` (`MainActivity.kt:626-629,850-853`), label `state.transferStatus ?: "Sharing…"`.

- Headline **Gujarati** `"આવતું છે"` 32.sp Black with gradient brush (`:228-249`).
- Sub-line `"Streaming bytes securely over Wi-Fi"` (`:278`, `#00E5FF` @0.85).
- Glass pill `#131A29` @0.88, radius `20.dp` (`:254-263`); overlay bg black @0.65 (`:75`).
- Orb colors `#00E5FF` (`:141,151,171`), `#7C4DFF` (`:152`), particles `#C084FC` (`:186`), core sweep `#00E5FF / #818CF8 / #A855F7` (`:196-199`).
- Animations: enter `fadeIn(tween(220))` + spring `damping 0.68`; spins `tween(3_000)`/`tween(2_400)` Linear, pulse `tween(900)`, ripple `tween(1_500)`, shimmer `tween(2_200)` (`:64-222`).

**Status strings** (no numeric % / progress bar — **NOT FOUND**):
`BonjourAdvertiser.kt` — `"File too large (max 200 MB)."` (`:465`), `"Ready to beam $name — Aim & RELEASE 🖐 or GRAB ✊"` (`:477`), `"Ready to beam $name — tap Direct Release 🖐 or choose device"` (`:479`), `"Direct Release 🖐: Beaming ${file.name}…"` (`:511`), `"Screenshot is larger than the 200 MB limit."` (`:524`), `"Screenshot ready — RELEASE on the other device within 10 s"` (`:543`), `"Screenshot ready — waiting for the other device"` (`:545`), `"આવતું છે... Receiving ${header.filename}"` (`:995`), `"Could not save ${header.filename}"` (`:1012`), `"Saved ${header.filename} to Downloads/GestureShare"` (`:1026`), `"Deleted ${header.filename}: hash mismatch"` (`:1057`), `"Transfer failed: …"` (`:1067`), `"Sending ${file.name}…"` (`:1084`), `"Sent ${file.name} to Mac ✓"` (`:1116`), `"Failed to send ${file.name}: …"` (`:1120`).
`PeerConnector.kt` — `"Sending ${file.name} to ${peer.name}…"` (`:701`), `"Type this PIN on ${peer.name} to pair."` (`:260`), `"Paired with ${peer.name}"` (`:284,434`), `"${peer.name} no longer trusts this phone — tap it to pair again."` (`:895`).
`AavijaRuntime.kt` — `"✊ ${staged.name} held in hand — Aim at device & RELEASE 🖐 to beam!"` (`:314`), `"Capturing screenshot…"` (`:327`), `"Screen capture is off — enable it in Gesture Mode to grab screenshots."` (`:379`), `"Direct Release 🖐: Beaming ${file.name} to $targetMac…"` (`:434`), `"🖐 Direct Release armed: Tap or aim at a device to beam ${file.name}!"` (`:457`).

**Notifications:** incoming full-screen `"આવતું છે ⚡ Receiving $filename"` / `"Incoming file via Aavija mid-air gesture share…"` (`BonjourAdvertiser.kt:1276-1277`), channel `"Incoming Transfers (આવતું છે)"` (`:1252`); gesture service `"Aavija gesture sharing"` + `"Camera + screen capture ready — GRAB to capture, RELEASE to share"` / `"Camera scanning for gestures — open Aavija to enable screenshots"` + action `"Turn off"`, channel `"Gesture sharing"` (`GestureShareService.kt:200-233`).

**Destination:** `Downloads/GestureShare` (`ReceivedFiles.kt:39-42`). Limits: `MAX_FILE_BYTES = 200 MB`, `CHUNK_BYTES = 1 MB` (`FileTransfer.kt:33-36`).

---

## 3. Android — pinch-to-zoom received-file viewer

**`ReceivedPhotoViewer`** — `PhotoViewer.kt:99-449`. Features doc `:87-98` (`Pinch to Zoom (1x to 5x)`, pan, double-tap, swipe down to dismiss).

- Zoom `detectTransformGestures` `:225-249`, clamp `scale.coerceIn(1f, 5f)` (`:227`); double-tap toggles `1f` ↔ `2.5f` (`:206-219`); swipe-down dismiss at `dragOffsetY > 160f` (`:243`); entrance spring `damping 0.80, StiffnessMediumLow` (`:164-167`); photo delayed `delay(1100)` (`:139`).
- Strings: `"Loading screenshot…"` (`:284`); **gu** pill `"આવતું છે ✨"` (15.sp Bold, `:331`); close `"✕"` (`:355`); buttons `"Open in Photos"` (`:420`, 46.dp radius `16.dp`) and `"Done"` (`:438`); arrival words `["આવતું","છે"]` 34.sp Bold `#EAF6FB` (`:536,579-589`); toast `"No Photos app could open it."` (`:601`).
- Auto-open via setting `autoOpenReceivedPhotos` (default `true`, `AavijaSettingsStore.kt:34`), wired `MainActivity.kt:469-486,631-636,855-861`.

---

## 4. Android — screenshot capture UI

**Controller** — `ScreenCaptureController` `ScreenCapture.kt:48-343`; `CAPTURE_TIMEOUT_SECONDS = 4L`, `CACHE_DIR = "screenshots"` (`:59-60`), filename `"Aavija-Screenshot-$stamp.png"` (`:300`).

Error strings (verbatim): `"Screen capture permission was not granted."` (`:96`), `"This device cannot share the screen."` (`:103`), `"Android refused screen capture: …"` (`:111`), `"Screen sharing stopped. Turn Gesture Mode off and on to allow screenshots again."` (`:125`), `"Screen capture is off. Enable it in Gesture Mode first."` (`:143`), `"Couldn't start the screenshot worker."` (`:152`), `"Couldn't capture the screen."` (`:164`), `"Couldn't start the screenshot: …"` (`:173`), `"The screen didn't produce a screenshot in time."` (`:234`), `"The screenshot frame was empty."` (`:238`), `"The screenshot couldn't be encoded."` (`:245,249`), `"The screenshot file was empty."` (`:254`).

Home toggle UI (`MainActivity.kt:2113-2148`): active `"Screenshots ready • GRAB captures your screen, RELEASE shares it"` (`:2117`); inactive + button `"Enable screenshot sharing"` (`:2143`). Staged banner (`:1773,1839`): `"ARMED IN HAND ✊"` / `"ARMED FOR GESTURE BEAM ⚡"`; `"✊ Fist to hold • 🖐 Palm to beam"` / `"Aim & open hand 🖐 to beam"`.

---

## 5. Android — Magic Blackout mode

**Entry points:** home `MoreToolsCard` (`MainActivity.kt:837-843,1133-1166`), Settings row `"Enter Magic Blackout Mode"` / `"Pitch-black screen with active gesture camera."` (`SettingsSheet.kt:758-761`), home-screen **widget**, deep link `aavija://…enter_blackout` (`MainActivity.kt:143-152,221-243`).

- **Widget:** `BlackoutWidgetProvider.kt:10-26` → `putExtra("enter_blackout", true)` (`:14`); layout `res/layout/widget_blackout.xml:12` text **`"🪄 Blackout"`** (white, 14sp bold); provider info `res/xml/blackout_widget_info.xml:3-8` (`minWidth 80dp`, `minHeight 40dp`, `resizeMode none`, `home_screen`); manifest receiver `AndroidManifest.xml:72-81`.
- **Overlay** (`MainActivity.kt:556-639`): pure `Color.Black` fullscreen (`:560`), immersive bars (`:503-523`), double-tap exits (`:563-570`), tap shows hint, hidden 1×1 camera preview keeps scanning (`:579-590`), hint `"✨ Magic Mode • Gesture Camera Active • Double-tap to exit"` (`:616`, white @0.40, 13.sp, letterSpacing 0.5sp, auto-hide `delay(2500)` `:611`), capture-problem text (`:592-601`), `TransferOrbOverlay` (`:626-629`), photo viewer (`:631-636`).
- It is **both** an overlay screen and a launcher widget.

---

## 6. Android — settings sheet

**`SettingsSheet`** — `SettingsSheet.kt:83-1115`. Header `"Settings"` (`:262`), close `"✕"` (`:277`), search placeholder `"Search settings (camera, privacy, delete, theme…)"` (`:291`), empty `"No settings match \"$searchQuery\""` + `"Clear search"` (`:351,358`). Sheet `0.92 × 0.88`, radius `32.dp`, shadow `32.dp`, border `1.2.dp` (`:232-240`), glass `#EE090D1A` / `#F2FFFFFF` (`:116`). Sections radius `20.dp` (`:1147-1151`).

1. **`"Account, Privacy & Data"`** (`:366`) — signed-in `"Google User"`/`"Firebase Authenticated"` (`:416,424`), `"Sign Out"` (`:441`), `"Firebase Auth Active"` (`:465`), `"Delete Account & Data"` (`:473`); signed-out `"Sign in with Google"` (`:525`) + `"Optional identity verification via Firebase"` (`:532`) + `"Sign In"` (`:545`); `"Privacy Policy"` / `"How Aavija handles local Wi-Fi, camera & optional Google Sign-In."` (`:571-572`); `"Account & Data Deletion Guide"` (`:582-583`).
2. **`"Camera, Capture & Background"`** (`:593`) — `"Auto-Stop Camera & Capture on Minimize/Close"` (`:597`), `"Screen Capture for Screenshots"` / `"Allow one-shot MediaProjection screenshots when you GRAB in Gesture Mode."` (`:611-612`), `"Preferred Camera Lens"` / `"Choose which camera detects GRAB and RELEASE gestures."` (`:625-626`, Front/Back `AavijaSettingsStore.kt:9-12`), `"Gesture Sensitivity"` / `"Fast reacts quicker; Precise reduces accidental triggers."` (`:641-642`, Fast/Balanced/Precise `AavijaSettingsStore.kt:14-23`).
3. **`"Network & Transfers"`** (`:657`) — `"Automatic Wi-Fi mDNS Discovery"` / `"Scan local Wi-Fi automatically for Mac, Windows & Android peers."` (`:661-662`), `"Auto-Open Received Photos"` / `"Open incoming images automatically in the edge-to-edge viewer."` (`:675-676`).
4. **`"Appearance & Feedback"`** (`:689`) — `"Theme Mode"` / `"Switch between System, Dark, or Light appearance."` (`:693-694`, labels `"System"`,`"Dark"`,`"Light"` `:699-701`), `"Sound Effects"` (`:713-714`), `"Haptic Feedback"` (`:727-728`), `"Keep Screen Awake in App"` (`:741-742`).
5. **`"Quick Actions"`** (`:755`) — `"Enter Magic Blackout Mode"` (`:760`), `"Replay Intro"` / `"Watch the six-scene first-launch walkthrough again."` (`:775-776`), `"Help & Setup"` / `"Install Aavija on macOS or Windows, plus pro tips."` (`:790-791`), `"Open On-Device Assistant"` (`:804-805`).
6. **`"Security & Storage"`** (`:818`) — paired rows `"Windows PC • TLS 1.3"` / `"macOS • TLS 1.3"` (`:853`), `"Android Phone • Paired"` (`:899`), `"Unpair ✕"` (`:869,915`), `"Clear Temporary Cache ($size)"` / `"Remove cached screenshots and staged outgoing temp files."` (`:930-931`), `"Reset All Paired Devices"` / `"Clear all pinned TLS 1.3 certificates and pairing tokens."` (`:945-946`).
7. **`"About Aavija"`** (`:957`) — `"Aavija (આવી જા) $version"` (`:980`), `"Native hand-gesture file & screenshot sharing over local Wi-Fi without cloud servers."` (`:987`), `"📸 @latestinssan"` (`:1006`), `"🌐 aavija.ponsrischool.in"` (`:1022`).

Dialogs: `"Delete Account & Data?"` + `"Delete Permanently"`/`"Cancel"` (`:1044-1078`); `"Reset All Paired Devices?"` + `"All pinned TLS 1.3 device certificates and session tokens will be removed. You will need a 6-digit PIN to pair again."` + `"Reset All"`/`"Cancel"` (`:1080-1114`).
**No language/locale section — NOT FOUND.**

---

## 7. Android — assistant sheet

**`GeminiSheet`** — `GeminiSheet.kt:61-206`: `"Aavija Assistant"` (`:241`), badge `"ON-DEVICE"` (`:252`), `"Device Monitor • Unpair Control • TLS 1.3"` (`:261`), loading `"Gemini is analyzing connected devices..."` (`:168`), chips `"Which devices are connected?"`, `"Unpair my Mac"`, `"Unpair Windows PC"`, `"How do gestures work?"` (`:376-381`), placeholder `"Ask Gemini (e.g. \"Which devices are connected?\")..."` (`:427`), sender `"Gemini"` (`:301`).

---

## 8. macOS — menu-bar app

**`AavijaApp.swift`** — `@main struct AavijaApp: App` (`:5-6`); `MenuBarExtra { ContentView(...) } label: { Text("આવી જા") }` (`:63-69`) — menu-bar label is the **Gujarati string `"આવી જા"`** (`:68`). `.menuBarExtraStyle(.window)` (`:70`) → panel, not dropdown. No commands/settings scene; no Dock icon — `Info.plist:23-24` `LSUIElement = true` (`mac/project.yml:45`: *"app is an 'agent': menu-bar only, NO Dock icon"*). Wiring at init (`:26-57`): browser → connector poll, gesture → connector, `macAdvertiser.start()`.

**Panel — `ContentView.swift` (240 pt wide, `padding(20)`, `:313-314`), sections in order:**
1. Setup guide (`:16-19`) if not seen
2. Logo 180×120 (`:20-23`), `Text("Aavija")` (`:25`), `Text("Gesture sharing over Wi-Fi")` (`:28`)
3. Search status dot: `"Searching on this Wi-Fi…"` / `"Not searching"` (`:39`)
4. Device list / empty (`:45-51`); row `"Paired"`/`"Pair"` (`:69`)
5. PIN block (`:86-96`)
6. Pairing status (`:99-104`)
7. Link line `"Connected to …"` / `"Disconnected — … isn't reachable"` (`:110-124`)
8. Wire status `"Connecting…"`/`"Connected ✓"`/`"Failed: …"` (`:132-149`)
9. `Button("Send file to phone…")` (`:152`) + transfer status (`:161-166`)
10. Gesture mode (`:168-203`): `"Gesture mode"`, `"Camera runs only while this is on"`, camera preview 140 pt, `poseHint`, `"Last gesture: …"`
11. Capture (`:207-294`): `"Capturing your screen…"`, `"Holding: \(held)"`, `"SCREENSHOT TARGET"` (`:243`), segmented picker, `Label("Entire Screen", systemImage: "display")` (`:261`), `Label("Active App", systemImage: "macwindow")` (`:268`), `Button("Or hold a file for gesture…")` (`:273`), error + `Button("Open Screen Recording settings…")` (`:283`)
12. `Button("Unpair")` (`:303`), `Button("Quit Aavija")` (`:309`)
13. Transfer-orb overlay while `connector.isTransferring` (`:315-321`) with label `connector.transferStatus ?? "Sharing…"` (`:318`)

---

## 9. macOS — Notch Eye HUD

**`GestureEyeHUD.swift`** — phases enum (`:11-19`): `hidden, open, closed, capturing, sharing, success, failure`.

- Panel (`:126-213`): `panelSize = NSSize(width: 280, height: 100)` (`:130`); `.borderless, .nonactivatingPanel`, `level = .statusBar`, `ignoresMouseEvents = true` (`:166-176`); positioned under notch/menu bar, centered, 8 pt below (`:192-212`).
- Actions & detail strings: `grab()` → `"GRAB detected"` (`:45`); `release()` → `"RELEASE received"` (`:51`), auto-hide `2.4 s` (`:53`); `capturing()` → `"Taking a screenshot"` (`:58`); `ready()` hide `2.2 s` (`:71`); `delivered()` hide `2.5 s` (`:84`); `failure()` hide `3.4 s` (`:91`).
- Titles (`:329-339`): `""` / `"Eyes open"` / `"Holding"` / `"Capturing"` / **`"જતું છે"`** / `"Delivered"` / `"Needs attention"`. Sharing title is Gujarati with a 3-stop gradient (`:266-278`).
- Card (`:238-316`): 260×80, `RoundedRectangle(cornerRadius: 26, style: .continuous)`, dark `Color.black.opacity(0.38)` (`:243`), stroke gradient white 0.52→0.07→0.24 (`:301-313`), shadow `.black.opacity(0.42), radius: 20, y: 10` (`:315`).
- Dismiss fade `NSAnimationContext.duration = 0.22` (`:153`) after `0.3 s` delay (`:149`); eye animation paused at 30 fps (`:248`).
- Detail strings fed from `Connector.swift`: `"Screenshot ready"` (`:707`), `"Screenshot captured"` (`:710`), `"Pulling from your phone…"` (`:758`), `"Saved \(header.filename)"` (`:866`), `"File failed its checksum"` (`:869`), `"Transfer was cut short"` (`:878`), `"Couldn't reach your phone"` (`:1325,1332`), `"Phone rejected the file"` (`:1474`), `"Screenshot is too large"` (`:682`), `"Couldn't capture"` (`:717`).

---

## 10. macOS — Liquid Glass capture + transfer orb

**`LiquidGlassCapture.swift`** — `CaptureEffectPanel.show()` (`:18-63`): full-screen click-through `.nonactivatingPanel` at `.floating` level (`:35`); **850 ms** bloom then **0.50 s** alpha fade, then 520 ms before `orderOut` (`:50-60`). **No text by design** (comments `:4-10`: *"no text, no centre-stage panel"*).
`AmbientCaptureView` (`:69-158`): aurora `opacity 0.85`, `blur radius: 72` (`:79-80`); edge glint `opacity 0.60` (`:83`); white flash `opacity 0.075` (`:86`); `.easeOut(duration: 0.32)` in, `.easeOut(duration: 0.62)` flash-out (`:92-97`); 4 aurora blobs (`:105-108`).

**`TransferOrbView.swift`** — shown only while bytes move (`ContentView.swift:315-321`), spring `.spring(response: 0.35, dampingFraction: 0.68)` (`:323`). Gujarati title `"જતું છે"` at `.system(size: 26, weight: .black, design: .rounded)` (`:70-71`); ring 76 pt, 8 pt stroke, angular gradient (`:45-58`); core 38 pt white 0.92 pulsing (`:62-65`); 14 particles (`:35-42`); animations spin `.linear(duration: 2.2).repeatForever`, pulse `.easeInOut(duration: 0.8)`, burst `.easeOut(duration: 1.3)` (`:94-102`); panel 150×150 (`:67`); backdrop `Color.black.opacity(0.42)` (`:18`).

---

## 11. Windows — main window

**`MainWindow.xaml`** — `Title="Aavija — Gesture AirDrop over Wi-Fi"` (`:5`); 980×680, min 840×590 (`:6-9`); `WindowStyle="None"` + `WindowChrome CornerRadius="16"` (`:11,19-24`); drag-drop (`:14-18`).

**Custom title bar** (`:167-228`): `"AAVIJA"` + `"WINDOWS"` badge (`:178-181`), center pill default `"Scanning Wi-Fi for phones…"` (`:196`), `"Send Clipboard"` / tooltip `"Send Clipboard (Ctrl+Shift+V)"` (`:202-211`), `"Hide to System Tray"` (`:214`), `"Minimize"` (`:217`), `"Maximize / Restore"` (`:220`), `"Close"` (`:223`).

**Left nav rail** (`:237-324`), label `"WORKSPACE"` (`:246`): **`"Studio"`** (`:251`), **`"Devices & Pair"`** (`:258`), **`"Gesture Eye"`** (`:265`), **`"Activity"`** (`:273`) + count badge, **`"Settings"`** (`:289`), **`"Setup Guide"`** (`:296`); bottom `"Gesture Eye"` + sub `"Off"` (`:306-307`), `"Open Downloads Folder"` (`:316`).

**View 1 Studio** (`:336-536`): welcome banner (§ setup-guide); hero card — badge `"UNPAIRED"` (`:376`) → runtime `"READY TO CONNECT"`/`"LIVE LINK"`/`"OFFLINE"` (`MainWindow.xaml.cs:1051,1071`), title `"Connect your phone"` (`:380`), buttons `"Pair Device"` (`:390`), `"Pull from Phone"` (`:394`); drop zone `"Drop files anywhere here"` (`:418`), sub `"Encrypted over TLS 1.3 with SHA-256 verification • Up to 200 MB per file"` (`:420`), radios `"Send Immediately"`/`"Hold for Gesture"` (`:436,440`); 4 tiles (`:447-479`): `"Send File"`+`"Ctrl+O"`, `"Capture Screen"`+`"All Monitors"`, `"Active Window"`+`"Front App"`, `"Hold for Gesture"`+`"GRAB → RELEASE"`; staged card `"HELD IN HAND FOR GESTURE"` (`:504`), `"Send Now"`/`"Clear"` (`:510-511`); `"LATEST TRANSFER"` strip (`:525`) with `"No transfers in this session yet"` (`:526`), `"All Activity"` (`:532`).

**View 2 Devices & Pair** (`:539-678`): `"Devices & Pairing"` (`:542`), mDNS sub (`:543`), `"Refresh Radar"` (`:545`); PIN banner (pairing-flow §4.8); `"Nearby Phones"` (`:575`), `"Connect & Show PIN"` (`:583`), `"Disconnect Phone"` (`:584`); expander `"Advanced connection details (optional)"` (`:589`) with `"Phone address"`, `"Port"`, `"Custom PIN (optional)"`, `"Session name"` default `"win1"` (`:601-621`); `"Saved Phones"` (`:641`) / `"No phones paired yet."` (`:642`) with `"Connect"`/`"Forget"` (`:653-654`); `"This PC"` card (`:667`) — `"Ready to be found by your phone"` (`:668`), `"Show New Code"` / `"Pause Visibility"` (`:671-672`).

**View 3 Gesture Eye** (`:681-761`): `"Gesture Eye & Handshakes"` (`:682`), `"Camera Gesture Mode"` (`:692`), status `"Off — camera not running"` (`:693`), `"Last gesture: none"` (`:694`), privacy `"Camera is used only for hand gestures. No video is saved or uploaded."` (`:695`), `"Start"`/`"Stop"` (`:698-699`), camera preview 170 min-height + `"Camera preview"` (`:706`); `"Auto-Capture Target on GRAB"` (`:717`) + radios `"Entire Screen"`/`"Active Window"` (`:722-723`); handshake rules card (`:730-760`, see setup-guide §4).

**View 4 Activity** (`:764-807`): `"Transfer Activity"` (`:767`), `"Clear History"` (`:770`), `"No transfers recorded yet."` (`:775`), rows with `"Open"`/`"Folder"` (`:797-798`).

**View 5 Settings** (`:810-900`): `"Download Folder"`/`"Screenshot Folder"` (`:816,828`) with `"Browse…"`/`"Open"`; toggles `"Studio Sound Effects"` (`:846`), `"Floating Gesture Eye HUD"` (`:854`) sub `"Show sleek top-center Eye pill when gestures fire."` (`:855`), `"Auto-Open Received Images"` (`:862`), `"Minimize to System Tray on Close"` (`:870`), `"Auto-Start Gesture Mode on Launch"` (`:878`), `"Start Aavija with Windows"` (`:886`); about `"Aavija for Windows"` (`:896`).

**Status bar** (`:1023-1029`): `StatusText` default `"Ready."` (`:1026`), right `"TLS 1.3 • mDNS Ready"` (`:1027`).

**Drag curtain** (`:1031-1045`): `"Drop to Beam to Phone"` (`:1042`), sub default `"Release mouse to send immediately over TLS Wi-Fi"` (`:1043`), runtime `"Release to hold file in hand for Gesture Mode"` / `"Release to send immediately to your phone"` (`MainWindow.xaml.cs:443-445`).

**Orb overlay** mounted at `MainWindow.xaml:1051`.

---

## 12. Windows — tray + floating HUD + transfer overlay

**Tray icon** — `MainWindow.xaml.cs:247-290` (`SetupTrayIcon`): menu `"Open Aavija"`, `"Send File…"`, `"Capture Screen & Hold"`, `"Toggle Gesture Eye"`, `"Open Downloads Folder"`, separator, `"Quit Aavija"` (`:268-278`); tooltip `"Aavija — Gesture AirDrop over Wi-Fi"` (`:283`); double-click restores (`:287`); close-to-tray (`:213-218`) with balloon `"Aavija is still running"` (`:217`); startup command `"\"" + exe + "\" --tray"` under Run key `"Aavija"` (`:1295-1299,1274`).

**Floating HUD** — `FloatingHudWindow.xaml` (+ `.cs`): window 310×64, topmost, no taskbar, hit-test off (`:4-13`); pill `Background="#EB090F1E"`, `CornerRadius="26"`, shadow blur `16` depth `3` opacity `0.55` (`:14-22`); eye ring 34×34 `CornerRadius="17"` stroke `#00E5FF` 1.5 (`:30-37`); open-eye ellipses `#00E5FF` (`:40-45`); closed lid path `#F59E0B` (`:47-53`); defaults `"Gesture Eye Active"` (`:59`), `"Show open palm or fist"` (`:64`).
Phases (`FloatingHudWindow.xaml.cs:8-16`): `Open, Closed, Capturing, Sharing, Success, Failure`. Auto-hide **2.6 s** (`:25`); top-center, `Top = area.Top + 14` (`:64-69`); accents default `#00E5FF`, Closed `#F59E0B`, Capturing `#38BDF8`, Sharing `#7C4DFF`, Success `#10B981`, Failure `#EF4444` (`:39-47`).
Call sites (`MainWindow.xaml.cs`): `109` `"જતું છે • Sending"` / `"આવતું છે • Receiving"` (autoHide false); `120` `"{DirectionLabel} ✓"`; `127` `"Transfer failed"`; `136` `"Phone GRAB"` / `"Opening PC hand to pull…"`; `141` `"Phone RELEASE"` / `"Beaming matched item…"`; `152` `"PC GRAB detected"` / `"Hold steady — RELEASE on phone within 10s"`; `157` `"PC RELEASE detected"` / `"Listening for phone match"`; `770` `"Capturing…"` / `"Active window"` or `"Full desktop"`; `786` `"Screenshot Ready"` / `"{result.Description} • RELEASE on phone to send"`; `793` `"Capture failed"`; `901` `"Gesture Eye Active"` / `_gesture.Status`.

**Transfer overlay** — `Controls/TransferOrbOverlay.xaml`: backdrop `#C8040710`, card `#E80D1528`, `CornerRadius="22"` (width 330) inside `CornerRadius="16"` (`:24-32`); storyboard (`:6-21`) ring rotate `0→360` **1.9 s**, outer orbit `360→0` **3.2 s**, core scale `0.90→1.10` **0.75 s** AutoReverse, all Forever; ring gradient stops `#00E5FF`, `#7C4DFF`, `#22D3EE` (`:54-56`); core radial `#FFFFFF → #99ECFF → #00E5FF` (`:68-70`); particles `#00E5FF`, `#7C4DFF`, `#38BDF8`, `#A78BFA` (`:41-44`); defaults title `"જતું છે"` (`:78`), `"Sending file…"` (`:86`), `"Preparing encrypted TLS stream…"` (`:107`).
Runtime (`TransferOrbOverlay.xaml.cs`): `direction == Sent ? "જતું છે" : "આવતું છે"` (`:21`); `"Encrypted TLS tunnel…"` (`:26`); progress `$"{FormatBytes(done)} / {FormatBytes(total)}  ({pct}%)"` (`:36`).

---

## 13. Web — sections worth showing

`web/index.html` body order: header (`:704-738`) → hero (`:742-867`) → `#trailer` (`:870-897`, YouTube `https://youtu.be/MzRZ1XpqWqM`) → `#features` (`:900-979`) → `#compare` (`:982-1059`) → `#architecture` (`:1062-1094`, 4 Gujarati-badge steps) → `#creator` (`:1099-1164`, founder card `:1115` photo) → `#download` (`:1167-1268`, 3 platform cards) → `#faq` (`:1271-1353`) → footer (`:1381-1394`).

**Gesture simulation button** (`:787-788`): label `✨ હાથના ઇશારાનું સિમ્યુલેશન જુઓ` (EN `:1559` `Simulate Gesture Transfer`), status `:785` `Live Simulation: Local Wi-Fi (1922.168.1.0/24)` (EN `:1558`); auto-runs once on scroll into view (`:2006-2011`, IntersectionObserver threshold `.55`, `setTimeout … 900`). Steps: `GRAB ✊ પકડ્યું` (`:1778`), `જતું છે (Sending…)` (`:1781`), `પૂર્ણ ✓ (Done)` (`:1799`), `આવી જા (Ready)` (`:1801`); fake placeholder `[ Xcode — Active App Screenshot ]` (`:845-847`).

**`web/docs.html`** (202 lines): sidebar + Getting Started 5 steps, First-time pairing walkthrough, Gesture Mode tips, Security, Known Limitations, Build from Source, Releases (all quoted in `setup-guide.md` §5d).

---

## 14. Screens ranked for a video (see also `storyboard.md`)

The strongest real screens: Android home radar (`UnifiedDevicesCard`), Android PIN dialog
(`PinEntryPopup`), Android transfer orb (`TransferOrbOverlay`), Android photo viewer
(`ReceivedPhotoViewer`), Android Magic Blackout overlay, macOS menu-bar panel with PIN,
macOS Notch Eye HUD, Windows Studio view, Windows Gesture Eye + floating HUD, website
`#architecture` 4-step block.
