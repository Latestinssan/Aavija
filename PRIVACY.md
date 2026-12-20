# Privacy Policy — Aavija (આવી જા)

**Effective Date:** December 3, 2026  
**Package:** `com.aartiq.aavija`

## 1. Local Wi-Fi File & Screenshot Transfers
Aavija does not upload, relay, or store your transferred files or screenshots on any developer server. All peer-to-peer transfers happen directly over your local Wi-Fi network using TLS 1.3 encryption, SHA-256 certificate fingerprint pinning, and 6-digit PIN pairing.

## 2. Camera & Screen Capture
- **Camera (`CAMERA`, `FOREGROUND_SERVICE_CAMERA`):** Used only while Gesture Mode is enabled for on-device MediaPipe hand tracking (`GRAB` / `RELEASE`). Camera frames are processed in memory and discarded immediately; no frames are recorded or transmitted.
- **Screen Capture (`FOREGROUND_SERVICE_MEDIA_PROJECTION`):** Used only after explicit Android consent to capture a single on-demand screenshot when you perform a `GRAB` gesture.
- **Auto-Stop on Minimize/Close:** By default, camera and screen capture automatically turn off when you minimize or close the app (configurable in **Settings → Camera, Capture & Background**).

## 3. Optional Google Sign-In & Firebase Authentication
Signing in with Google is optional. When you choose to sign in, Firebase Authentication processes your UID, display name, email address, and profile photo URL to show your signed-in identity in Settings. This data is cached locally for offline UI display and is never sold or shared for advertising.

## 4. On-Device Assistant
Aavija's built-in assistant runs 100% locally on your device and does not send prompts or device information to external AI APIs.

## 5. Account & Data Deletion
You can delete your Firebase account and cached profile data anytime inside the app under **Settings → Account, Privacy & Data → Delete Account & Data**, or view deletion instructions at `/account-deletion` (hosted at `https://aavija.ponsrischool.in/account-deletion`).

## 6. Contact
- Developer: Preet Patel
- Email: `latestinssan@icloud.com`
- Web Privacy Policy: `https://aavija.ponsrischool.in/privacy`
- Account Deletion: `https://aavija.ponsrischool.in/account-deletion`

## Android Analytics

The Android app includes Google Analytics for Firebase to measure installations and app usage. The SDK automatically collects app instance identifiers, app and device information, and events such as first_open and session activity. Google processes this data to provide analytics. File contents and camera frames are not sent for analytics. The Android advertising ID permission is removed.

See https://firebase.google.com/docs/analytics for details.
