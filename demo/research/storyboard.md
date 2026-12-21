# Aavija — 20-Second Demo Storyboard (research)

**Constraint:** 20 seconds, 2 seconds per beat → **10 beats**. Every frame must be a
**real screen or a real string** from the codebase — nothing invented. Reference files:
`pairing-flow.md`, `setup-guide.md`, `ui-inventory.md`, `design-tokens.md`,
`missing-assets.md`.

**Format:** 1920×1080, 60 fps (matches `demo/README.md:69-77` recording settings).

**Claims guard:** this storyboard uses only approved claims (`POSITIONING.md:40-53`).
Forbidden phrasings are listed at the end and in `missing-assets.md` §5.

---

## Beat sheet (2 s each)

| # | Time | Screen (real source) | On-screen text (verbatim, real) | Voice-over / caption idea (approved claims only) |
|---|---|---|---|---|
| **1** | 0:00–0:02 | **Android home / radar** — `UnifiedDevicesCard` on `AdvertiserScreen` (`MainActivity.kt:670-846`, `UnifiedDevicesCard.kt:68-187`) | `"Share across your devices."` (`MainActivity.kt:1014`) + `"Devices nearby"` (`UnifiedDevicesCard.kt:140`) + badge `"3 online"` | "AirDrop without Apple." (`POSITIONING.md:13`) |
| **2** | 0:02–0:04 | **Discovery / liveness** — `DiscoverabilityCard` (`MainActivity.kt:1211-1299`) + radar sweep (`UnifiedDevicesCard.kt:83`) | `"Ready to share"` (`:1265`), `"$name is visible nearby"` (`:1273`), badge `"LIVE"` (`:1289`), `"Bonjour Discovery"` (`index.html:1579`) | "Android, Windows and Mac find each other over local Wi-Fi." (`index.html:1580`) |
| **3** | 0:04–0:06 | **Windows Devices & Pair** — `MainWindow.xaml:539-678` + PIN banner `:549-570` | `"ENTER THIS PIN ON YOUR PHONE"`, PIN `"482 913"` (FAKE), `"Open Aavija on your phone, tap this PC, type the 6 digits, and press Submit."`, `"Pair once with a 6-digit PIN"` (real caption, `store-shots/make_shots.py:29`) | "Pair once with a 6-digit PIN." |
| **4** | 0:06–0:08 | **Android PIN entry** — `PinEntryPopup` (`MainActivity.kt:2283-2509`) | `"Pair with Windows PC"` (`:2341`), `"Enter the 6-digit PIN shown on the other device."` (`:2362`), `"4 of 5 attempts left"` (`:2411`), `"Submit"` (`:2486`) | "Five wrong attempts lock pairing for 5 minutes." (`web/docs.html:108`) |
| **5** | 0:08–0:10 | **macOS menu-bar panel, paired** — `ContentView.swift:110-149` + `:86-96` | `"Connected to …"` (`:117`), `"Connected ✓"` (`:141`), `Button("Send file to phone…")` (`:152`) | "No cloud, no account required, just a hand gesture." (`POSITIONING.md:16`) |
| **6** | 0:10–0:12 | **GRAB** — Android pose badge `MainActivity.kt:2050-2057` / macOS HUD `"Holding"` (`GestureEyeHUD.swift:331`) | `"✊ Gripped photo.jpg — Aim & open hand 🖐"` (real pattern, `:2050`) or Windows HUD `"PC GRAB detected"` + `"Hold steady — RELEASE on phone within 10s"` (`MainWindow.xaml.cs:152`) | "Close your fist to grab." (`index.html:1582`) |
| **7** | 0:12–0:14 | **RELEASE + 10-second window** — Android `"Now open your palm"` countdown (`StartupGuideSheet.kt:774`) / Windows rules card (`MainWindow.xaml:741-742`) | `"RELEASE 🖐"` + `"Open your palm on the other device within the 10-second window — the gesture matches."` (`index.html:1584`) | "Open your palm within ten seconds." |
| **8** | 0:14–0:16 | **Transfer orb** — Android `TransferOrbOverlay` (`TransferAnimation.kt:55-288`) | **Gujarati** `"આવતું છે"` (`:229`) + `"Streaming bytes securely over Wi-Fi"` (`:278`) | "Files land over local Wi-Fi in seconds." (`README.md:41`) |
| **9** | 0:16–0:18 | **Photo viewer springs open** — `ReceivedPhotoViewer` (`PhotoViewer.kt:99-449`) | **gu** pill `"આવતું છે ✨"` (`:331`), arrival words `"આવતું" "છે"` (`:536`), buttons `"Open in Photos"` (`:420`) / `"Done"` (`:438`) | "The photo viewer springs open." (`index.html:1586`) |
| **10** | 0:18–0:20 | **End card** — website hero/logo (`web/logo-wide-header.png`, 892×244) | `"Download Aavija Today."` (`index.html:1592`) + platform badges `macOS 14.0+` / `Android 8.0+` / `Windows 10 2004+ (build 19041)` (`:1183,1210,1243`) + `"Launching soon on Google Play • Coming soon"` (`:1601`) | "Free, open source. Aavija — આવી જા." |

---

## Alternative beats (if a screen is unusable)

| Slot | Replace with | Real source |
|---|---|---|
| 3 alt | **Website `#architecture` step ૧** | `index.html:1074-1076` — `"Bonjour Discovery"` + `"Android, Windows and Mac find each other over local Wi-Fi. Paired with a 6-digit PIN."` |
| 6 alt | **macOS Notch Eye HUD** `"GRAB detected"` | `GestureEyeHUD.swift:45,329-339` |
| 7 alt | **Windows 10-Second Handshake Rules** card | `MainWindow.xaml:730-760` — `"1. GRAB (fist) on your Phone / 2. RELEASE (open palm) on PC within 10s"` |
| 8 alt | **macOS transfer orb** `"જતું છે"` | `TransferOrbView.swift:70-71` |
| 9 alt | **Magic Blackout overlay** | `MainActivity.kt:556-639` — `"✨ Magic Mode • Gesture Camera Active • Double-tap to exit"` (`:616`) |
| 10 alt | **Windows Studio view** | `MainWindow.xaml:336-536` — `"Connect your phone"` + `"Drop files anywhere here"` |

---

## Ordering rationale

1. **Beats 1–2** establish the promise (real home screen, real discovery badge).
2. **Beats 3–5** are the trust story: PIN on desktop → PIN typed on phone → paired.
   This is the single most defensible sequence — every string is real and the
   security claim is approved (`POSITIONING.md:45-46`).
3. **Beats 6–8** are the "magic moment": GRAB → RELEASE → orb. The 10-second window
   must appear (it's the core differentiator, `POSITIONING.md:42`).
4. **Beat 9** is the payoff (viewer springs open, Gujarati `આવતું છે ✨`).
5. **Beat 10** is the CTA with honest store status.

**Gujarati beats (3, 8, 9)** are deliberate — bilingual UI is an approved claim
(`POSITIONING.md:53`) and the Gujarati strings are the product's signature.

---

## Recording checklist

- 1920×1080, 60 fps, `?animate=true`, no `?ui=1` (`demo/README.md:69-77`).
- Use only screens listed above; use only verbatim strings quoted here.
- FAKE data only: PIN `482913`/`482915`, device names `Test Mac` / `Pixel 8` /
  `FAKE-Windows-PC`, filenames `photo.jpg`. Never a real name, email, IP or token.
- **Never** open `store-shots/raw/` or the nested `store-shots/store-shots/`.

---

## Claims NOT to make (forbidden in any caption/VO)

From `docs/marketing/POSITIONING.md:55-63` and `docs/marketing/PRODUCTHUNT.md:177-182`:

1. ❌ `"Sub-millisecond"` / `"zero latency"` / `"millisecond streaming"` → say
   `"near-instant on local Wi-Fi"` or `"files land in seconds"` (`POSITIONING.md:58`).
   > ⚠️ Note: `GeminiAssistant.kt:364` contains `"transfers in milliseconds"` — do
   > **not** put that on screen.
2. ❌ `"No accounts"` (absolute) → `"no account required"` (`:59`).
3. ❌ `"Zero cloud, zero accounts"` → `"no cloud, no account required"` (`:60`).
4. ❌ Windows gesture as finished → always mark **beta** (`:61`).
5. ❌ Any download-count number as a quality signal (`:62`).
6. ❌ Mac ↔ Windows as working, or an Android relay (`:63`).
7. ❌ Play Store / Microsoft Store as available → always **coming soon** (`:36-38`).
8. ❌ Mac ↔ Mac sharing (`CHANGELOG.md:61`).
9. ❌ "TLS 1.3 pinning" implied as connect-time certificate pinning — the approved
   wording is `"TLS 1.3 with SHA-256 certificate fingerprint pinning"` (`:45-46`);
   Android code has no explicit TLS-version enforcement (see `pairing-flow.md` §7).

**Approved one-liners (safe to use):** `AirDrop without Apple.` / `Gesture magic across
Android, Windows and Mac.` / `Hand-gesture file sharing over local Wi-Fi.` /
`No cloud, no account required, just a hand gesture.` (`POSITIONING.md:13-16`).

---

## Open questions for you

1. **Which 8 screens** do you want locked as the shortlist? My recommendation is the
   10 beats above, minus beat 2 (fold discovery into beat 1) → see `missing-assets.md`
   §6 for the 8-screen order.
2. **Gujarati on screen** — beats 3/8/9 show Gujarati strings. Keep (bilingual claim)
   or swap to English equivalents?
3. **Voice-over or captions only?** The beat table has caption suggestions; a VO track
   would need recording.
4. **Store badge** in beat 10 — show `"Coming soon on Google Play"` or omit store
   status entirely?
5. **Windows beta tag** — beat 3 shows the Windows app; do you want an explicit
   `(beta)` chip on screen (required if gestures are shown)?
