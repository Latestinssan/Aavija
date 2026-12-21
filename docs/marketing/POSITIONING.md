# Aavija — Positioning

**One-liner:** AirDrop for everyone.

**Full pitch:** Grab a file in mid-air, release it on another device. Android,
Windows and Mac over local Wi-Fi — no cloud, no account required, just a hand
gesture.

## Taglines (approved)

| Use | English | Gujarati |
| --- | --- | --- |
| Hero line 1 | AirDrop without Apple. | એપલ વગર એરડ્રોપ. |
| Hero line 2 | Gesture magic across Android, Windows and Mac. | Android, Windows અને Mac વચ્ચે હવામાં જાદુ. |
| Short | Hand-gesture file sharing over local Wi-Fi. | લોકલ વાઇ-ફાઇ પર હાથના ઇશારે ફાઇલ શેરિંગ. |
| Privacy angle | No cloud, no account required, just a hand gesture. | કોઈ ક્લાઉડ નહીં, એકાઉન્ટ ફરજિયાત નહીં, માત્ર હાથનો ઇશારો. |

## Support matrix (the only one we publish)

| | Android | macOS | Windows |
| --- | --- | --- | --- |
| **Android** | ✅ | ✅ | ✅ |
| **macOS** | ✅ | — | ⏳ not yet |
| **Windows** | ✅ | ⏳ not yet | — |

Never claim an Android relay for Mac ↔ Windows. Mac ↔ Windows is "not yet".

## Platform requirements (match the code, not aspiration)

- Android **8.0 (API 26)** or later — `minSdk = 26`
- macOS **14.0 Sonoma** or later
- Windows **10 version 2004 (build 19041)** or later — manifest `MinVersion`

## Store status

- **Google Play:** coming soon (closed testing, not public)
- **Microsoft Store:** coming soon (listing link not live — do not publish the
  old `9PHCR9F31J06` URL, it returns HTTP 410)

## Claims we CAN make (verified in code)

- Hand-gesture GRAB (fist) / RELEASE (open palm) with a 10-second match window
- On-device vision at ~10 fps (Apple Vision on macOS, MediaPipe on Android and
  Windows sidecar) — camera frames never recorded or transmitted
- TLS 1.3 with SHA-256 certificate fingerprint pinning, 6-digit PIN pairing,
  5 attempts / 5-minute lockout
- 200 MB maximum transfer size; writes confined to Downloads/Aavija / GestureShare
- No cloud relay; direct peer-to-peer over local Wi-Fi
- No account required — Google Sign-In is **optional** (adds name/photo to the
  pairing UI only)
- Open source (MIT), 100% native UI (Swift/SwiftUI, Kotlin/Compose, C# WPF);
  Windows gesture detection is **beta** via a MediaPipe sidecar
- Bilingual UI: Gujarati + English

## Claims we must NOT make

- "Sub-millisecond" / "zero latency" / "millisecond streaming" → say
  "near-instant on local Wi-Fi" or "files land in seconds"
- "No accounts" (absolute) → "no account required"
- "Zero cloud, zero accounts" → "no cloud, no account required"
- Windows gesture as finished → always mark **beta**
- Any download-count number as a quality signal
- Mac ↔ Windows as working, or an Android relay

## Audience hooks

- India-first: Gujarati UI, made by Preet Patel (@preert), hosted on the Ponsri
  School domain
- Privacy-first: files never leave your Wi-Fi; Android has opt-in pseudonymous usage analytics, desktop apps send no telemetry
- Gift/wow-factor: mid-air grab-and-release is the demo moment (trailer:
  https://youtu.be/nfew-YIIiWk)
