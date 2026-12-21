# Aavija — Visual Assets & Demo/Mock Modes (research)

Read-only inventory of every public-safe image usable in a video, how to capture the
missing ones, and every known way to run the flows without real hardware.
**Forbidden paths (never opened, never used):** `store-shots/raw/`, the nested
`store-shots/store-shots/` (both unredacted). `.gitignore` now guards `store-shots/raw/`.

---

## 1. Asset inventory (public-safe, dimensions measured with `sips`)

### A. `docs/play-store/source-screenshots/` — Android phone captures, all **1080×2400**

| Path | Screen |
|---|---|
| `docs/play-store/source-screenshots/home.png` | Android home/radar device list (mapped `home_multi`, `tools/generate_play_graphics.py:22`) |
| `docs/play-store/source-screenshots/pairing_pin.png` | Pairing-PIN screen — **generated sample** (`make_sample_pairing_screen`, `generate_play_graphics.py:531-565`; `SAMPLE PIN` label `:555`, digits `482915` `:557`) |
| `docs/play-store/source-screenshots/settings.png` | Settings screen (mapped `settings`, `:26`) |
| `docs/play-store/source-screenshots/setup_camera.png` | Setup guide — camera permission scene (mapped `guide_3`, `:25`) |
| `docs/play-store/source-screenshots/setup_grab.png` | Setup guide — GRAB practice scene (mapped `guide_1`, `:23`) |
| `docs/play-store/source-screenshots/setup_welcome.png` | Setup guide — welcome scene (mapped `guide_2`, `:24`) |

### B. `store-shots/out/` — Microsoft Store artwork (1920×1080 canvas; captions from `store-shots/make_shots.py:25-43`)

| Path | px | Content |
|---|---|---|
| `store-shots/out/01-studio.png` | **1920×1080** | Windows app in studio shot; caption `:26` `Send files to your phone, instantly`. PH "Gallery 4 — app in studio shot" (`PRODUCTHUNT.md:121`) |
| `store-shots/out/04-setup-guide.png` | **1920×1080** | Setup-guide/pairing shot; caption `:29` `Pair once with a 6-digit PIN`. PH "Gallery 5 — setup guide" (`PRODUCTHUNT.md:122`) |
| `store-shots/out/box-art-1080x1080.png` | **1080×1080** | PH thumbnail box art (`PRODUCTHUNT.md:117`) |
| `store-shots/out/poster-720x1080.png` | **720×1080** | Vertical poster; PH Gallery 3 (`PRODUCTHUNT.md:120`) |

(Captions 2 & 3 deliberately unused — `SKIP_REASONS` `make_shots.py:40-43`.)

### C. `web/` images

| Path | px | Used for |
|---|---|---|
| `web/logo.png` | **1024×1024** | favicon + apple-touch-icon (`index.html:14,17`), schema logo (`:57`) |
| `web/logo-wide.png` | **1536×1024** | `docs.html` og:image & twitter:image (`docs.html:21,25`) |
| `web/logo-wide-header.png` | **892×244** | site header logo (`index.html:707`) + footer (`:1383`) |
| `web/share-1200x630.png` | **1200×630** | OG/Twitter share card (`index.html:25,34`) |
| `web/aavija-studio-preview.png` | **1398×882** | Windows app studio shot — demo scene 2 (`demo/README.md:42`). ⚠️ **untracked in git** — production references it; flagged to user, not committed |
| `web/preet-profile.jpeg` | **460×460** | founder photo (`index.html:1115`) — personal; use only if the founder card is shown |

### D. Root logos

| Path | px |
|---|---|
| `logo.png` | **1024×1024** (store-shots `LOGO_PATH` `make_shots.py:22`; Play icon source `generate_play_graphics.py:19`) |
| `logo-wide.png` | **1536×304** |
| `demo/logo-wide-header.png` | 892×244 (demo copy) |

### E. Android drawables (`android/app/src/main/res/drawable/`)

| Path | px | Purpose |
|---|---|---|
| `guide_laptop.png` | **273×186** | setup-guide illustration (laptop/desktop) — **UNREFERENCED** in code |
| `guide_phone.png` | **136×272** | setup-guide illustration (phone) — **UNREFERENCED** |
| `ic_hand_grab.xml`, `ic_hand_raised.xml` | vector | **UNREFERENCED** anywhere in repo |
| `logo_wide_header.png`, `logo_wide_header_bright.png` | — | header logos (`MainActivity.kt:1174`) |
| `ic_apple_logo_clean.png`, `ic_windows_logo.png`, `ic_android_logo.png` | — | platform icons (`StartupGuideSheet.kt:1554,1562,1570`) |
| `ic_eye_transparent.xml` | vector | camera/gesture icon (`StartupGuideSheet.kt:683,801`) |
| `ic_volume_on.xml` / `ic_volume_off.xml` | vector | sound toggle (`StartupGuideSheet.kt:582`) |
| `ic_google_logo.png` | — | sign-in (`SettingsSheet.kt:515`) |
| `ic_header_settings.png` | — | header gear (`MainActivity.kt:1202`) |
| `app_logo*.png` (5 variants) | — | app icons |

### F. `fastlane/metadata/android/en-US/images/phoneScreenshots/` — 7 files (mapped by `tools/generate_play_graphics.py:571-579`)

| File | px | Card content |
|---|---|---|
| `1.png` | **1080×1920** | source `home.png` + `Share across your devices.` / `Private, direct transfers.` (`:572`) |
| `2.png` | **1080×1920** | source `setup_welcome.png` + `A calmer first run.` / `A guide that moves with you.` (`:573`) |
| `3.png` | **1920×1080** | `make_wide_cross_device_card()` — landscape `Aavija • Air Transfer` branding card (`:574`; pills `NO CLOUD`, `GRAB & RELEASE`, `TLS 1.3`, text `:511-515`) |
| `4.png` | **1080×1920** | source `setup_grab.png` + `Close fist to GRAB.` / `Open to RELEASE.` (`:575`) |
| `5.png` | **1080×1920** | source `setup_camera.png` + `Camera stays on-device.` / `Practice without recording.` (`:576`) |
| `6.png` | **1080×1920** | source `settings.png` + `Settings that fit your flow.` / `Privacy, camera, Wi-Fi.` (`:577`) |
| `7.png` | **1080×1920** | source `pairing_pin.png` (generated sample PIN) + `Same Wi-Fi. One PIN.` / `Pair devices in seconds.` (`:578`) |

Same 7 files exist in `gu/`, `de-DE`, `ja-JP`, `es-ES`, `hi-IN`, `fr-FR`, `en-GB`, `en-IN`.
**Bonus:** `fastlane/metadata/android/en-US/images/featureGraphic.png` **1024×500**,
`…/images/icon.png` **512×512**.

---

## 2. What's missing for the storyboard (and how to get it)

| Needed screen (storyboard beat) | Existing asset? | Capture instruction |
|---|---|---|
| 1. Android home / radar | ✅ `docs/play-store/source-screenshots/home.png` (1080×2400) | Use directly, or re-capture at 1080×2400 from a device on the home screen |
| 2. Discoverability card / LIVE badge | ❌ not in any safe asset | **Capture:** Android home, top card. No mock mode exists — needs a real device on Wi-Fi (or crop from `home.png` if the card is visible) |
| 3. Windows Devices & Pair + PIN banner | ⚠️ `store-shots/out/04-setup-guide.png` (1920×1080, setup/pairing shot) | Use `04-setup-guide.png`, or capture live: Windows app → nav `"Devices & Pair"` → `"Connect & Show PIN"` (PIN will be real but random; overlay a FAKE `482 913` if needed) |
| 4. Android PIN entry dialog | ⚠️ `docs/play-store/source-screenshots/pairing_pin.png` (generated sample, PIN `482915`) | Use directly — already a FAKE sample screen |
| 5. macOS menu-bar panel paired | ❌ **no macOS screenshot exists anywhere safe** | **Capture:** run `mac/Aavija`, click the `આવી જા` menu-bar item after pairing; panel is 240 pt wide (`ContentView.swift:313`) |
| 6. GRAB pose / HUD | ❌ | **Capture:** Android Gesture Mode pose badge (`MainActivity.kt:2050-2057`), macOS Notch Eye HUD (`GestureEyeHUD.swift`), or Windows floating HUD (`FloatingHudWindow.xaml`) |
| 7. RELEASE + 10-second window | ⚠️ Windows rules card is text in `MainWindow.xaml:730-760` | Capture Windows Gesture Eye view, or crop from `store-shots/out/01-studio.png` if visible |
| 8. Transfer orb (`આવતું છે`) | ❌ | **Capture:** any live transfer on Android/macOS/Windows — orb auto-shows while bytes move (`TransferAnimation.kt:55`, `TransferOrbView.swift:315`, `TransferOrbOverlay.xaml:1051`) |
| 9. Photo viewer springs open | ❌ | **Capture:** receive an image with `autoOpenReceivedPhotos` on (default `true`, `AavijaSettingsStore.kt:34`) |
| 10. End card / download | ✅ `web/logo-wide-header.png`, `web/share-1200x630.png`, `store-shots/out/box-art-1080x1080.png` | Use directly |

**Summary:** 4 of 10 beats have ready assets (1, 3, 4, 10). Beats 2, 5, 6, 7, 8, 9
need live capture — see §3 for how to run without/with hardware.

---

## 3. Demo / mock / test modes — repo-wide search results

### NOT FOUND (do not waste time looking)
- `BuildConfig.DEBUG` (0 hits), `adb`/`emulator`/`avdmanager` commands (0 hits),
  CLI flags `--simulate/--debug/--test/--fake/--mock/-Ddebug` (0 hits),
  `demo mode`/`DEMO_MODE`/`TEST_MODE`/`FakeDevice`/`MockDevice` (0 hits),
  Android `isDebug`/`debugMode` (0 hits).
- **No CLI flag, env var, or build-config switch fakes pairing on any platform.**
- macOS: no simulation/debug switch (only `allowLocationSimulation = "YES"` in
  `mac/Aavija.xcodeproj/xcshareddata/xcschemes/Aavija.xcscheme:53`, unrelated Xcode
  template setting). Only `#Preview { ContentView(...) }` at `ContentView.swift:374-376`
  (Xcode canvas only).

### FOUND — exact commands / flags / entry points

**1. Website gesture simulation (no device needed)** — `web/index.html`
- `:1763` `function runSimulation()`; button `:787` `onclick="runSimulation()"`,
  label `:788` `✨ હાથના ઇશારાનું સિમ્યુલેશન જુઓ` (EN `:1559` `Simulate Gesture Transfer`),
  status `:785` `Live Simulation: Local Wi-Fi (1922.168.1.0/24)` (EN `:1558`).
- Auto-runs once on scroll into view: `:2006-2011` (IntersectionObserver, threshold `.55`, `setTimeout … 900`).
- Steps: `:1778` `GRAB ✊ પકડ્યું`, `:1781` `જતું છે (Sending…)`, `:1799` `પૂર્ણ ✓ (Done)`,
  `:1801` `આવી જા (Ready)`; fake placeholder `:845-847` `[ Xcode — Active App Screenshot ]`.

**2. Demo video environment (this repo's `demo/`)** — `demo/README.md:14-18`
```
python3 demo/build_demo.py
python3 -m http.server 8080 --directory demo
open 'http://localhost:8080/?ui=1&lang=en#scene-1'
```
- Query flags `:25-35`: `#scene-1`…`#scene-7`, `?animate=true`, `?bg=transparent`,
  `?ui=1`, `?lang=en`, `?beat=N`; keys `1`–`7`, `R`, `T`, `U`.
- Recording `:69-77`: viewport **1920×1080**, **60 fps**, `?animate=true`, no `?ui=1`.
- `:84` `Never use anything from store-shots/raw/.`

**3. Windows — simulate gestures without a webcam** (strongest no-hardware affordance)
- `windows/AavijaWindows/MainWindow.xaml:753` label: `Quick Controls & Testing (even without a webcam)`
- `:755` `<Button Content="Simulate GRAB (Closed)" Click="SimGrab_Click" …>`; `:756`
  `<Button Content="Simulate RELEASE (Open)" Click="SimRelease_Click" …>`; `:757`
  `<Button Content="Copy Python Setup Command" …>`
- Handlers `MainWindow.xaml.cs:937-947` → `_gesture.TriggerManualGesture("GRAB")` /
  `("RELEASE")`; `:951` clipboard string `pip install mediapipe opencv-python`
- `Core/GestureController.cs:50-54` `public void TriggerManualGesture(string kind)` → `GestureDetected?.Invoke(kind)`
- CLI flags `App.xaml.cs:12-14`: `--tray` or `--minimized` → start hidden in tray.
- Test harness `windows/AavijaWindows.Tests/Program.cs:15+` (console unit tests).

**4. Android — setup guide without a real partner device**
- `StartupGuideSheet.kt:129` scene 5 `(real PIN pairing, or Pair later)`; `:527`
  `Pair later`; `:595` `Skip`; `:870` `Skip for now` → onboarding completes without pairing.
- Gesture **practice mode**: `GestureCameraController.setPracticeMode`
  (`StartupGuideSheet.kt:132-134`, `:295/:302`), state machine `GesturePractice.kt:22`,
  comment `:134` `No frame is saved, sent, or screenshotted while this screen is open.`
- Settings → `"Replay Intro"` (`SettingsSheet.kt:773-780`) reopens onboarding.
- Unit-test-only fakes: `PinPairing.kt:150` in-memory store (`/** … lets us simulate time passing. */`),
  `PinPairingTest.kt:20` fake clock — not runtime-reachable.

**5. Store-graphic generators (fake PIN screens, no device)**
- `tools/generate_play_graphics.py:531` `"""Create an in-app-style pairing panel with an explicitly fake PIN."""`
  (`SAMPLE PIN`, `482915`, `Example only — your PIN is unique every time.` `:562`)
- `tools/generate_current_play_screenshots.py:42-43` same idea.
- `store-shots/make_shots.py:4-5` `Put ordered captures in raw/ … python3 store-shots/make_shots.py`

### Practical recipe for the missing storyboard beats

| Beat | Recipe |
|---|---|
| 2 (LIVE badge) | Real Android on Wi-Fi → home screen. Or crop the top card from `home.png`. |
| 5 (macOS paired) | Build & run `mac/Aavija` (`xcodegen generate --spec project.yml && xcodebuild …`, `web/docs.html:119`), pair with an Android phone, click the `આવી જા` menu-bar item. |
| 6–7 (GRAB/RELEASE) | **Easiest:** Windows `Simulate GRAB (Closed)` / `Simulate RELEASE (Open)` buttons (`MainWindow.xaml:755-756`) — no webcam. Or Android practice scenes (`StartupGuideSheet.kt:436-461`). |
| 8 (transfer orb) | Any live transfer; or Windows orb overlay appears on send (`TransferOrbOverlay.xaml:1051`). |
| 9 (photo viewer) | Send an image to Android with `autoOpenReceivedPhotos` on (default). |

---

## 4. Safety rules for this task (recap)

1. **Never** open `store-shots/raw/**` or `store-shots/store-shots/**` (unredacted).
2. Only `store-shots/out/*` and `docs/play-store/source-screenshots/*` are safe.
3. Replace all real names/emails/IPs/device names/tokens/PINs with clearly-marked
   FAKE values (`Test Mac`, `Pixel 8`, `FAKE-Windows-PC`, PIN `482913`/`482915`).
4. If something doesn't exist → say **NOT FOUND** + closest alternative (done per file).
5. No production code changes; all output lives in `demo/research/`.
6. Ask before installing any dependency.

---

## 5. Claims NOT to make (consolidated — see `storyboard.md` for the full list)

1. ❌ latency superlatives (`sub-millisecond`, `zero latency`, `millisecond streaming`)
2. ❌ absolute `"No accounts"` → `"no account required"`
3. ❌ `"Zero cloud, zero accounts"` → `"no cloud, no account required"`
4. ❌ Windows gesture as finished → always **beta**
5. ❌ download counts as a quality signal
6. ❌ Mac ↔ Windows as working, or an Android relay
7. ❌ Play Store / Microsoft Store as available → always **coming soon**
8. ❌ Mac ↔ Mac sharing
9. ⚠️ `GeminiAssistant.kt:364` says `"transfers in milliseconds"` — never put on screen

---

## 6. The 8 best screens, in order (recommendation)

1. **Android home / radar** — `UnifiedDevicesCard` (`home.png` ready) — the promise.
2. **Windows Devices & Pair + PIN banner** — `MainWindow.xaml:539-678` (`04-setup-guide.png` ready) — trust, cross-platform.
3. **Android PIN entry** — `PinEntryPopup` (`pairing_pin.png` ready, FAKE PIN) — security.
4. **macOS menu-bar panel, paired** — `ContentView.swift:110-152` — the third platform.
5. **GRAB pose badge / HUD** — `MainActivity.kt:2050-2057` or `GestureEyeHUD.swift:45` — the magic moment.
6. **RELEASE + 10-second window** — `MainWindow.xaml:730-760` or `index.html:1583-1584` — the differentiator.
7. **Transfer orb `આવતું છે`** — `TransferAnimation.kt:55-288` — the payoff, bilingual.
8. **End card** — `web/logo-wide-header.png` + `Download Aavija Today.` + honest store status.

*(Storyboards 1–10 in `storyboard.md` include two extra beats — discovery and photo
viewer — if you want the full 20 s.)*
