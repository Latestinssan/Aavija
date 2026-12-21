# Privacy Policy — Aavija (આવી જા)

**Effective Date:** December 21, 2026  
**Package:** `com.aartiq.aavija`

## 1. Local Wi-Fi File & Screenshot Transfers
Aavija does not upload, relay, or store your transferred files or screenshots on any developer server. All peer-to-peer transfers happen directly over your local Wi-Fi network using TLS 1.3 encryption, SHA-256 certificate fingerprint pinning, and 6-digit PIN pairing.

## 2. Camera & Screen Capture
- **Camera (`CAMERA`, `FOREGROUND_SERVICE_CAMERA`):** Used only while Gesture Mode is enabled for on-device MediaPipe hand tracking (`GRAB` / `RELEASE`). Camera frames are processed in memory and discarded immediately; no frames are recorded or transmitted.
- **Screen Capture (`FOREGROUND_SERVICE_MEDIA_PROJECTION`):** Used only after explicit Android consent to capture a single on-demand screenshot when you perform a `GRAB` gesture.
- **Auto-Stop on Minimize/Close:** By default, camera and screen capture automatically turn off when you minimize or close the app (configurable in **Settings → Camera, Capture & Background**).

## 3. Optional Accounts & Firebase Authentication
Signing in is optional. Aavija supports Google Sign-In and, on iOS, email/password sign-in through Firebase Authentication. When you sign in, Firebase processes your UID and email address (plus display name and profile photo URL for Google Sign-In) to show your identity in Settings and the setup guide. The iOS app stores a small profile document in Cloud Firestore at `users/{uid}` containing your email, platform and last-seen timestamp; Firestore rules allow only you to read or write it. This data is never sold or shared for advertising, and no file names, file contents or transfer history are written to Firestore. Credentials are handled by Firebase; Aavija never stores your password.

## 4. On-Device Assistant
Aavija's built-in assistant runs 100% locally on your device and does not send prompts or device information to external AI APIs.

## 5. Account & Data Deletion
You can delete your Firebase account and cached profile data anytime inside the app under **Settings → Account, Privacy & Data → Delete Account & Data**, or view deletion instructions at `/account-deletion` (hosted at `https://aavija.ponsrischool.in/account-deletion`).

## 6. Contact
- Developer: Preet Patel
- Email: `latestinssan@icloud.com`
- Web Privacy Policy: `https://aavija.ponsrischool.in/privacy`
- Account Deletion: `https://aavija.ponsrischool.in/account-deletion`

## 7. Usage Analytics (optional, pseudonymous)

Aavija on Android, macOS, Windows and iOS sends a small set of usage events to
Google Analytics for Firebase (Android) or the GA4 Measurement Protocol (macOS,
Windows, iOS) to understand how the app is used. Analytics is **independent of
Google Sign-In** and is not required for any feature, including local Wi-Fi
transfers.

- **Your choice:** turn analytics off or back on in **Settings** on any
  platform: Android **Settings → Account, Privacy & Data → Usage Analytics**,
  macOS **Settings → Privacy & Analytics → Usage analytics**, Windows
  **Settings → Usage Analytics**, iOS in-app **Settings → Usage Analytics**. When off, the app stops collecting and clears
  queued analytics events on that installation.
- **Events recorded:** app opens (once per process), session start/end with
  foreground-only duration, and file-transfer events (started, confirmed
  success, failed, cancelled). Events record coarse buckets for file size and
  duration, the file category (photo/video/document/other), transfer direction,
  which platform sent/received (Android, macOS, Windows or desktop), whether
  internet is available, and whether local Wi-Fi is available.
- **Why it is collected:** to see which platforms and features are used, how
  long people use the app, and whether transfers succeed, so the app can be
  improved.
- **What is never sent:** file names, file contents, file paths, contact details,
  Google account information, precise location, SSIDs, camera frames, or
  continuous interaction histories. Analytics does not read your signed-in
  identity.
- **Offline behaviour:** events are stored on the device and sent when
  connectivity returns. Aavija continues to open and transfer files over local
  Wi-Fi without internet.
- **Identifiers and wording:** Android uses Firebase's pseudonymous app instance
  identifier; macOS, Windows and iOS use a random installation identifier stored
  locally, plus an app-generated random event/transfer ID for deduplication.
  These are **pseudonymous, not anonymous**: they can distinguish installations,
  but they are not derived from your email, Google account or hardware ID. The
  Android advertising ID permission is removed.
- **Install script:** downloading the macOS installer script counts as a GitHub
  release asset download, the same as any other download. It sends no extra
  data.

See https://firebase.google.com/docs/analytics for details about Firebase's
processing and retention.
