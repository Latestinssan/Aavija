# Aavija Usage Analytics (Android, macOS, Windows)

This document defines the privacy-conscious analytics implemented in Aavija on
all three platforms. It is the source of truth for the Firebase Console
dashboard, the Privacy Policy and the Play Data Safety declaration.

## Design decisions

- **No telemetry server, no file relay.** Android uses the already-present
  `firebase-analytics` SDK. macOS and Windows use the GA4 Measurement Protocol
  directly (the official Firebase Analytics SDK is not available for those
  desktop apps in this project). No Aavija server receives or stores analytics.
- **One event taxonomy.** All platforms send the same event names and
  parameters, with `platform` = `android`, `macos` or `windows`, so one GA4
  property can be split by platform.
- **Desktop/mobile queue.** macOS, Windows and iOS keep a bounded (500 events) local JSON
  queue in Application Support / `%AppData%`, retry on launch, after transfers
  and on a timer, and remove an event only after a 2xx response. Android relies
  on Firebase's own persisted queue instead of a second uploader. The existing
  `PendingOutbox` is for *file payloads only* and is unrelated to analytics.
- **No Firebase re-initialization.** `AavijaAnalytics` calls
  `FirebaseAnalytics.getInstance(appContext)` once from `AavijaRuntime`.
- **Consent-first.** `firebase_analytics_collection_enabled=false` in the
  manifest prevents SDK auto-collection before the persisted user setting is
  applied. `AavijaAnalytics.setEnabled()` maps the Settings toggle to
  `setAnalyticsCollectionEnabled()` and stops all wrapper events when off.
- **Anonymous/pseudonymous, not anonymous.** Firebase's app instance ID is a
  pseudonymous installation identifier. We do not claim the data is anonymous.
  No email, Google UID, name, avatar, contact, filename, path, file content,
  precise location or SSID is ever sent.
- **Independent of Google Sign-In.** Analytics never reads `AavijaAuthManager`.
- **Local transfers stay local.** Internet connectivity is only an event
  parameter; a Wi-Fi-only device can open Aavija and transfer files normally.

## Event dictionary

Every event includes: `event_id` (random UUID per event, stable reference for
deduplication), `app_version`, `platform` (built-in), `app_platform` (the
registered custom dimension used for cross-platform reports: `android`,
`macos`, `windows`, `ios`), and `os_version`.

| Event | When it is logged | Extra parameters |
| :--- | :--- | :--- |
| `aavija_app_open` | Once per fresh Android process (from `MainActivity`/`ShareActivity`); never on rotation, navigation or `onNewIntent` | `launch_type=fresh_process`, `internet_available`, `local_wifi_available` |
| `aavija_session_started` | First started activity after a background period | shared session context |
| `aavija_session_ended` | Last activity stopped, or recovered on next process start after a kill | `session_duration_seconds`, `session_duration_bucket`, `had_successful_transfer`, `session_internet_state`, `primarily_offline`, `session_end_reason` (`backgrounded` / `process_terminated`) |
| `aavija_transfer_started` | Bytes are about to move (not merely queued) | transfer parameters below |
| `aavija_transfer_success` | **Only** after receiver hash match + `sink.commit()`, or the phone peer's `"received"` verdict | transfer parameters + `confirmation` |
| `aavija_transfer_failed` | Byte transfer failed before confirmation | transfer parameters |
| `aavija_transfer_cancelled` | User discarded a staged outgoing file before transmission | transfer parameters |

### Transfer parameters

| Parameter | Values | Notes |
| :--- | :--- | :--- |
| `transfer_direction` | `sent`, `received` | From the Android device's point of view |
| `source_platform` | `android`, `desktop` | Desktop means macOS or Windows; Android cannot distinguish them in the current protocol |
| `destination_platform` | `android`, `desktop` | Same limitation |
| `file_category` | `photo`, `video`, `document`, `other` | Derived from extension/MIME only — no filename is sent |
| `file_size_bucket` | `lt_1mb`, `1_10mb`, `10_100mb`, `ge_100mb`, `unknown` | Never exact bytes |
| `transfer_duration_bucket` | `lt_5s`, `5_30s`, `30_120s`, `ge_120s`, `unknown` | Per-file transfer time |
| `internet_available` | `true`, `false` | Validated internet capability, **not** LAN availability |
| `local_wifi_available` | `true`, `false` | Wi-Fi transport present; needed to interpret offline transfers |
| `transfer_method` | `local_wifi_tls` | Fixed by the existing protocol |
| `transfer_id` | random local UUID | Never a filename or peer identity; dedup key |
| `confirmation` | `receiver_commit`, `receiver_verdict` | How success was confirmed |

### Session and offline semantics

- A session starts when the first activity enters `onStart` and ends when the
  last leaves `onStop`. Active time is accumulated only between those points;
  background time is never counted.
- Process termination is handled by persisting accumulated foreground time. On
  the next launch the previous session is closed with
  `session_end_reason=process_terminated` using only that accumulated value, so
  a kill cannot inflate screen time.
- `session_internet_state` is `offline_only`, `online_only`, `offline_to_online`
  or `unknown`. `aavija_session_ended` where this is `offline_only` counts as an
  offline session; `offline_to_online` counts the session that reconnected.
- Offline launches = `aavija_app_open` with `internet_available=false`.
- Offline successful/failed transfers = the corresponding transfer events with
  `internet_available=false` and `local_wifi_available=true`.
- `event_id` plus the local `transfer_id` make retries and replays safe: each
  terminal event is emitted at most once per transfer per process/restart.

### Known limitation: phone → desktop outgoing sends

The current wire protocol does not deliver the desktop's `"received"` verdict
back to the Android sender (`BonjourAdvertiser.sendQueuedFile` writes its own
courtesy line and assumes success). To keep `aavija_transfer_success` truthful,
Android logs `aavija_transfer_started` (and `aavija_transfer_failed` on error)
for these sends but **no success event**. Desktop-originated receives and
phone-to-phone transfers are fully confirmed. Adding a receiver ack would be a
protocol change and is intentionally out of scope here.

## Firebase dashboard setup

1. Firebase Console → **Analytics → Events**: register the custom parameters
   listed above (Event parameters tab) so they can be used in reports and
   audiences. Register `app_version`, `app_platform`, `platform`, `os_version`,
   `internet_available`, `local_wifi_available`, `launch_type`,
   `transfer_direction`, `source_platform`, `destination_platform`,
   `file_category`, `file_size_bucket`, `transfer_duration_bucket`,
   `transfer_method`, `transfer_id`, `confirmation`, `session_duration_seconds`,
   `session_duration_bucket`, `had_successful_transfer`,
   `session_internet_state`, `primarily_offline`, `session_end_reason`.
2. Mark `transfer_id` and `event_id` as non-reporting dimensions if the console
   offers that option; they are for dedup, not segmentation.
3. Create explorations/reports:
   - **App opens:** count of `aavija_app_open`, broken down by day/week and
     `app_version`. This is an install/open metric, **not** GitHub downloads and
     **not** unique users. Firebase's `first_open` and `active_users` are separate
     metrics and must be labelled as such.
   - **Usage frequency:** `aavija_session_started` counts and
     `session_duration_bucket` distribution from `aavija_session_ended`.
   - **Transfer success rate:** `aavija_transfer_success` ÷
     `aavija_transfer_started`; failures from `aavija_transfer_failed` and
     cancellations from `aavija_transfer_cancelled`. Exclude unconfirmed
     phone→desktop sends from the denominator when computing "confirmed" rate.
   - **Platform combinations:** `source_platform` × `destination_platform` on
     success/started events.
   - **Offline transfers:** filter `internet_available=false` and
     `local_wifi_available=true`.
   - **Offline usage:** app opens and sessions filtered on
     `internet_available=false` / `session_internet_state=offline_only`, plus
     `offline_to_online` sessions.
   - **Active time:** sum/average `session_duration_seconds` from session-ended
     events (foreground time only).
4. Use **DebugView** while developing: launch with
   `adb shell setprop debug.firebase.analytics.app com.aartiq.aavija`, enable
   the Settings toggle, and verify each event with its parameters.

## Cross-platform status

| Platform | Client | Event transport | Opt-out |
| :--- | :--- | :--- | :--- |
| Android | `AavijaAnalytics.kt` | Firebase Analytics SDK (local queue) | Settings → Account, Privacy & Data → Usage Analytics |
| macOS | `DesktopAnalytics.swift` | GA4 Measurement Protocol, local retry queue | Settings → Privacy & Analytics → Usage analytics |
| Windows | `Core/DesktopAnalytics.cs` | GA4 Measurement Protocol, local retry queue | Settings → Usage Analytics |
| iOS | `DesktopAnalytics.swift` (`platformName = "ios"`) | GA4 Measurement Protocol, local retry queue | In-app Settings → Usage Analytics |

Desktop API credentials are **not** committed. Copy
`mac/Aavija/AnalyticsConfig.example.json` (or the Windows equivalent) to
`AnalyticsConfig.local.json` with a Measurement Protocol API secret plus either
the Firebase app ID (preferred for Firebase-backed properties) or a GA4
measurement ID:

- macOS: `~/Library/Application Support/Aavija/AnalyticsConfig.local.json`
  (same folder for `AuthConfig.local.json`)
- Windows: next to `Aavija.exe` (the build output folder while developing),
  e.g. `bin\Debug\net8.0-windows10.0.19041.0\win-x64\AnalyticsConfig.local.json`

Release builds generate these files from GitHub Actions secrets
(`AAVIJA_FIREBASE_APP_ID`, `AAVIJA_GA4_API_SECRET`, `AAVIJA_FIREBASE_API_KEY`,
`AAVIJA_GOOGLE_CLIENT_ID`, `AAVIJA_GOOGLE_CLIENT_SECRET`) in
`.github/workflows/release.yml`; nothing is committed. Newly registered GA4 custom dimensions can take up to 24–48 hours before they
are queryable; the stats script falls back to the built-in `platform` dimension
until then. Without real values, every analytics call is a no-op. The same applies to
`AuthConfig.local.json` for optional sign-in, which needs a Firebase Web API
key, a Google OAuth client ID and a loopback redirect URI (plus the client
secret for installed-app clients). Sign-in is offered as an optional step
before pairing in the Android, macOS and Windows setup guides; skipping it
never blocks pairing or local transfers.

`source_platform`/`destination_platform` on Android can only say `desktop`
because the protocol does not identify macOS vs Windows; macOS and Windows peers
report themselves as `macos`/`windows`. When a desktop peer is unknown, the
desktop apps report `android` as the peer (the only phone platform today).

The desktop apps are not Firebase SDK clients, so Firebase's automatic events
(`first_open`, `session_start`, `user_engagement`) exist only for Android. Use
`aavija_app_open` and `aavija_session_*` when comparing platforms.

No cloud file relay, telemetry backend or insecure credential storage is
introduced by this work.

## Test checklist (device / DebugView)

- [ ] Online app open → one `aavija_app_open` with `internet_available=true`.
- [ ] Offline (airplane) app open → one app open with `internet_available=false`;
      local Wi-Fi transfer still works.
- [ ] Rotate/navigate/deep link → no extra app open.
- [ ] Receiver writes and commits a file → `aavija_transfer_success` with
      `confirmation=receiver_commit`.
- [ ] Phone→phone send with `"received"` verdict → success with
      `receiver_verdict`.
- [ ] Offline receive over local Wi-Fi → success with `internet_available=false`.
- [ ] Hash mismatch / write failure → exactly one `aavija_transfer_failed`.
- [ ] Discard staged file → `aavija_transfer_cancelled`, no success.
- [ ] Force-stop with queued events → events appear after restart/reconnect.
- [ ] Replay a transfer id → no duplicate terminal event.
- [ ] Background for several minutes → session duration excludes that time.
- [ ] Toggle analytics off → no events in DebugView, including SDK auto-events.

All of the above except the pure bucketing/dedup/session logic (covered by
`AnalyticsModelTest`) require a physical device and Firebase DebugView; they
cannot be asserted by JVM unit tests.
