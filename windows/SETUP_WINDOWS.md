# Aavija for Windows — Setup Guide

## 1) Install / Run
**Option A (portable, easiest):**
1. Copy the `publish/win-x64` folder to your PC (for example `C:\Apps\Aavija`).
2. Double-click `Aavija.exe`.
3. (Recommended) In Aavija, open **Setup Guide** and click **Create Desktop Shortcut** / **Create Start Menu Shortcut**.

**Option B (build from source):**
```powershell
cd windows\AavijaWindows
dotnet publish -c Release -r win-x64 --self-contained true -p:EnableWindowsTargeting=true -o ..\publish\win-x64
```

## 2) First-time setup (under 1 minute)
1. Connect your **phone and Windows PC to the same Wi-Fi**.
2. Open **Aavija** on your Android phone.
3. On Windows Aavija, go to **Devices & Pair** and click **Connect & Show PIN**.
4. Enter the 6-digit code on your phone. (One-time only.)

## 3) Share files
- **Send from Windows:** drag & drop a file into Aavija, or click **Send File / Capture Screen**.
- **Receive on Windows:** keep Aavija open (it can stay in the system tray). Files save to your Downloads folder (customizable in Settings).
- **Hand gestures (optional):** open **Gesture Eye** and allow camera permission. Make a fist to GRAB, open palm to RELEASE/send. No video is saved or uploaded.

## 4) Make it feel “installed”
- **Desktop/Start Menu shortcut:** Setup Guide / Settings area → Create shortcut buttons.
- **Start with Windows:** Settings → “Start Aavija with Windows” (starts quietly in the tray).
- **System tray:** Closing the window keeps Aavija in the tray near the clock (like a menu-bar app). Click the tray icon to open.
- **Keep icon visible (Windows 11):** Settings → Personalization → Taskbar → Other system tray icons → enable Aavija.
- **Change folders:** Settings → choose Downloads/Screenshots folders.

## 5) Windows Firewall
If Windows asks, allow Aavija on **Private networks** so your phone can find this PC.

## Troubleshooting
- Phone not found: make sure both devices are on the same Wi-Fi (not mobile data) and Aavija is open on the phone.
- Still not found: use **Advanced connection details (optional)** in Devices & Pair.
- Gesture camera not working: allow camera permission when prompted; install Python 3 + `pip install mediapipe opencv-python` for the webcam sidecar, or use buttons/drag-drop.
