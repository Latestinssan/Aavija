# Aavija Windows client (native)

Status: **beta** — shipped in the GitHub releases as `Aavija-windows.msix` and
`Aavija.exe`. File transfer, mDNS discovery, 6-digit PIN pairing, TLS 1.3 with
fingerprint pinning, screenshot capture, and gesture detection (via a MediaPipe
sidecar) all work. A native C++ MediaPipe DLL is in progress to replace the
sidecar.

## What works today
- mDNS browse/advertise (`_gestureshare._tcp` to phones, `_aavija-win._tcp` to
  other desktops) using `Core/PhoneDiscovery.cs` and `Core/DesktopAdvertiser.cs`.
- TLS listener/client (`Core/TlsIdentity.cs`, `SslStream`) with the same
  self-signed certificate model as Android/macOS.
- JSON line protocol (`challenge`, `pair`, `auth`, `ping`/`pong`, `receive`,
  `file`) shared with the other platforms (`Core/Protocol.cs`).
- Hand landmarking for GRAB/RELEASE through `mediapipe_sidecar/` (Python +
  MediaPipe/OpenCV) with the same 10 s match window as `PeerGestureMatcher`.
- Foreground/window capture via `ScreenshotCapture.cs` (user32/gdi32 GDI).

## Known gaps
- Mac ↔ Windows direct discovery is not wired up yet (see `docs/PROTOCOL.md`).
- Windows gesture detection is **beta**; buttons and drag & drop work without a
  camera.

## Native screenshot capture
`ScreenshotCapture.cs` uses `user32`/`gdi32` (`GetSystemMetrics`, `PrintWindow`,
`BitBlt`) to capture the whole desktop or the foreground window without any
third-party dependency. A future revision will replace this with the Windows
Graphics Capture (WGC) API for hardware-accelerated and per-window capture,
matching the macOS ScreenCaptureKit path.

## Updating with WinGet

Open Settings and choose **Check for updates** under **App updates**. The check accepts the Microsoft Store source agreement. When an update is found, **Install update** closes Aavija and opens a terminal for WinGet to complete the upgrade. The terminal displays any required agreements or errors.

For a manual update, run

```powershell
winget upgrade --id 9PHCR9F31J06 --exact --source msstore
```

The check requires App Installer and a Store package that WinGet can identify. Use **Open Microsoft Store** if the installation is not recognized.

## Build
```powershell
cd windows\AavijaWindows
dotnet publish -c Release -r win-x64 --self-contained true -p:EnableWindowsTargeting=true -o ..\publish\win-x64
```
See [`SETUP_WINDOWS.md`](SETUP_WINDOWS.md) for install, shortcuts, tray and
firewall notes.
