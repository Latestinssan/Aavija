# Changelog

## [1.2.5] - 2026-12-17

### Added
- Translucent glassmorphic widgets on Android, macOS, and Windows.
- Recent file transfer history on all platforms with live file status (`Available`, `Deleted / Moved`, `Failed`, `Queued`).
- Configurable max file size limit (`50 MB`, `200 MB`, `500 MB`, `1 GB`, `Unlimited`) across Android, macOS, and Windows.

## [1.2.4] - 2026-12-17

### Added
- Native Share Sheet / Share Extension / Explorer context menu integration on Android, macOS, and Windows with a floating device-picker popup.
- Persistent offline outbox on Android, macOS, and Windows: files shared to an offline device queue automatically and send as soon as it reconnects.
- Cross-platform transfer notifications and sound effects for received, sent, queued, and failed files.
- Full customization settings on macOS and Windows matching Android (theme, gesture sensitivity, sound effects, transfer notifications, auto-discovery, auto-open images, screen capture toggle, and download folder).
- Direct macOS ↔ Windows discovery, TLS PIN pairing, and encrypted file transfer support.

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
- Hands-free gesture sharing: ✊ Fist to lock file, 🖐 Open palm to beam directly to paired devices.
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
