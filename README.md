<p align="center">
  <img src="logo-wide.png" width="420" alt="Aavija — આવી જા" />
</p>

<h1 align="center">આવી જા (Aavija)</h1>

<p align="center">
  <b>AirDrop for everyone</b> — grab a file in mid-air, release it on another device.<br />
  Android · macOS · Windows &nbsp;•&nbsp; No cloud, no account &nbsp;•&nbsp; Local Wi-Fi only &nbsp;•&nbsp; TLS 1.3 encrypted
</p>

<p align="center">
  <a href="https://github.com/preert/Aavija/releases/latest"><img src="https://img.shields.io/github/v/release/preert/Aavija?color=22d3ee&label=release" alt="Latest release" /></a>
  <a href="https://github.com/preert/Aavija/actions/workflows/release.yml"><img src="https://img.shields.io/github/actions/workflows/preert/Aavija/release.yml?color=38bdf8&label=build" alt="Build status" /></a>
  <a href="https://github.com/preert/Aavija/releases/latest"><img src="https://img.shields.io/github/downloads/preert/Aavija/total?color=3b82f6&label=downloads" alt="Total downloads" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-22d3ee" alt="MIT license" /></a>
  <a href="#-supported-platforms"><img src="https://img.shields.io/badge/platform-Android%20%7C%20macOS%20%7C%20Windows-38bdf8" alt="Platforms" /></a>
</p>

<p align="center">
  <a href="https://play.google.com/store/apps/details?id=com.aartiq.aavija"><img src="https://img.shields.io/badge/Google%20Play-Get%20it%20on-3DDC84?logo=googleplay&logoColor=white" alt="Get Aavija on Google Play" /></a>
  <a href="https://apps.microsoft.com/detail/9PHCR9F31J06"><img src="https://img.shields.io/badge/Microsoft%20Store-Get%20it%20from-0078D4?logo=microsoftstore&logoColor=white" alt="Get Aavija from Microsoft Store" /></a>
  <a href="https://github.com/preert/Aavija/releases/latest/download/Aavija-macOS.dmg"><img src="https://img.shields.io/badge/macOS-Download%20.dmg-22d3ee?logo=apple&logoColor=white" alt="Download Aavija for macOS" /></a>
  <a href="https://github.com/preert/Aavija/releases/latest/download/Aavija.apk"><img src="https://img.shields.io/badge/Android-Download%20.apk-34d399?logo=android&logoColor=white" alt="Download Aavija APK" /></a>
</p>

<p align="center">
  <a href="https://youtu.be/MzRZ1XpqWqM">▶ <b>Watch the official trailer</b></a>
  &nbsp;•&nbsp; <a href="https://aavija.ponsrischool.in">🌐 Website</a>
  &nbsp;•&nbsp; <a href="https://aavija.ponsrischool.in/docs">📖 Docs</a>
  &nbsp;•&nbsp; <a href="PRIVACY.md">🔒 Privacy</a>
</p>

[![Watch Aavija Official Trailer](https://github.com/user-attachments/assets/390487fc-335b-4fd6-9ea3-96696d007185)](https://youtu.be/MzRZ1XpqWqM)

---

## 📑 Contents

1. [📦 Install](#-install)
2. [🤝 Supported platforms](#-supported-platforms)
3. [🚀 Getting started](#-getting-started)
4. [✨ Features](#-features)
5. [🖼 Showcase](#-showcase)
6. [📐 Architecture](#-architecture)
7. [🛠 Building from source](#-building-from-source)
8. [👏 Credits](#-credits)

---

## 📦 Install

### 🍎 macOS — one-liner

```bash
curl -fsSL https://aavija.ponsrischool.in/install.sh | sh
```

The installer prints a gradient banner, then walks you through **5 steps**:

| Step | What it does |
| :--- | :--- |
| **1** | Checks GitHub Releases for the latest `Aavija` version |
| **2** | Downloads `Aavija-macOS.dmg` with a live progress bar |
| **3** | Verifies the Apple disk image integrity (`hdiutil verify`) |
| **4** | Installs `Aavija.app` → `/Applications` (asks for your password if needed) and clears the Gatekeeper quarantine flag |
| **5** | **Verifies the SHA-256** of the download against the published checksum, then launches the app |

> Prefer to do it by hand? Download [`Aavija-macOS.dmg`](https://github.com/preert/Aavija/releases/latest/download/Aavija-macOS.dmg) or [`Aavija-macOS.app.zip`](https://github.com/preert/Aavija/releases/latest/download/Aavija-macOS.app.zip), open the DMG and drag **Aavija.app** into **Applications**.
>
> **Requirements:** macOS 14.0 Sonoma or later · Apple Silicon or Intel

### 🤖 Android

<p>
  <a href="https://play.google.com/store/apps/details?id=com.aartiq.aavija"><img src="https://img.shields.io/badge/Google%20Play-Get%20it%20on-3DDC84?logo=googleplay&logoColor=white&style=for-the-badge" alt="Get Aavija on Google Play" /></a>
</p>

Sideloading instead? Grab [`Aavija.apk`](https://github.com/preert/Aavija/releases/latest/download/Aavija.apk) directly — **Android 8.0 (API 26) or later**.

### 🪟 Windows

<p>
  <a href="https://apps.microsoft.com/detail/9PHCR9F31J06"><img src="https://img.shields.io/badge/Microsoft%20Store-Get%20it%20from-0078D4?logo=microsoftstore&logoColor=white&style=for-the-badge" alt="Get Aavija from Microsoft Store" /></a>
</p>

Manual install: [`Aavija-windows.msix`](https://github.com/preert/Aavija/releases/latest/download/Aavija-windows.msix) or [`Aavija.exe`](https://github.com/preert/Aavija/releases/latest/download/Aavija.exe) — **Windows 10 version 2004 (build 19041) or later**. First time on Windows? See [`windows/SETUP_WINDOWS.md`](windows/SETUP_WINDOWS.md) for shortcuts, tray and firewall notes.

---

## 🤝 Supported platforms

| | Android | macOS | Windows |
| :--- | :---: | :---: | :---: |
| **Android** | ✅ | ✅ | ✅ |
| **macOS** | ✅ | — | ⏳ not yet |
| **Windows** | ✅ | ⏳ not yet | — |

Everything happens directly over your local Wi-Fi network — files never touch a server.

---

## 🚀 Getting started

1. **Install** Aavija on two devices connected to the same Wi-Fi network (see [Install](#-install) above).
2. **Pair** — open Aavija on both devices, pick the other device, and enter the 6-digit PIN once. Devices remember each other after that.
3. **GRAB** — close your fist in front of one device's camera to hold a file, photo, or one-shot screenshot.
4. **RELEASE** — open your palm on the other device within 10 seconds. The file lands over local Wi-Fi in seconds.

No account, no cloud, nothing to create. Google Sign-In is optional and only adds your name/photo to the pairing UI.

---

## ✨ Features

### ✋ Mid-Air Hand Gestures

- **GRAB**: close your fist in front of one device's camera to hold a file or screenshot.
- **RELEASE**: open your palm on the other device within 10 seconds to catch and save it.
- On-device computer vision (Apple Vision on macOS, Google MediaPipe on Android & Windows) sampling at 10 fps. The camera runs only while Gesture mode is active — no frames are ever recorded or transmitted.

### 🖥 Screen & Active App Sharing *(macOS)*

- **Entire Screen**: capture your full desktop display.
- **Active App**: isolate and capture only the frontmost window at Retina resolution with ScreenCaptureKit.

### 🖼 Edge-to-Edge Fluid Photo Viewer

- Receives photos and unfolds them full-screen — no borders, no card halos.
- Multi-touch **pinch to zoom (1×–5×)** and pan · **double-tap** to zoom/reset · swipe down to dismiss.
- Floating actions: *"આવતું છે"*, *"Open in Photos"* and *"Done"*.

### 🪟 Windows Native Client *(beta)*

- Native WPF app with PIN pairing, file push/pull and screenshot capture.
- Gesture detection via MediaPipe sidecar (native C++ MediaPipe DLL in progress).

### 🌑 Magic Blackout Screen Mode

- Blacks out the Android screen and hides the status/navigation bars completely.
- The background gesture camera keeps tracking hands while the screen stays pitch black.

### 🔒 Zero-Trust Local Security

- 6-digit challenge-response PIN authentication.
- TLS 1.3 self-signed certificates with SHA-256 fingerprint pinning.
- Path traversal protection (writes strictly inside `Downloads/Aavija` / `GestureShare`).
- 200 MB maximum transfer limit per payload.

### 👤 Optional Google Sign-In

- Every feature works with no account. Sign-in only adds your name/photo to the pairing UI.

### 🔊 Audio & Visual Feedback

- Shutter + chime sound on capture.
- Notch Eye HUD near the MacBook notch — closes on GRAB, opens on RELEASE.
- Glowing transfer orb with Gujarati status text (*"જતું છે"* on Mac, *"આવતું છે"* on Android).

---

## 🖼 Showcase

| Studio — drop files anywhere | Pair once with a 6-digit PIN |
| :---: | :---: |
| ![Aavija Studio](store-shots/out/01-studio.png) | ![Aavija Setup Guide](store-shots/out/04-setup-guide.png) |

---

## 📐 Architecture

```text
Aavija/
├── android/                 # Native Android App (Kotlin + Jetpack Compose)
│   ├── app/src/main/java/com/aartiq/aavija/
│   │   ├── MainActivity.kt        # UI, Themes, Magic Blackout Mode
│   │   ├── PhotoViewer.kt         # Edge-to-edge pinch-to-zoom viewer
│   │   ├── GestureCamera.kt       # MediaPipe HandLandmarker & CameraX
│   │   ├── BonjourAdvertiser.kt   # Local NsdManager server & TLS socket
│   │   ├── PeerDiscovery.kt       # mDNS discovery of Mac/Windows peers
│   │   ├── PeerConnector.kt       # TLS client for outgoing transfers
│   │   ├── FileTransfer.kt        # File/screenshot framing (200 MB cap)
│   │   ├── PairingCrypto.kt       # 6-digit PIN challenge-response
│   │   └── AavijaAuthManager.kt   # Optional Google Sign-In
│   └── app/build.gradle.kts
├── mac/                     # Native macOS App (Swift + SwiftUI)
│   ├── Aavija/
│   │   ├── AavijaApp.swift        # Menu-bar entry point & lifecycle
│   │   ├── ContentView.swift      # Menu-bar popover & controls
│   │   ├── GestureEyeHUD.swift    # Notch Eye HUD overlay
│   │   ├── MacScreenshot.swift    # ScreenCaptureKit (Screen & Active App)
│   │   ├── HandCamera.swift       # AVFoundation + Apple Vision tracking
│   │   ├── GestureMatcher.swift   # GRAB/RELEASE match window
│   │   ├── Browser.swift          # mDNS browser for phone services
│   │   ├── Connector.swift        # TLS client & pairing state machine
│   │   └── FileReceiver.swift     # Inbound file handling
│   └── project.yml                # XcodeGen specification
├── windows/                 # Native Windows App (WPF / C#)
│   ├── AavijaWindows/
│   │   ├── MainWindow.xaml        # UI, Devices & Pair, drag & drop
│   │   └── Core/                  # DesktopListener, PhoneDiscovery,
│   │                              # GestureController, PairingCrypto, TLS
│   ├── mediapipe_sidecar/         # Python hand-tracking sidecar (beta)
│   ├── native_hand_tracker/       # Native C++ MediaPipe tracker (WIP)
│   ├── AavijaWindows.Tests/       # Unit tests
│   └── publish/                   # win-x64 / win-arm64 publish output
├── web/                     # Official Website (HTML5, Tailwind CSS, Vercel)
│   ├── index.html                 # Animated landing page (Gujarati + English)
│   ├── install.sh                 # macOS one-line installer (see Install)
│   ├── privacy.html               # Privacy policy
│   ├── account-deletion.html      # Account deletion request page
│   ├── docs.html                  # Protocol & security docs
│   ├── llms.txt                   # LLM-oriented site summary
│   └── vercel.json                # Vercel deployment configuration
├── fastlane/                # Google Play metadata (9 locales)
├── docs/                    # Play Store release guides, protocol docs
├── tools/                   # Play publishing & screenshot scripts
└── .github/workflows/       # CI: build + GitHub release (+ SHA-256 sums)
```

---

## 🛠 Building from source

### Android (APK)

```bash
cd android
./gradlew assembleDebug
# APK generated at android/app/build/outputs/apk/debug/app-debug.apk
```

### macOS (.app & .dmg)

```bash
brew install xcodegen
cd mac
xcodegen generate --spec project.yml
xcodebuild -project Aavija.xcodeproj -scheme Aavija -configuration Debug build
```

Or use the one-liner installer during development:

```bash
curl -fsSL https://aavija.ponsrischool.in/install.sh | sh
```

### Windows (.exe / .msix)

```powershell
cd windows\AavijaWindows
dotnet publish -c Release -r win-x64 --self-contained true -p:EnableWindowsTargeting=true -o ..\publish\win-x64
```

See [`windows/SETUP_WINDOWS.md`](windows/SETUP_WINDOWS.md) for install, shortcuts, tray and firewall notes.

---

## 👏 Credits

Developed and maintained by **Preet Patel ([@preert](https://github.com/preert))**.

- GitHub: [preert/Aavija](https://github.com/preert/Aavija)
- Website: [aavija.ponsrischool.in](https://aavija.ponsrischool.in)
- Built with ❤️ in India

Licensed under the [MIT License](LICENSE).
