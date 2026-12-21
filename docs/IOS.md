# Aavija for iOS

Native SwiftUI app in `ios/`, sharing the portable Swift core with the macOS app.

## Build

```bash
cd ios
xcodegen generate
xcodebuild -project AavijaIOS.xcodeproj -scheme Aavija \
  -configuration Debug -destination 'platform=iOS Simulator,name=iPhone 17 Pro' build
```

Requires Xcode with the iOS SDK and `xcodegen`. The app targets iOS 17+.

## Firebase backend

Project: **aavija** (same as Android). The Apple app is registered as
`com.aartiq.aavija.ios` (app ID `1:127599486537:ios:1c1b4f7488ed63aff18198`).

- `ios/Aavija/GoogleService-Info.plist` is generated with
  `firebase apps:sdkconfig IOS <appId> --project aavija --out ios/Aavija/GoogleService-Info.plist`.
  It is gitignored; CI writes it from the `GOOGLE_SERVICE_INFO_PLIST` secret.
- `FirebaseApp.configure()` runs at launch (`AavijaApp.swift`).
- **Authentication:** Email/Password is enabled. `IOSFirebaseAccount.swift` provides
  sign-in, account creation, password reset and sign-out.
- **Firestore:** database `default` in `asia-south1` (Mumbai). On sign-in the app
  writes `users/{uid}` with `email`, `platform` and `lastSeenAt` only.
  `firestore.rules` limits each user to their own document and closes everything else.
- Deploy rules with `firebase deploy --only firestore:rules --project aavija`
  (or paste `firestore.rules` in Firebase Console → Firestore → Rules; the CLI
  can require billing for this call on some projects).
- Optional analytics config: `AnalyticsConfig.local.json` (`firebaseAppId`,
  `apiSecret`, `debugMode`) is read from the bundle or Application Support.

Secrets used by `.github/workflows/release.yml`:
`GOOGLE_SERVICE_INFO_PLIST`, `AAVIJA_FIREBASE_APP_ID`, `AAVIJA_GA4_API_SECRET`.

## Share Extension

`ios/AavijaShareExtension` appears in the iOS share sheet for files, images and
movies. It copies up to five items into the App Group container
(`group.com.aartiq.aavija/ShareInbox`) and records their names in the shared
`UserDefaults`. When the app becomes active, `SharedInbox.drain()` stages them;
GRAB then RELEASE sends the staged file.

Both targets declare the App Group entitlement
(`ios/Aavija/Aavija.entitlements`,
`ios/AavijaShareExtension/AavijaShareExtension.entitlements`). **App Groups
require a provisioning profile that includes the capability.** AltStore can
only add entitlements its signing profile supports; with a free Apple ID the
App Group may not be granted, in which case the extension shows a clear
"shared container unavailable" message and the rest of the app still works.

## Cross-platform sharing

The app discovers `_gestureshare._tcp` (Android), `_aavija-mac._tcp` (macOS) and
`_aavija-win._tcp` (Windows), pairs with the PIN the peer displays, pins the
peer's certificate fingerprint and sends hash-verified files over TLS.

iOS **sends to all platforms** and **receives from Android and Windows**.
Receiving requires a TLS server identity; iOS cannot use
`SecIdentityCreateWithCertificate`, so `TlsIdentity` builds a PKCS#12 blob
(certificate bag + 3DES-shrouded key bag + SHA-1 MAC), imports it with
`SecPKCS12Import`, and caches the blob in the app container so the identity and
fingerprint survive relaunches.

macOS cannot send to iOS yet because its browser does not look for the
`_aavija-mac` service type that iOS advertises when receiving.

## AltStore

`web/ios/` contains the unsigned device IPA, a 512 px icon and
`altstore-source.json`. AltStore re-signs the IPA with the user's Apple ID on
the device. Add the source `https://aavija.ponsrischool.in/ios/altstore-source.json`
in AltStore → Sources.

After building a new IPA, regenerate the source metadata:

```bash
# size must match the hosted IPA
stat -f%z web/ios/Aavija.ipa
```
