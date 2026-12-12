# આવી જા (Aavija) — AirDrop for everyone

> **Grab a file in mid-air, release it on another device**  
> Android, Windows and Mac • No cloud, no account required • Just a hand gesture  
> Local Wi-Fi only • TLS 1.3 encrypted • 100% native (Windows gesture beta uses a MediaPipe sidecar)

![Watch Aavija Official Trailer](https://github.com/user-attachments/assets/390487fc-335b-4fd6-9ea3-96696d007185)

**[Watch the Official Trailer on YouTube](https://youtu.be/MzRZ1XpqWqM)**

---

## 📦 Downloads (v1.2.3)

| Platform | Format | Download Link | Requirements |
| :--- | :--- | :--- | :--- |
| **Android** | `.apk` | [Download Aavija.apk](https://github.com/preert/Aavija/releases/latest/download/Aavija.apk) | Android 8.0 (API 26) or later |
| **macOS** (Apple Silicon / Intel) | `.dmg` | [Download Aavija-macOS.dmg](https://github.com/preert/Aavija/releases/latest/download/Aavija-macOS.dmg) | macOS 14.0 Sonoma or later |
| **macOS** (Archive) | `.app.zip` | [Download Aavija-macOS.app.zip](https://github.com/preert/Aavija/releases/latest/download/Aavija-macOS.app.zip) | macOS 14.0 Sonoma or later |
| **Windows** | `.msix` / `.exe` | [Download .msix](https://github.com/preert/Aavija/releases/latest/download/Aavija-windows.msix) · [Download .exe](https://github.com/preert/Aavija/releases/latest/download/Aavija.exe) | Windows 10 version 2004 (build 19041) or later |
| **Google Play** | — | Coming soon (closed testing) | — |
| **Microsoft Store** | — | Coming soon | — |

## 🤝 Support matrix

| | Android | macOS | Windows |
| :--- | :---: | :---: | :---: |
| **Android** | ✅ | ✅ | ✅ |
| **macOS** | ✅ | — | ⏳ not yet |
| **Windows** | ✅ | ⏳ not yet | — |

Everything happens directly over your local Wi-Fi network — files never touch a server.

---

## 🚀 Getting started

1. **Install** Aavija on two devices connected to the same Wi-Fi network (see the download table above).
2. **Pair** — open Aavija on both devices, pick the other device, and enter the 6-digit PIN once. Devices remember each other after that.
3. **GRAB** — close your fist in front of one device's camera to hold a file, photo, or one-shot screenshot.
4. **RELEASE** — open your palm on the other device within 10 seconds. The file lands over local Wi-Fi in seconds.

No account, no cloud, nothing to create. Google Sign-In is optional and only adds your name/photo to the pairing UI.
First time on Windows? See [`windows/SETUP_WINDOWS.md`](windows/SETUP_WINDOWS.md) for shortcuts, tray and firewall notes.

---

## ✨ Features

- **Mid-Air Hand Gestures**:
  - **GRAB**: Close your fist in front of one device's camera to hold a file or screenshot.
  - **RELEASE**: Open your palm on the other device within 10 seconds to catch and save it.
  - On-device computer vision (Apple Vision framework on macOS; Google MediaPipe on Android and Windows) sampling at 10 fps. Camera runs only while Gesture mode is active. No frames are ever recorded or transmitted.
- **Screen & Active App Sharing** (macOS):
  - **Entire Screen**: Capture your full desktop display.
  - **Active App**: Isolate and capture only the frontmost active window with Retina resolution using ScreenCaptureKit.
- **Edge-to-Edge Fluid Photo Viewer**:
  - Receives photos and unfolds them in full-screen mode without borders or card halos.
  - Interactive multi-touch **Pinch to Zoom (1x to 5x)** and pan.
  - **Double-tap** to zoom/reset.
  - Swipe down to dismiss.
  - Floating actions: *"આવતું છે"*, *"Open in Photos"*, and *"Done"*.
- **Windows Native Client (beta)**:
  - Native WPF app with PIN pairing, file push/pull, and screenshot capture.
  - Gesture detection via MediaPipe sidecar (native C++ MediaPipe DLL in progress).
- **Magic Blackout Screen Mode**:
  - Completely blacks out the Android screen and hides status/navigation bars.
  - Background gesture camera stays actively tracking hands even while the screen remains pitch black.
- **Zero-Trust Local Security**:
  - 6-digit challenge-response PIN authentication.
  - TLS 1.3 self-signed certificates with SHA-256 fingerprint pinning.
  - Path traversal protection (writes strictly inside `Downloads/Aavija` / `GestureShare`).
  - 200 MB maximum transfer limit per payload.
- **Optional Google Sign-In**:
  - Every feature works with no account. Sign-in is only there if you want your name/photo shown in the pairing UI.
- **Audio & Visual Feedback**:
  - Shutter + chime sound on capture.
  - Notch Eye HUD near the MacBook notch closing on GRAB and opening on RELEASE.
  - Glowing transfer orb with Gujarati status text (*"જતું છે"* on Mac, *"આવતું છે"* on Android).

---

## 📐 Project Architecture

```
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
│   ├── privacy.html               # Privacy policy
│   ├── account-deletion.html      # Account deletion request page
│   ├── docs.html                  # Protocol & security docs
│   ├── llms.txt                   # LLM-oriented site summary
│   └── vercel.json                # Vercel deployment configuration
├── fastlane/                # Google Play metadata (9 locales)
├── docs/                    # Play Store release guides, protocol docs
├── tools/                   # Play publishing & screenshot scripts
└── .github/workflows/       # CI: build + GitHub release
```

---

## Building From Source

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

### Windows (.exe / .msix)
```powershell
cd windows\AavijaWindows
dotnet publish -c Release -r win-x64 --self-contained true -p:EnableWindowsTargeting=true -o ..\publish\win-x64
```
See [`windows/SETUP_WINDOWS.md`](windows/SETUP_WINDOWS.md) for install, shortcuts, tray and firewall notes.

---

## Developer & Credits

Developed and maintained by **Preet Patel ([@preert](https://github.com/preert))**.
- GitHub: [preert/Aavija](https://github.com/preert/Aavija)

Licensed under the MIT License.
