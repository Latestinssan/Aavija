<p align="center">
  <img src="logo-wide.png" width="420" alt="Aavija — આવી જા" />
</p>

<h1 align="center">આવી જા (Aavija)</h1>

<p align="center">
  <b>Send files between your devices with a hand gesture.</b><br />
  Grab a file in mid-air on one device and release it on another.<br />
  Android, macOS and Windows. No cloud, no account. Local Wi-Fi only, TLS 1.3 encrypted.
</p>

<p align="center">
  <a href="https://github.com/preert/Aavija/releases/latest"><img src="https://img.shields.io/github/v/release/preert/Aavija?color=22d3ee&label=release" alt="Latest release" /></a>
  <a href="https://github.com/preert/Aavija/actions/workflows/release.yml"><img src="https://img.shields.io/github/actions/workflow/status/preert/Aavija/release.yml?color=38bdf8&label=build" alt="Build status" /></a>
  <a href="https://github.com/preert/Aavija/releases/latest"><img src="https://img.shields.io/github/downloads/preert/Aavija/total?color=3b82f6&label=downloads" alt="Total downloads" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-22d3ee" alt="MIT license" /></a>
  <a href="#supported-platforms"><img src="https://img.shields.io/badge/platform-Android%20%7C%20macOS%20%7C%20Windows-38bdf8" alt="Platforms" /></a>
</p>

<p align="center">
  <a href="https://play.google.com/store/apps/details?id=com.aartiq.aavija"><img src="https://img.shields.io/badge/Google%20Play-Get%20it%20on-3DDC84?logo=googleplay&logoColor=white" alt="Get Aavija on Google Play" /></a>
  <a href="https://apps.microsoft.com/detail/9PHCR9F31J06"><img src="https://img.shields.io/badge/Microsoft%20Store-Get%20it%20from-0078D4?logo=microsoftstore&logoColor=white" alt="Get Aavija from Microsoft Store" /></a>
  <a href="https://github.com/preert/Aavija/releases/latest/download/Aavija-macOS.dmg"><img src="https://img.shields.io/badge/macOS-Download%20.dmg-22d3ee?logo=apple&logoColor=white" alt="Download Aavija for macOS" /></a>
  <a href="https://github.com/preert/Aavija/releases/latest/download/Aavija.apk"><img src="https://img.shields.io/badge/Android-Download%20.apk-34d399?logo=android&logoColor=white" alt="Download Aavija APK" /></a>
</p>

<p align="center">
  <a href="https://youtu.be/MzRZ1XpqWqM">Trailer</a>
  &nbsp;|&nbsp; <a href="https://aavija.ponsrischool.in">Website</a>
  &nbsp;|&nbsp; <a href="https://aavija.ponsrischool.in/docs">Documentation</a>
  &nbsp;|&nbsp; <a href="CHANGELOG.md">Changelog</a>
  &nbsp;|&nbsp; <a href="PRIVACY.md">Privacy</a>
</p>

---

## Contents

1. [Overview](#overview)
2. [Install](#install)
3. [Supported platforms](#supported-platforms)
4. [Getting started](#getting-started)
5. [Features](#features)
6. [Screenshots](#screenshots)
7. [Project structure](#project-structure)
8. [Building from source](#building-from-source)
9. [Credits and license](#credits-and-license)

---

## Overview

Aavija lets you move files, photos and screenshots between nearby devices without a cloud service or an account. You close your fist in front of one device's camera to pick something up, then open your palm in front of another device to drop it. The transfer goes directly over your local Wi-Fi network and never touches a server.

---

## Install

### macOS

Run the installer from a terminal:

```bash
curl -fsSL https://aavija.ponsrischool.in/install.sh | sh
```

The script runs in five steps:

| Step | What happens |
| :--- | :--- |
| 1 | Checks GitHub Releases for the latest version of Aavija. |
| 2 | Downloads `Aavija-macOS.dmg` and shows download progress. |
| 3 | Verifies the disk image with `hdiutil verify`. |
| 4 | Copies `Aavija.app` to `/Applications` (it asks for your password if needed) and clears the Gatekeeper quarantine flag. |
| 5 | Checks the download's SHA-256 against the published checksum, then launches the app. |

To install manually, download [`Aavija-macOS.dmg`](https://github.com/preert/Aavija/releases/latest/download/Aavija-macOS.dmg) or [`Aavija-macOS.app.zip`](https://github.com/preert/Aavija/releases/latest/download/Aavija-macOS.app.zip), open the DMG and drag **Aavija.app** into **Applications**.

Requires macOS 14.0 (Sonoma) or later, on Apple Silicon or Intel.

### Android

<p>
  <a href="https://play.google.com/store/apps/details?id=com.aartiq.aavija"><img src="https://img.shields.io/badge/Google%20Play-Get%20it%20on-3DDC84?logo=googleplay&logoColor=white&style=for-the-badge" alt="Get Aavija on Google Play" /></a>
</p>

To sideload instead, download [`Aavija.apk`](https://github.com/preert/Aavija/releases/latest/download/Aavija.apk). Requires Android 8.0 (API 26) or later.

### Windows

<p>
  <a href="https://apps.microsoft.com/detail/9PHCR9F31J06"><img src="https://img.shields.io/badge/Microsoft%20Store-Get%20it%20from-0078D4?logo=microsoftstore&logoColor=white&style=for-the-badge" alt="Get Aavija from Microsoft Store" /></a>
</p>

For a manual install, download [`Aavija-windows.msix`](https://github.com/preert/Aavija/releases/latest/download/Aavija-windows.msix) or [`Aavija.exe`](https://github.com/preert/Aavija/releases/latest/download/Aavija.exe). Requires Windows 10 version 2004 (build 19041) or later.

If this is your first time on Windows, see [`windows/SETUP_WINDOWS.md`](windows/SETUP_WINDOWS.md) for notes on shortcuts, the system tray and firewall settings.

---

## Supported platforms

Transfers work between the following pairs of devices:

| From / To | Android | macOS | Windows |
| :--- | :---: | :---: | :---: |
| **Android** | Yes | Yes | Yes |
| **macOS** | Yes | n/a | Not yet |
| **Windows** | Yes | Not yet | n/a |

All transfers happen directly over your local Wi-Fi network.

---

## Getting started

1. **Install** Aavija on two devices connected to the same Wi-Fi network. See [Install](#install).
2. **Pair the devices.** Open Aavija on both, select the other device and enter the 6-digit PIN once. After that, the devices remember each other.
3. **Grab.** Close your fist in front of one device's camera to pick up a file, photo or one-shot screenshot.
4. **Release.** Within 10 seconds, open your palm in front of the other device. The file arrives over Wi-Fi within a few seconds.

There is nothing to sign up for. Google Sign-In is optional and only adds your name and photo to the pairing screen.

---

## Features

### Hand gestures

- **Grab:** closing your fist in front of a device's camera holds a file or screenshot.
- **Release:** opening your palm on another device within 10 seconds receives and saves it.
- Hand tracking runs on the device, using Apple Vision on macOS and Google MediaPipe on Android and Windows, sampling at 10 frames per second. The camera is only on while Gesture mode is active, and no frames are recorded or transmitted.

### Screen and active-app sharing (macOS)

- **Entire screen:** captures your full desktop display.
- **Active app:** captures only the frontmost window at Retina resolution, using ScreenCaptureKit.

### Full-screen photo viewer

- Received photos open edge to edge, with no borders or card framing.
- Pinch to zoom (1x to 5x) and pan, double-tap to zoom or reset, and swipe down to dismiss.
- On-screen actions: "આવતું છે", "Open in Photos" and "Done".

### Windows client (beta)

- Native WPF app with PIN pairing, file push and pull, and screenshot capture.
- Gesture detection currently uses a Python MediaPipe sidecar. A native C++ MediaPipe DLL is in progress.

### Blackout screen mode (Android)

- Turns the screen fully black and hides the status and navigation bars.
- The gesture camera keeps tracking your hands in the background while the screen stays dark.

### Security

- 6-digit challenge-response PIN authentication.
- TLS 1.3 with self-signed certificates and SHA-256 fingerprint pinning.
- Path traversal protection: files are only written inside `Downloads/Aavija` or `GestureShare`.
- A 200 MB limit on each transfer.

### Optional Google Sign-In

- Every feature works without an account. Signing in only adds your name and photo to the pairing screen.

### Audio and visual feedback

- A shutter sound and chime play on capture.
- On MacBooks, a HUD near the notch closes on Grab and opens on Release.
- A transfer indicator shows Gujarati status text: "જતું છે" (sending) on Mac and "આવતું છે" (receiving) on Android.

---

## Screenshots

| Studio: drop files anywhere | Pair once with a 6-digit PIN |
| :---: | :---: |
| ![Aavija Studio](store-shots/out/01-studio.png) | ![Aavija Setup Guide](store-shots/out/04-setup-guide.png) |

---

## Project structure

```text
Aavija/
├── android/                 # Android app (Kotlin, Jetpack Compose)
│   ├── app/src/main/java/com/aartiq/aavija/
│   │   ├── MainActivity.kt        # UI, themes, blackout mode
│   │   ├── PhotoViewer.kt         # Edge-to-edge pinch-to-zoom viewer
│   │   ├── GestureCamera.kt       # MediaPipe HandLandmarker and CameraX
│   │   ├── BonjourAdvertiser.kt   # Local NsdManager server and TLS socket
│   │   ├── PeerDiscovery.kt       # mDNS discovery of Mac and Windows peers
│   │   ├── PeerConnector.kt       # TLS client for outgoing transfers
│   │   ├── FileTransfer.kt        # File and screenshot framing (200 MB cap)
│   │   ├── PairingCrypto.kt       # 6-digit PIN challenge-response
│   │   └── AavijaAuthManager.kt   # Optional Google Sign-In
│   └── app/build.gradle.kts
├── mac/                     # macOS app (Swift, SwiftUI)
│   ├── Aavija/
│   │   ├── AavijaApp.swift        # Menu-bar entry point and lifecycle
│   │   ├── ContentView.swift      # Menu-bar popover and controls
│   │   ├── GestureEyeHUD.swift    # Notch HUD overlay
│   │   ├── MacScreenshot.swift    # ScreenCaptureKit (screen and active app)
│   │   ├── HandCamera.swift       # AVFoundation and Apple Vision tracking
│   │   ├── GestureMatcher.swift   # Grab/Release match window
│   │   ├── Browser.swift          # mDNS browser for phone services
│   │   ├── Connector.swift        # TLS client and pairing state machine
│   │   └── FileReceiver.swift     # Inbound file handling
│   └── project.yml                # XcodeGen specification
├── windows/                 # Windows app (WPF, C#)
│   ├── AavijaWindows/
│   │   ├── MainWindow.xaml        # UI, device pairing, drag and drop
│   │   └── Core/                  # DesktopListener, PhoneDiscovery,
│   │                              # GestureController, PairingCrypto, TLS
│   ├── mediapipe_sidecar/         # Python hand-tracking sidecar (beta)
│   ├── native_hand_tracker/       # Native C++ MediaPipe tracker (in progress)
│   ├── AavijaWindows.Tests/       # Unit tests
│   └── publish/                   # win-x64 and win-arm64 publish output
├── web/                     # Website (HTML5, Tailwind CSS, Vercel)
│   ├── index.html                 # Landing page (Gujarati and English)
│   ├── install.sh                 # macOS one-line installer
│   ├── privacy.html               # Privacy policy
│   ├── account-deletion.html      # Account deletion request page
│   ├── docs.html                  # Protocol and security docs
│   ├── llms.txt                   # LLM-oriented site summary
│   └── vercel.json                # Vercel deployment configuration
├── fastlane/                # Google Play metadata (9 locales)
├── docs/                    # Play Store release guides, protocol docs
├── tools/                   # Play publishing and screenshot scripts
└── .github/workflows/       # CI: build and GitHub release (with SHA-256 sums)
```

---

## Building from source

### Android

```bash
cd android
./gradlew assembleDebug
# Output: android/app/build/outputs/apk/debug/app-debug.apk
```

### macOS

```bash
brew install xcodegen
cd mac
xcodegen generate --spec project.yml
xcodebuild -project Aavija.xcodeproj -scheme Aavija -configuration Debug build
```

During development you can also use the installer script:

```bash
curl -fsSL https://aavija.ponsrischool.in/install.sh | sh
```

### Windows

```powershell
cd windows\AavijaWindows
dotnet publish -c Release -r win-x64 --self-contained true -p:EnableWindowsTargeting=true -o ..\publish\win-x64
```

See [`windows/SETUP_WINDOWS.md`](windows/SETUP_WINDOWS.md) for installation, shortcut, tray and firewall notes.

---

## Credits and license

Developed and maintained by Preet Patel ([@preert](https://github.com/preert)). Made in India.

- Repository: [preert/Aavija](https://github.com/preert/Aavija)
- Website: [aavija.ponsrischool.in](https://aavija.ponsrischool.in)

Released under the [MIT License](LICENSE).
