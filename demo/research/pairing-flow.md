# Aavija — Pairing System (research)

Read-only documentation of how devices discover each other, trust each other, and
pair. Every claim carries `file:line`. Nothing is invented; gaps say **NOT FOUND**
with the closest alternative.

Sources: `docs/PROTOCOL.md`, Android (`android/app/src/main/java/com/aartiq/aavija/`),
macOS (`mac/Aavija/`), Windows (`windows/AavijaWindows/`), plus unit tests.

---

## 1. Discovery (mDNS / Bonjour)

| Service type | Advertised by | Browsed by | Evidence |
|---|---|---|---|
| `_gestureshare._tcp` | **Every Android phone** (TLS server + announcer) | Android phones (phone↔phone) **and** macOS **and** Windows | `BonjourAdvertiser.kt:54-55` (`SERVICE_TYPE`, comment at `:55`: *"Hard rule of the project: this exact service type, nothing else."*), `PeerDiscovery.kt:46`, `mac/Aavija/Browser.swift:17`, `windows/.../PhoneDiscovery.cs:15-17` |
| `_aavija-mac._tcp` | macOS (`DNSServiceRegister`, dummy port 9) | Android phone | `mac/Aavija/MacAdvertiser.swift:36,76,79-92`; browsed `android/.../MacDiscovery.kt:23,102` |
| `_aavija-win._tcp` | Windows (`DesktopAdvertiser`, port `51515`, TXT `platform=windows`, `id=…`) | Android phone | `windows/.../DesktopAdvertiser.cs:21-23,28,213-214`; browsed `android/.../MacDiscovery.kt:25,144` |

**Who dials whom** (the listener swap — `docs/PROTOCOL.md:11-18`, `BonjourAdvertiser.kt:31-39`):

- The **phone is the listener/server** (Mac's `NWListener` is broken on the user's macOS 27 machine — `EINVAL` everywhere).
- **Desktop → phone:** Mac/Windows browses and dials out; Android's `MacDiscovery` never resolves or dials (`MacDiscovery.kt` has no socket code, 173 lines; doc `docs/PROTOCOL.md:99-102`: *"this phone never dials a Mac"*).
- **Phone → phone:** the tapping phone is the client and dials (`PeerConnector.kt:33-45`, dial at `:921-940`); both sides advertise the same service.

**Ports / timeouts:**

- Phone advertises an OS-assigned ephemeral port — `BonjourAdvertiser.kt:602-607` (`socket.localPort`), `TlsIdentity.kt:139` (`createServerSocket(0)`).
- Windows default advertised port `51515` (`DesktopAdvertiser.cs:28,38`); listener itself binds ephemeral (`DesktopListener.cs:48-55`, status `"Listener running on port {Port}"`).
- Phone server read timeout `20_000` ms (`BonjourAdvertiser.kt:66,737`); phone client connect `5_000` ms / read `12_000` ms (`PeerConnector.kt:71-72`).
- Windows scan every `4 s` (`PhoneDiscovery.cs:69`), scan window `3 s` (`:86`), UI discovery timer `18 s` (`MainWindow.xaml.cs:36,205-208`).
- Mac polls the phone every `2 s` while unpaired (`Connector.swift:207,255-281`); heartbeat every `3 s` / timeout `4 s`, `1.5 s` in gesture mode (`Connector.swift:308-319`).
- Windows poll every ~`1.8 s` (`PhoneClient.cs:130,171`), PIN re-verify every `1.6 s` (`PhoneClient.cs:189,220`), connect timeout `8 s` (`PhoneClient.cs:120`).

**Self-filtering:** TXT attribute `id` = 16 hex chars of a persisted random token (`BonjourAdvertiser.kt:621`, `DeviceIdentity.kt:15-23`); read and skipped at `PeerDiscovery.kt:191-206`.

**Discovery lifecycle:** `AavijaRuntime.ensureNetworkStarted()` → `advertiser.start()`, `peerConnector.start()` (`AavijaRuntime.kt:158-159`), `startDiscovery()` → `macDiscovery.start()`, `peerDiscovery.start()` (`:176-177`), gated by `autoDiscoveryEnabled` (`:165`).

---

## 2. PIN rules (precise)

| Rule | Value | Evidence |
|---|---|---|
| **Length** | **6 digits exactly** | generation `%06d` `PeerConnector.kt:958`; validation `pin.length != 6` `PairingProtocol.kt:187`; UI gates `MainActivity.kt:2323,2374,2459`, `StartupGuideSheet.kt:1030` |
| **Charset** | decimal `0-9` only (input filtered) | `PairingProtocol.kt:187`; `BonjourAdvertiser.kt:224` (`filter { it.isDigit() }.take(6)`) |
| **Who generates — desktop pairing** | the **Mac/Windows app** (Android has no generator for this path — NOT FOUND) | `docs/PROTOCOL.md:24,31`; mac `Pairing.swift:26-31` (`"%06d"`); win `PhoneClient.cs:158` / `ListenerStore.cs:21-27` (`RandomNumberGenerator.GetInt32(100000, 1000000)`) |
| **Who generates — phone↔phone** | the **connecting phone** | `PeerConnector.kt:251,956-959` (`SecureRandom().nextInt(1_000_000)`) |
| **Display format** | contiguous 6 digits, **no spaces**; spacing only via `letterSpacing = 8.sp`; empty placeholder `"······"` | `MainActivity.kt:2233,2237,2397`. **Windows is the exception:** `"{pin[..3]} {pin[3..]}"` → `"000 000"` (`MainWindow.xaml.cs:638-639`, `MainWindow.xaml:562`) |
| **Input behaviour** | **auto-submit on 6th digit** in `PinEntryPopup` (`MainActivity.kt:2373-2380`); IME `Done` submits; `Submit` button; `isSubmitting` locks 6 s (`:2315-2320`). Onboarding `PairingScene` does **not** auto-submit (`StartupGuideSheet.kt:1014,1029-1030`) | as listed |
| **PIN expiry / TTL** | **Android: NOT FOUND** — no PIN TTL exists anywhere. Closest: pairing-session timeout `PAIR_TIMEOUT_MS = 120_000` (`PeerConnector.kt:68`), fresh salt per connection (`PairingProtocol.kt:32-34`). **macOS: 120 s** (`Connector.swift:913-914` `pairingDeadline = now + 120`). **Windows: 2 min** (`ListenerStore.cs:18,25`, `DesktopListener.cs:104,119`) | as listed |
| **Retry limit** | **5 wrong attempts → 5-minute lockout**, persisted across restarts | `PinPairing.kt:27-28,105-115`; `PrefsPairingStore.kt:6-14`; tests `PinPairingTest.kt:50-95` |
| **Attempts shown** | `"N of 5 attempts left"` | `MainActivity.kt:2408-2415` |
| **One-Submit-one-attempt** | `pinSubmitted` armed by `submitPin()`, disarmed on edit/verdict | `BonjourAdvertiser.kt:173-174,221-233,1170`; `PairingProtocol.kt:195-197`; test `PairingProtocolTest.kt:392-404` |
| **Client retry loop** | re-attempt every `1 500 ms`, give up after `120 000 ms` | `PeerConnector.kt:67-68,322,400` |
| **PBKDF2 cost** | **210 000 iterations**, HMAC-SHA256, 256-bit key | Android `PairingCrypto.kt:36,39-52`; mac `Pairing.swift:22` (`210_000`); win `PairingCrypto.cs:8` (`210000`) |

**FAKE test-only PINs (never used by the app):** `"482913"` (canonical correct test PIN — `PairingProtocolTest.kt:62` et al., `PinPairingTest.kt:32`, `PairingCryptoTest.kt:21`), `"000000"` (wrong — `PinPairingTest.kt:43`), `"482914"` (one off — `PairingCryptoTest.kt:29`), `"abcdef"` (rejected — `PairingProtocolTest.kt:292`). Fake fingerprints `"cc".repeat(32)` (`PairingProtocolTest.kt:16`), `"aa".repeat(32)` (`PinPairingTest.kt:18`); fake salt `"0123456789abcdef0123456789abcdef"` (`PinPairingTest.kt:17`). Test names `"Test Mac"` (`PairingProtocolTest.kt:30`), `"Sandipkumar's MacBook Pro"` (`PairingProtocolTest.kt:73`), `"Pixel 8"` (`PairingProtocolTest.kt:90`) — treat as FAKE.

> **Note:** the Play-store sample pairing screen uses PIN `482915` with label `SAMPLE PIN` (`tools/generate_play_graphics.py:555-557`) — also FAKE.

---

## 3. Trust: fingerprint, proof, TLS

**Identity.** Each phone mints **one** self-signed cert, RSA **2048-bit**, DN `CN=Aavija, O=Aavija`, `SHA256withRSA`, valid yesterday → +10 years, held in an in-memory PKCS#12 under alias `"aavija"` — shared by `certificate()` and `createSslServerSocket()` (the invariant documented at `TlsIdentity.kt:36-49`, `docs/PROTOCOL.md:46-49`; `TlsIdentity.kt:88-121`).
Windows: `CertificateRequest("CN=Aavija", RSA 2048, SHA256)`, self-signed, −1 day → +10 years (`DesktopListener.cs:38-45`, `TlsIdentity.cs:8-16`).

**Fingerprint.** SHA-256 of the DER cert, lowercase hex, 64 chars — Android `PairingCrypto.kt:72-76` (cached `TlsIdentity.kt:78-83`), mac `Pairing.swift:99-101`, win `PairingCrypto.Fingerprint` (`PhoneClient.cs`).

**Proof.** `HMAC(PBKDF2-HMAC-SHA256(pin, salt‖fingerprint), salt‖fingerprint)`, compared in constant time — Android `PairingCrypto.kt:62-70` (`MessageDigest.isEqual`), `PinPairing.kt:89-90`, client `PeerConnector.kt:464-467`; mac `Pairing.swift:69-73`; win `PhoneClient.cs:240-242` (comment: *"Must match Android/Mac: salt + fingerprint string bytes (UTF-8), not hex-decoded."*), `DesktopListener.cs:132-139` (`FixedTimeEquals`).

**TLS.** Phone is the TLS **server** (`BonjourAdvertiser.kt:605`, `TlsIdentity.kt:135-140`). The Android client uses a **trust-all** `X509TrustManager` — deliberate TOFU: *"Trust on first use: the peer's cert is self-signed. Authentication is the PIN proof / session token, never this certificate alone."* (`PeerConnector.kt:177-187,926-932`). macOS does the same, with the comment *"Trust On First Use: accept the self-signed cert so the tunnel comes up."* (`Connector.swift:942-957`). Windows client: `new SslStream(..., (_, _, _, _) => true)` (`PhoneClient.cs:122-126`) with the fingerprint saved per peer in `PairingStore` but **not re-verified** on later connects.

**No plaintext fallback** is proven by test: `TlsIdentityTest.kt:90-138` (*"a plaintext client cannot talk to the tls server"* — asserts the server saw `""`).

> **Honesty note:** there is **no explicit TLS-version pinning in Android code** — grep for `TLSv1|enabledProtocols` returns no matches. "TLS 1.3" appears only as UI/marketing text (`SettingsSheet.kt:853,946,1093`, `GeminiSheet.kt:261`) and docs. The marketing claim "TLS 1.3 + certificate fingerprint pinning" is on the approved list (`POSITIONING.md:45-46`), but be aware the pinning is *proof-bound*, not connect-time pinning.

**Session token.** On success a **32-byte (256-bit)** random token is minted — `PairingCrypto.randomToken()` (`PairingCrypto.kt:79-83`), returned as `{"type":"paired","token":<64 hex>}` (`PairingProtocol.kt:211-215`), stored in SharedPreferences set `paired_tokens` (`PrefsPairingStore.kt:44-48,70`) or, phone↔phone, in `PrefsPeerPairingStore` (`"aavija_peer_pairing"`, record keys `name/token/fingerprint/host/port`, token must be exactly 64 hex — `PeerPairingStore.kt:44-46,74-78,110-114`). Later connections authenticate by **token** (`{"type":"auth"}` → `{"type":"authenticated"}`, `PairingProtocol.kt:230-245`); the fingerprint only ties the PIN exchange to the socket (`docs/PROTOCOL.md:58-64`).

---

## 4. Screens / dialogs in the flow (state models + strings)

### 4.1 Localization master fact

`grep 'R\.string|stringResource'` over all of `android/` → **no matches**. Every Android pairing string is **hardcoded English**. **Gujarati pairing strings: NOT FOUND** — `values-gu/strings.xml` (21 keys) contains no pairing/PIN/unpair entries, and its keys are unused by code anyway. So there are **no EN⇄GU pairing string pairs**; the Gujarati column is NOT FOUND for every pairing string. (Gujarati exists only for transfer/gesture vocabulary — `આવતું છે`, `આવી જા`.)

### 4.2 Android — `PinEntryPopup` (listener-side PIN entry)

`MainActivity.kt:2283-2509`, invoked `:645-657`.
**State model:** booleans derived from `BonjourAdvertiser.AdState` — `locked` (from `state.lockedUntilMs`, `:2308-2309`), `isSubmitting` (local, auto-reset 6 s `:2315-2320`), `attemptsRemaining`, `lastRejection`, `isWaitingForPin`. Sealed result lives in `PinPairing.Result` (`PinPairing.kt:32-46`: `Paired` / `WrongPin` / `LockedOut(remainingMs)`).

Strings (EN only, GU NOT FOUND):

| Element | String | Line |
|---|---|---|
| Title | `"Pair with $deviceName"` | `MainActivity.kt:2341` |
| Locked | `"Too many wrong PINs. Try again in ${m}m ${s}s"` | `:2354-2356` |
| Prompt | `"Enter the 6-digit PIN shown on the other device."` | `:2362` |
| Attempts | `"${attemptsRemaining} of 5 attempts left"` | `:2411` |
| Rejection | `"Wrong PIN"` / `"Locked out"` (from `BonjourAdvertiser.kt:1177-1178`) | `:2420` |
| Verifying | `"Verifying with the other device…"` | `:2439` |
| Waiting | `"Waiting for the other device…"` | `:2448` |
| Buttons | `"Verifying…"` / `"Submit"` / `"Cancel"` | `:2479,2486,2502` |

### 4.3 Android — `PeerPinDialog` (client-side "type this PIN on the other phone")

`MainActivity.kt:2192-2281`, invoked `:660-668` (only while `peerState.isPairing`).
**State model:** `PeerConnector.State` (`PeerConnector.kt:80-93`: `isPairing, pin, pairingPeerName, pairingStatus, pairingFailed, isPaired, activePeerId, pairedPeerName, pairedPeerIds, isReachable, targetActive`).

| Element | String | Line |
|---|---|---|
| Title | `"Pair with $peerName"` | `MainActivity.kt:2208` |
| Body | `"Type this PIN into $peerName. It works once and is never sent over Wi-Fi."` | `:2220` |
| Placeholder | `"······"` | `:2233` |
| Spinner | `"Waiting for $peerName…"` | `:2254` |
| Button | `"Cancel"` | `:2274` |

Status values fed in from `PeerConnector`: `"Type this PIN on X to pair."` (`:260`), `"Waiting for X — enter this PIN there."` (`:360`), `"Wrong PIN — check it and press Submit on X again."` (`:370`), `"Too many wrong PINs. Try again in about N min."` (`:352`), `"Pairing was declined on X."` (`:376`), `"X is busy pairing with another device."` (`:381`), `"Pairing timed out. Move both phones closer and try again."` (`:397`), `"Paired with X"` (`:434`).

### 4.4 Android — device list where pairing starts

`UnifiedDevicesCard` (`UnifiedDevicesCard.kt:68-187`), `UnifiedDeviceRow` (`:189-376`), `RadarScanningEmptyState` (`:378-434`), invoked `MainActivity.kt:710-713`. Data: `UnifiedPeer` (`:51-60`), `TargetPlatform { MAC, WINDOWS, ANDROID }` (`:45-49`).
**State model:** per-row `isPaired`, `isActiveTarget`, `isReachable` + `onSelect`/`onUnpair` (built `MainActivity.kt:370-441`).

Strings: `"Devices nearby"` (`:140`), `"Choose where your file should go"` (`:146`), badge `"$n online"` / `"Searching"` (`:163`), platform `"macOS"`/`"Windows"`/`"Android"` (`:197-199`), row status `"Offline"`/`"Selected for sharing"`/`"Ready to share"`/`"Tap to connect"` (`:306-309`), paired lock `"🔒"` (`:282`), **`"Unpair ✕"`** (`:329`), right badge `"Offline"`/`"Selected"`/`"Connected"`/`"Connect →"` (`:357-360`), empty `"Looking for your devices"` (`:417`) + `"Open Aavija on your other device and connect both devices to the same Wi-Fi."` (`:426`) with `"📡"` (`:411`).

### 4.5 Android — status banners

- `StatusPill` (`MainActivity.kt:1660-1696`): three colors — `isPaired → statusSuccess`, `isWaiting → statusWarning`, else `statusError` (`:1663-1667`); text = `state.lastPairing` or `peerState.pairingStatus`.
- `DiscoverabilityCard` (`MainActivity.kt:1212-1299`): `"Ready to share"` / `"Connecting to Wi-Fi…"` (`:1265`), `"$name is visible nearby"` (`:1273`), `"Nearby devices will appear here automatically."` (`:1275`), badge `"LIVE"`/`"WAIT"` (`:1289`).

### 4.6 Android — onboarding `PairingScene` (step 4)

`StartupGuideSheet.kt:970-1154`, invoked `:462`. Three-way branch: prompt live (`:987`), already paired (`:1054`), computer list (`:1071`).

| Element | String | Line |
|---|---|---|
| Prompt | `"Type the PIN shown on $selected"` | `:990` |
| Note | `"The PIN is used once and never sent over Wi-Fi."` | `:998` |
| Field label | `"6-digit PIN"` | `:1008` |
| Buttons | `"Pair"` / `"Cancel"` / `"Pair later"` (top bar `"Skip"`) | `:1040,1139,1052,527,595` |
| Success | `"✓"` + `"Paired with $pairedName"` + `"Your files can now travel between this phone and your computer."` | `:1055,1058,1066` |
| List | `"Computers on this Wi-Fi"` / `"Open Aavija on your Mac or PC. It will show a PIN — type it here."` | `:1073,1081` |
| Empty | `"No computers found yet"` / `"Keep this screen open. Make sure both devices are on the same Wi-Fi and VPNs are off."` | `:1098,1101` |
| Row | `"🪟"`/`"💻"` + `"Windows PC"`/`"Mac"` | `:1123,1128` |
| Footer | `"You can pair later in Settings. Nothing is shared until you choose a device."` | `:1147` |
| Narration | `"Open Aavija on your Mac or PC on the same Wi-Fi, then type the PIN it shows."` | `:916` |

### 4.7 macOS — `ContentView` PIN block + statuses

- PIN display: `Text("On your phone, enter:")` + `Text(pin)` at `.system(size: 32, weight: .bold, design: .monospaced)`, `.kerning(4)` — `ContentView.swift:86-96`.
- Manual pair button `"Pair"` / `"Paired"` (`:69`); hint `"Or open Aavija on your phone and tap this Mac — the PIN appears here by itself."` (`:78`); empty `"No devices found yet. Open Aavija on your phone."` / `"Discovery is off."` (`:46-48`).
- Status line `"Connected to \(name)"` / `"Disconnected — \(name) isn't reachable"` (`:117-119`); wire `"Connecting…"`, `"Connected ✓"`, `"Failed: \(message)"` (`:137-147`).
- Pairing status strings (`Connector.swift`): success stores token + fingerprint + name and clears `pairingStatus`/`pin` (`:1068-1093`); locked `"Too many wrong PINs — try again in a few minutes."` (`:1095-1101`); not-yet-typed `reason "no pin entered"` → retry (`:1105-1109`); wrong PIN `"Wrong PIN — check it and press Submit again"` (`:1110-1117`); other `"Rejected: \(reason)"` (`:1118-1125`); **timeout** `"Timed out waiting for the PIN. Tap your Mac on the phone to try again."` (`:1135-1140`); retry cadence back to `"Type this PIN on your phone…"` every `1.5 s` (`:1144-1156`); `"Couldn't read the phone's certificate"` (`:999-1002`); `"Phone sent a bad challenge"` (`:1013`); `"Phone sent a bad reply"` (`:1062`); `"Couldn't encode the pairing message"` (`:1036`); initial `"Type this PIN on your phone…"` (`:913-934`).
- **Unpair:** `Button("Unpair")` (`ContentView.swift:303-306`) → `unpair()` (`Connector.swift:1493-1506`) clears store, hides eye, sets `"Unpaired. Tap this Mac on your phone to pair again."` and resumes polling. Store keys `"aavija.pinnedFingerprint"`, `"aavija.sessionToken"`, `"aavija.pairedPhoneName"` (`Pairing.swift:139-141`).

### 4.8 Windows — PIN banner + statuses

- Banner (`MainWindow.xaml:549-570`): `TextBlock Text="ENTER THIS PIN ON YOUR PHONE"`; `PinDisplayText` default `"000 000"`, `FontSize 36`, `FontFamily Consolas`; `PinInstructionText` default `"Open Aavija on your phone, tap this PC, type the 6 digits, and press Submit."`; buttons `"Copy PIN"`, `"Cancel"`.
- Formatted instruction `"`Open Aavija on your phone, tap this PC, type the 6 digits, and press Submit.` (Code active for 2 minutes.)"` (`MainWindow.xaml.cs:638-639`); pair click `"On your phone ({peer.Name}), type this code and tap Submit."` (`:629`) then `"Waiting for confirmation on {peer.Name}…"` (`:632`); auto-PIN `"Phone requested pairing! Enter PIN {pin} on {peer.Name}."` (`PhoneClient.cs:160`) / banner `"`Phone '{peer.Name}' tapped this PC — enter this PIN on your phone and press Submit."` (`MainWindow.xaml.cs:88`).
- Manual button `"Connect & Show PIN"` (`MainWindow.xaml:583`).
- Verdicts (`PhoneClient.cs`): success `"Paired with {peer.Name}"` (`:206`) and `"Paired with {peer.Name} ✓"` (`:248`); locked `"Too many wrong attempts — locked for {secs}s."` (`:213`); wrong `"Wrong PIN entered on phone — try submitting again."` (`:218`); **timeout (3 min)** `"Pairing timed out — click Pair to retry."` (`:200,223`); error `"Pairing error: {ex.Message}"` (`:256`); cancel `"Pairing cancelled."` (`MainWindow.xaml.cs:661`); copy `"Code copied."` (`:654`).
- Server reject reasons (`DesktopListener.cs`): `"no pin entered"` (`:121`), `"proof not hex"` (`:129`), `"wrong pin"` (`:137`), `"unknown token"` (`:152`), `"paired"`+token (`:142`), `"authenticated"` (`:155`), `"idle"` (`:161`), `"failed"`+reason (`:166`), `"received"` (`:184`), `"failed"`+`"hash mismatch"` (`:199`), `"pong"` (`:212`).
- **Unpair:** `"Disconnect Phone"` (`MainWindow.xaml:584` → `Unpair_Click` `MainWindow.xaml.cs:664-669` → `ForgetPeer` `:694-702`, status `"Phone disconnected."`); per-peer `"Forget"` (`MainWindow.xaml:654` → `:688-692`). Store `%APPDATA%\Aavija\peers.json` (`PairingStore.cs:28-31`).

---

## 5. Unpairing / deletion (Android)

- Row **`"Unpair ✕"`** (`UnifiedDevicesCard.kt:320-337`, text `:329`) → `runtime.unpairDevice(...)` (`MainActivity.kt:390,409,434`).
- Settings → **Security & Storage**: per-device `"Unpair ✕"` (`SettingsSheet.kt:864-875,910-921`), rows `"Windows PC • TLS 1.3"` / `"macOS • TLS 1.3"` (`:853`), `"Android Phone • Paired"` (`:899`).
- **Reset all:** `"Reset All Paired Devices"` / `"Clear all pinned TLS 1.3 certificates and pairing tokens."` (`SettingsSheet.kt:942-947`) → dialog `"Reset All Paired Devices?"` + `"All pinned TLS 1.3 device certificates and session tokens will be removed. You will need a 6-digit PIN to pair again."` + `"Reset All"`/`"Cancel"` (`:1080-1114`).
- Core: `AavijaRuntime.unpairDevice` (`AavijaRuntime.kt:396-408`); `BonjourAdvertiser.unpairDevice(name?)` (`:253-290`) uses **substring heuristics** — Mac side if name contains `"mac"`/`"windows"`/`"pc"` (`:261-263`), phone side if `"phone"`/`"android"` (`:281-282`); phone-client forget `PeerConnector.unpairPeer/unpairAllPeers/forgetStalePairing` (`:969-977,880-899`).
- Deep link `aavija://unpair?device=X` (`MainActivity.kt:170-176`); Gemini commands `UNPAIR_MAC/UNPAIR_WINDOWS/UNPAIR_ALL` (`GeminiAssistant.kt:49-51,153-184`) with replies `"✅ **Unpaired successfully!**…"` (`:158`), `"🗑️ **All Devices Unpaired!**…"` (`:179`).
- Stale/revoked: `"${peer.name} no longer trusts this phone — tap it to pair again."` (`PeerConnector.kt:869,895`) auto-forgets the peer (`:880-899`).

---

## 6. Failure states — complete literal list

**Wire rejections** (`reject()` `PairingProtocol.kt:284-285` → `{"type":"rejected","reason":…}`):
`"line too long"` (`:84`), `"malformed json"` (`:91`), `"unexpected type"` (`:100`), `"not the selected device"` (`:169`), `"missing proof"` (`:174`), `"proof not hex"` (`:181`), `"proof wrong length"` (`:182`), `"no pin entered"` (`:188`, `:196`), `"wrong pin"` (`:217-220`), `"missing token"`/`"token not hex"`/`"unknown token"` (`:232/:236/:243`), `"declined"` (`BonjourAdvertiser.kt:817-820`); type `"locked"` + `retryAfterMs` (`PairingProtocol.kt:222-225`); type `"cancelled"` (`BonjourAdvertiser.kt:800-806`).

**Listener on-screen statuses** (`publishPairingOutcome`, `BonjourAdvertiser.kt:1131-1209`): `"Paired successfully"` (`:1155`), `"Reconnected (token accepted)"` (`:1156`), `"Too many wrong PINs — locked out"` (`:1157`), `"Waiting for you to press Submit"` (`:1158`), `"A different device tried to pair — tap it in the list first"` (`:1159-1160`), `"Rejected: $reason"` (`:1161`); persistent `lastRejection` `"Locked out"` / `"Wrong PIN"` (`:1177-1178`); wrong-PIN haptic 180 ms (`MainActivity.kt:2511-2526`).

**Already-paired shortcuts:** client skips PIN for a stored peer (`PeerConnector.kt:241-244`); listener opens no prompt for the already-paired name (`BonjourAdvertiser.kt:300-317`); a second device can't hijack a live attempt (`PairingProtocol.kt:154-170`, test `PairingProtocolTest.kt:364-380`); `poll` never burns an attempt (`PairingProtocol.kt:152-153`).

**Cancel path:** client `cancelPairing` sends `{"type":"cancel","requestId":…,"platform":"android"}` (`PeerConnector.kt:297-312,487-495`, `PeerProtocol.kt:61-66`); listener replies `{"type":"cancelled"}` and remembers declined requests keyed `name\u0000requestId` capped at 64 (`BonjourAdvertiser.kt:798-823,940-941`) so retries can't re-pop the prompt.

---

## 7. What is NOT finished / unavailable

| Gap | Quote | Ref |
|---|---|---|
| **Mac ↔ Windows pairing** | `Mac ↔ Windows direct discovery is not wired up yet (see docs/PROTOCOL.md).` | `windows/README.md:21` |
| Same, matrix | macOS row `⏳ not yet` (Windows col); Windows row `⏳ not yet` (macOS col) | `README.md:29-30`, `POSITIONING.md:23-24` |
| Same, rule | `Never claim an Android relay for Mac ↔ Windows. Mac ↔ Windows is "not yet".` | `POSITIONING.md:26` |
| Same, code | Mac browses only `"_gestureshare._tcp"`; Windows browses only `"_gestureshare._tcp.local."` — neither browses the other's service | `Browser.swift:17` vs `PhoneDiscovery.cs:15-17` |
| **Mac ↔ Mac** | `macOS cannot run as a listener; Mac↔Mac direct sharing is not supported.` | `CHANGELOG.md:61`, `docs/PROTOCOL.md:12-18` |
| **Windows gestures beta** | `Windows gesture detection is **beta**; buttons and drag & drop work without a camera.` | `windows/README.md:22-23`; `README.md:5,63` |
| Windows client beta | `Status: **beta** — shipped in the GitHub releases as Aavija-windows.msix and Aavija.exe.` | `windows/README.md:3` |
| Native DLL in progress | `A native C++ MediaPipe DLL is in progress to replace the sidecar.` | `windows/README.md:6-7` |
| Store listings | `Coming soon (closed testing)` / `Coming soon` | `README.md:21-22`, `POSITIONING.md:36-38` |
| **No TODO/FIXME in Android** | grep `TODO|FIXME|coming soon|not supported` over `android/` → only unrelated audio/camera-fallback hits | — |
| **Dead code** | `AvailableMacsCard` (`MainActivity.kt:1302`) and `AvailablePhonesCard` (`:1458`) have **no call sites**; `BonjourAdvertiser.resetPairing()` (`:235-248`) has **no callers** | grep |
| **No TLS-version enforcement** | grep `TLSv1|enabledProtocols` → no matches; "TLS 1.3" only in UI/marketing text | `SettingsSheet.kt:853` etc. |
| **Trust-all client** | deliberate TOFU, no connect-time pinning | `PeerConnector.kt:177-187`, `PhoneClient.cs:122-126` |
| **Fuzzy unpair matching** | substring heuristics (`"mac"`/`"pc"`/`"phone"`) | `BonjourAdvertiser.kt:257-282` |
| **Windows detection by name** | `mac.isWindows \|\| name.contains("Windows") \|\| name.contains("PC")` — a heuristic, not a capability check | `MainActivity.kt:374,399` |
| **Gujarati pairing UI** | NOT FOUND — `values-gu/strings.xml` has no pairing keys and no code references string resources | see §4.1 |
| **Language selection** | NOT FOUND on all three platforms (Android: no picker; mac: only `en.lproj/InfoPlist.strings`; win: `<Resource Language="en-us" />`) | — |
| **Notification permission** | NOT FOUND (win uses a tray balloon only, `MainWindow.xaml.cs:217`) | — |
| **"All set" literal** | NOT FOUND — closest: Android `"You're ready."` (`StartupGuideSheet.kt:909`), mac `"Finish setup"` (`ContentView.swift:337`), win `"Finish setup"` / `"Got it"` (`MainWindow.xaml.cs:48`, `MainWindow.xaml:361`) | — |

**Platform-capability checks found (only these):** SDK ≥ 34 `hostAddresses` (`PeerDiscovery.kt:213`), SDK ≥ 31 vibrator (`MainActivity.kt:2513`), SDK ≥ 26 channels (`BonjourAdvertiser.kt:1216,1249`), SDK ≥ 29 skip legacy storage (`MainActivity.kt:273`), `autoDiscoveryEnabled` gate (`AavijaRuntime.kt:165`). **No pairing feature flags / disabled pairing paths — NOT FOUND.**

---

## 8. Mermaid sequence diagram

### 8a. Participants (names as they appear in code)

`"Android"` (`PeerProtocol.PLATFORM_ANDROID = "android"`, `PeerProtocol.kt:27`; UI `"Android"` `UnifiedDevicesCard.kt:199`), `"Mac"`/`"macOS"` (`MacDiscovery.kt:42-49`, `UnifiedDevicesCard.kt:197`, `StartupGuideSheet.kt:1128`), `"Windows"`/`"Windows PC"` (`UnifiedDevicesCard.kt:47`, `MacDiscovery.kt:45`), phone client (`PeerConnector`, `PeerConnector.kt:58`), phone listener (`BonjourAdvertiser`, `BonjourAdvertiser.kt:50`).

### 8b. Diagram 1 — Desktop (Mac) ↔ Android, first-time pairing

```mermaid
sequenceDiagram
    participant Mac as Mac (client, dials out)
    participant Phone as Android (TLS server / listener)
    participant User as User

    Note over Mac,Phone: mDNS — Phone advertises _gestureshare._tcp<br/>Mac advertises _aavija-mac._tcp (BonjourAdvertiser.kt:54, MacAdvertiser.swift:36)
    Mac->>Phone: TLS handshake (self-signed cert, TOFU accept)
    Phone-->>Mac: {"type":"challenge","salt":"<64 hex>"}
    loop every 2 s while unpaired (Connector.swift:207)
        Mac->>Phone: {"type":"poll","name":"<machine name>"}
        Phone-->>Mac: {"type":"poll","action":"pair"} (only if user tapped it)<br/>else {"type":"poll","action":"wait"}
    end
    Note over Mac: generate 6-digit PIN (Pairing.swift:26-31)<br/>deadline = now + 120 s
    Mac-->>User: display PIN ("On your phone, enter:")
    User->>Phone: type 6 digits, press Submit (auto-submit on 6th)
    Mac->>Phone: {"type":"pair","name":"...","proof":"HMAC(PBKDF2(pin, salt||phoneFp), salt||phoneFp)"}
    alt correct
        Phone-->>Mac: {"type":"paired","token":"<64 hex>"}
        Note over Mac,Phone: both store token + pinned fingerprint
    else wrong PIN (≤5 attempts)
        Phone-->>Mac: {"type":"rejected","reason":"wrong pin"}
        Mac-->>Mac: "Wrong PIN — check it and press Submit again" (retry 1.5 s)
    else not submitted yet
        Phone-->>Mac: {"type":"rejected","reason":"no pin entered"}
    else 5 failed attempts
        Phone-->>Mac: {"type":"locked","retryAfterMs":<ms>}
        Mac-->>Mac: "Too many wrong PINs — try again in a few minutes."
    else 120 s elapsed
        Mac-->>Mac: "Timed out waiting for the PIN. Tap your Mac on the phone to try again."
    end
    Note over Mac,Phone: later connections
    Mac->>Phone: {"type":"auth","token":"<64 hex>","platform":"..."}
    Phone-->>Mac: {"type":"authenticated"}
    loop heartbeat every 3 s (1.5 s in gesture mode)
        Mac->>Phone: {"type":"ping","token":"..."}
        Phone-->>Mac: {"type":"pong","outgoing":<n>[,"gesture":"grab"|"release",...]}
    end
```

### 8c. Diagram 2 — Android ↔ Android, first-time pairing

```mermaid
sequenceDiagram
    participant A as Phone A (client, taps)
    participant B as Phone B (listener, shows PIN)
    participant User as User

    Note over A,B: both advertise _gestureshare._tcp (BonjourAdvertiser.kt:54)<br/>both browse it (PeerDiscovery.kt:46)
    User->>A: tap phone row (MainActivity.kt:424-432)
    A->>A: generate PIN SecureRandom %06d (PeerConnector.kt:956-959)
    A-->>User: PeerPinDialog "Type this PIN into B. It works once and is never sent over Wi-Fi."
    A->>B: TLS dial (client 5 s connect / 12 s read)
    B-->>A: {"type":"challenge","salt":"<64 hex>"}
    A->>B: {"type":"pair","name":"<device>","proof":"<64 hex>","platform":"android","requestId":"<16 hex>"}
    B-->>User: PinEntryPopup "Pair with A" / "Enter the 6-digit PIN shown on the other device."
    User->>B: type 6 digits (auto-submit on 6th), Submit
    alt correct
        B-->>A: {"type":"paired","token":"<64 hex>"}
        Note over A,B: A stores PairedPeer + fingerprint (PeerConnector.kt:415-424)<br/>A: "Paired with B" ; B: "Paired successfully"
    else wrong pin
        B-->>A: {"type":"rejected","reason":"wrong pin"}
        A-->>User: "Wrong PIN — check it and press Submit on B again."
    else declined
        B-->>A: {"type":"rejected","reason":"declined"}
        A-->>User: "Pairing was declined on B."
    else locked (5 attempts / 5 min)
        B-->>A: {"type":"locked","retryAfterMs":<ms>}
        A-->>User: "Too many wrong PINs. Try again in about N min."
    else timeout (120 s)
        A->>B: {"type":"cancel","requestId":"...","platform":"android"}
        B-->>A: {"type":"cancelled"}
        A-->>User: "Pairing timed out. Move both phones closer and try again."
    end
    Note over A,B: file phase (after pairing)
    A->>B: {"type":"auth","token":"<64 hex>","platform":"android"}
    B-->>A: {"type":"authenticated"}
    A->>B: {"type":"file","filename":"...","size":<n>,"sha256":"<hex>"}
    B-->>A: {"type":"received"}
```

### 8d. Windows notes (same shape, different literals)

- Windows **phone discovery** browses `_gestureshare._tcp.local.` (`PhoneDiscovery.cs:15-17`), advertises `_aavija-win._tcp.local.` with TXT `platform=windows`, `id=…` (`DesktopAdvertiser.cs:21-23,213-214`).
- PIN banner `"ENTER THIS PIN ON YOUR PHONE"` + `"000 000"` (`MainWindow.xaml:549-570`), TTL **2 min** (`ListenerStore.cs:18`), timeout **3 min** (`PhoneClient.cs:200`), retry every **1.6 s** (`PhoneClient.cs:189`).
- Verdict strings: `"paired"` / `"authenticated"` / `"locked"` (`Protocol.cs:111-113`); gesture kinds `"grab"`/`"release"` with `age <= 10000` ms (`Protocol.cs:141,148`).
- All Windows messages carry `"platform":"windows"` (`Protocol.cs:17`).

---

## 9. Sample (FAKE) values for any mock screen

Use only clearly-fake placeholders; never a real name/email/device/token:

- PINs: `482913`, `482915` (both already used as FAKE in tests/store art), `042913` (mac format example).
- Device names: `Test Mac`, `Pixel 8`, `FAKE-Windows-PC`, `Demo Phone`.
- Fingerprints: `"cc".repeat(32)`, `"aa".repeat(32)` (test fakes).
- Tokens: any 64-hex string; label it FAKE.
- The Play sample screen already renders `SAMPLE PIN` + `482915` + `Example only — your PIN is unique every time.` (`tools/generate_play_graphics.py:555-562`) — reuse that treatment.
