# Changelog

## [1.3.0] - 2026-12-21

### Added
- Native iOS app (SwiftUI) with an interactive setup guide, real camera GRAB/RELEASE practice, peer discovery for Android/macOS/Windows, PIN pairing, secure TLS file sending and an AltStore source.
- iOS file receiving from Android and Windows, using a per-install PKCS#12 TLS identity (certificate + shrouded key + MAC) imported with `SecPKCS12Import`.
- iOS Firebase backend: Email/Password authentication and a Firestore profile document, with owner-only security rules.
- Optional usage analytics on Android, macOS, Windows and iOS: app opens (once per process), foreground-only session length, and transfer started/success/failed/cancelled events with coarse size, duration, file-category and platform buckets. No file names, contents, paths, contacts, account data or location are collected.
- An in-app "Usage Analytics" toggle in Settings on every platform, and consent-first collection (off until the saved setting is applied).
- Offline analytics queues: Firebase's local queue on Android, a bounded retry queue on macOS/Windows that removes events only after a successful upload.
- Optional "Sign in with Google" step before pairing in the setup guides. Desktop sign-in uses the system browser and Firebase Auth REST; skipping it never blocks pairing or local transfers.
- Expanded public stats: per-platform downloads, app opens, screen time and files shared by platform, shown when the downloads card is clicked.

### Changed
- Privacy policy, README and analytics documentation now state exactly what is collected and why, with instructions to opt out.
- Download totals now use an explicitly approximate baseline for installs that predate analytics.
- Version bumped to 1.3.0 across Android, macOS and Windows.

## [1.2.9] - 2026-12-20

### Added
- Windows Settings now includes a WinGet update check and install action for the Microsoft Store edition of Aavija.
- Open Microsoft Store directly from Settings as a fallback.
- Added a Windows workflow to produce the x64 MSIX package for Store submission.

### Changed
- Bumped the Windows package and application version to 1.2.9.
- Preserved the existing Microsoft Store package identity.


## [1.2.8] - 2026-12-20

### Fixed
- Android compatibility with 16 KB memory page sizes on Android 15+ devices, required for new Google Play production updates.
- Updated CameraX to 1.4.2 and MediaPipe Tasks Vision to 0.10.29 so bundled native libraries use 16 KB ELF alignment.
- Windows Store/MSIX taskbar icon now uses transparent unplated assets for Windows 10 and Windows 11 (light theme), instead of an opaque white square.
- Windows package identity version now matches the app version (`1.2.8.0`).

## [1.2.7] - 2026-12-20

### Fixed
- Android sharing from other apps now requires an existing paired device; it no longer sends directly without pairing and shows clear “Pair a device first” guidance.
- macOS share menu no longer registers a duplicate Services “Send with Aavija” entry.
- macOS share popup now clamps to the visible screen/active space and shows clearer pairing guidance.

### Changed
- Bumped Android to `1.2.7 (14)`, macOS to `1.2.7 (7)`, and Windows to `1.2.7`.
- Google Play production release notes added in all supported locales.

## [1.2.6] - 2026-12-19

### Added
- Firebase Analytics in the Android app so install (`first_open`) events can be reported to the combined download statistics.

## [1.2.5] - 2026-12-17

### Added
- **Translucent Desktop & Home-Screen Widgets**: Added glassmorphic home-screen widgets on Android (`AavijaRecentWidgetProvider`) and translucent floating desktop widgets on macOS (`NSVisualEffectView`) and Windows (WPF layered glass) with drag-and-drop quick sharing and live peer status.
- **Recent File Transfer History**: Added persistent transfer history across Android, macOS, and Windows showing direction, peer name, timestamp, and live file availability (`Available`, `Deleted / Moved`, `Failed`, or `Queued`).
- **Configurable File Size Limit**: Added a user-configurable maximum file size setting (`50 MB`, `200 MB`, `500 MB`, `1 GB`, or `Unlimited`) enforced across sends, receives, and offline queuing on all three platforms.

### Changed
- **Unified Customization Settings**: Expanded macOS and Windows Settings to match Android's controls (theme, gesture sensitivity, sound effects, transfer notifications, Wi-Fi auto-discovery, auto-open received images, screen capture toggle, and download folder).

## [1.2.4] - 2026-12-17

### Added
- **Native OS Share Integration**: Added Android Share Sheet (`ACTION_SEND` / `ACTION_SEND_MULTIPLE`), macOS Share Extension (`AavijaShareExtension`), and Windows File Explorer context menu (`Send with Aavija`) with a floating device-picker popup.
- **Offline Auto-Send Outbox**: Files shared to an offline device are copied to a persistent outbox and transmitted automatically as soon as the target device reconnects on local Wi-Fi.
- **Transfer Notifications & Audio Feedback**: Added system notifications and synchronized sound cues for received, sent, queued, and failed transfers across Android, macOS, and Windows.
- **macOS and Windows Direct Pairing & Sharing**: Added TLS listener (`MacListener`) and mDNS service discovery (`_aavija-mac._tcp` and `_aavija-win._tcp`) enabling direct macOS-to-Windows and Windows-to-macOS pairing and encrypted transfers.

## [1.2.3] - 2026-12-12

### Added
- Cinematic first-launch setup guide with on-device gesture practice.
- Animated arrival when a received image opens.

### Changed
- Refreshed setup guide with smoother gesture practice, polished Settings, and clearer Wi-Fi pairing.
- Improved GRAB/RELEASE gesture feedback, camera permission handling, and reduced-motion support.
- Setup guidance and visual polish across Android, macOS, and Windows.

### Fixed
- Android build: restored `HandGesture.configure` and `AavijaAuthManager.deleteAccount`.

## [1.2.2] - 2026-12-11

### Added
- **Play App Bundle CI & Store Localization**: Added automated `.aab` build output in CI and refreshed Google Play store listings across 9 locales.
- **Privacy Policy & SEO**: Rewrote privacy policy and improved landing page SEO and discoverability.

### Fixed
- **Android Build**: Added `HandGesture.configure` and `AavijaAuthManager.deleteAccount` fixes ahead of the 1.2.3 onboarding release.

## [1.2.1] - 2026-12-10

### Added
- macOS (`.dmg`, `.app.zip`) and Windows (`.msix`, `.exe`) binaries attached to the GitHub release.
- Official trailer embedded on the landing page.

### Changed
- README revised with logo, trailer and download links.
- Landing page shows the live release version and download counter.

## [1.2.0] - 2026-11-08

### Added
- Unified mid-air camera gesture mode with photo & file beam selector.
- Hands-free gesture sharing: Fist (GRAB) to lock file, Open palm (RELEASE) to beam directly to paired devices.
- Background & minimized reception: automatic high-priority wake with Gujarati "આવતું છે" (Aavtu Chhe) living quantum orb animation unfolding into received media viewer.
- Google Sign-In with Firebase Authentication integration and verified identity badge.
- Permanent release signing configuration and automated CI release workflow.
- Dynamic app version synchronization across Settings and About views.

### Changed
- Bumped unified version to 1.2.0 across Android, macOS, and Windows.
- Minimal home header with official settings icon.

## [1.1.0] - 2026-11-07

### Added
- Android foreground service for background gesture scanning.
- Android screenshot capture on GRAB and share on RELEASE.
- Native splash screen with system-aware light/dark theme.
- English and Gujarati localization.
- Black screen mode home-screen widget shortcut.
- Windows native WPF client (pairing, file sharing, screenshots).
- Windows listener mode for desktop-to-desktop and phone-to-Windows sharing.
- Native C++ MediaPipe hand-tracker scaffold and P/Invoke wrapper.
- GitHub Actions CI builds for Android, macOS, Windows (.exe and .msix).
- Updated landing page with Windows support.

### Changed
- Simplified in-app wording and startup guidance.
- Unified app version to 1.0.0 across Android, macOS, and Windows.

### Known limitations
- Windows gesture tracking uses a Python/MediaPipe sidecar; native DLL integration is in progress.
- macOS cannot run as a listener; Mac↔Mac direct sharing is not supported.
