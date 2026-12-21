# Aavija — Product Hunt Launch Guide

Everything needed to launch Aavija on Product Hunt, ready to paste. Copy and
claims follow [`POSITIONING.md`](POSITIONING.md); sources are listed at the
bottom.

## Live draft status (created 2026-12-12)

- **Launch ID `1357750`** — status `unscheduled` (private, not submitted)
- Editor: <https://www.producthunt.com/posts/aavija/edit>
- Filled in: name, tagline, 495-char description, first comment, free + open
  source + solo maker, topics (Open Source, Privacy, Android + GitHub), 3
  categories, trailer video, maker `preet_patel10`
- Assets attached: thumbnail `box-art-1080x1080` + 5 gallery images (studio
  shot first)
- Assessment: **`no_known_blockers`**
- Still open: pick a `launchDate`, optional shoutouts, optional contest entry,
  then `submit_launch` (two-step: preview → your confirmation)

**Verified via the Product Hunt MCP on 2026-12-12:**

- Account **eligible** to submit, no blockers, daily launch limit 2
- Product link `https://aavija.ponsrischool.in` → **new product** (no existing
  PH product, no draft yet)
- Launch dates: **2026-12-13 → 2027-01-13**, at **00:01 America/Los_Angeles**
- Composer limits: name ≤ 40, tagline ≤ 60, description 6–500, topics ≤ 3,
  categories ≤ 3

---

## 1. Launch copy (paste as-is)

### Name (6 / 40)

```text
Aavija
```

### Tagline — recommended (59 / 60)

```text
AirDrop for everyone — grab & release files by hand gesture
```

Trademark-safe alternative (55 / 60), if we want to avoid the "AirDrop" term
(the Google Play listing avoids it):

```text
Hand-gesture file sharing across Android, Windows & Mac
```

### Description (495 / 500)

```text
Grab a file mid-air, release it on another device. Aavija brings hand-gesture sharing to Android, Windows and Mac over local Wi-Fi — no cloud, no account required. Fists grab, open palms release; transfers run over TLS 1.3 with 6-digit PIN pairing; camera frames stay on-device. Free and open source (MIT), 100% native Swift, Kotlin and C#. Works on macOS 14+, Android 8.0+ and Windows 10 2004+ (gestures beta). Google Play and Microsoft Store: coming soon. Trailer: https://youtu.be/nfew-YIIiWk
```

### First maker comment (HTML: `<p>`, `<ul>`, `<li>`, `<strong>`, `<em>`, `<a>`, `<br>`)

```html
<p>Hi Product Hunt! 👋 I'm Preet, and I built <strong>Aavija (આવી જા)</strong> — the Gujarati phrase for "come here" — because AirDrop only works inside Apple's walled garden.</p>
<p>Aavija does the mid-air magic across ecosystems: <strong>make a fist to grab</strong> a file or screenshot, <strong>open your palm to release</strong> it onto any paired device on the same Wi-Fi. No cloud, no account required — just your camera and your hands.</p>
<ul>
<li><strong>Works across platforms:</strong> Android ↔ macOS ↔ Windows (Mac ↔ Windows pairing is coming soon)</li>
<li><strong>Private by design:</strong> TLS 1.3 with certificate pinning, 6-digit PIN pairing, camera frames processed on-device and never recorded</li>
<li><strong>Open source (MIT):</strong> 100% native — Swift/SwiftUI, Kotlin/Compose, C# WPF. No Flutter, no Electron</li>
</ul>
<p>Grab it at <a href="https://aavija.ponsrischool.in">aavija.ponsrischool.in</a> · <a href="https://github.com/Latestinssan/Aavija">source on GitHub</a> · <a href="https://youtu.be/nfew-YIIiWk">watch the trailer</a>. I'd love your feedback — especially on the gesture flow!</p>
```

### Other fields

| Field | Value |
| --- | --- |
| Website | `https://aavija.ponsrischool.in` |
| Pricing | `free` |
| Open source | `true` (source: `github.com/Latestinssan/Aavija`) |
| Solo maker | `true` |
| Video URL | `https://youtu.be/nfew-YIIiWk` (official trailer) |
| Additional links | `https://github.com/Latestinssan/Aavija` |
| Support email | `latestinssan@icloud.com` |
| Twitter handle | none — do not invent one (Instagram `@latestinssan` is the real channel) |

---

## 2. Topics & categories (IDs verified against PH)

**Topics (max 3) — recommended:**

| Topic | ID |
| --- | --- |
| Open Source | `89` |
| Privacy | `248` |
| Android | `2` |

Alternates if we'd rather emphasize breadth: Productivity `46`, Windows `18`,
Photo sharing `110`.

**Categories (max 3) — recommended:**

| Category | ID |
| --- | --- |
| Productivity | `34` |
| Photo sharing | `110` |
| Security software | `1387` |

---

## 3. Image assets (all exist in the repo)

Staged with `prepare_launch_asset` (PNG/JPEG/WebP/GIF, ≤ 10 MB), then attached
with `update_launch` → `thumbnailAssetId` / `galleryAssetIds`. Three or more
gallery images are recommended.

| Use | File | Size |
| --- | --- | --- |
| **Thumbnail** (square) | `store-shots/out/box-art-1080x1080.png` | 1080×1080 |
| Gallery 1 — OG/share card | `web/share-1200x630.png` | 1200×630 |
| Gallery 2 — feature graphic | `fastlane/metadata/android/en-US/images/featureGraphic.png` | 1024×500 |
| Gallery 3 — vertical poster | `store-shots/out/poster-720x1080.png` | 720×1080 |
| Gallery 4 — app in studio shot | `store-shots/out/01-studio.png` | — |
| Gallery 5 — setup guide | `store-shots/out/04-setup-guide.png` | — |
| Extra phone screenshots | `fastlane/metadata/android/en-US/images/phoneScreenshots/1.png … 7.png` | — |
| App icon (fallback) | `fastlane/metadata/android/en-US/images/icon.png` | 512×512 |

---

## 4. Launch date

- Window: **2026-12-13 → 2027-01-13** (00:01 PT). Availability is a snapshot,
  not a reservation — re-check with `get_launch_context` when scheduling.
- Best days are **Tuesday–Thursday**. 2026-12-13 is a Sunday, so the first
  good candidates are **Tue 2026-12-15** or **Wed 2026-12-16**.
- **Precondition:** cut the v1.2.3 GitHub release first (rebuild Windows/macOS
  binaries yourself) so the site's download links resolve to v1.2.3.

---

## 5. Pre-launch checklist

- [ ] v1.2.3 release binaries rebuilt and GitHub release tagged `v1.2.3`
- [ ] Landing page live at `https://aavija.ponsrischool.in` (✅ deployed)
- [ ] `/privacy` and `/account-deletion` pages live (PH asks for these)
- [ ] `LICENSE` (MIT) in the repo so "open source (MIT)" is verifiable (✅ added)
- [ ] Trailer public/unlisted on YouTube: `https://youtu.be/nfew-YIIiWk`
- [ ] Gallery images staged and attached (section 3) (✅ 6/6 attached)
- [ ] Draft created and reviewed field-by-field (section 1) (✅ launch 1357750)
- [ ] Launch day picked and confirmed with `get_launch_context` — **still open**
- [ ] Optional: invite a hunter (a PH username that showcases the launch)

## 6. Launch-day plan (00:01 PT)

1. Comment with the maker comment above the moment it goes live.
2. Share the PH link on Instagram (`@latestinssan`) and relevant communities —
   ask for feedback, **never ask for votes** (PH policy).
3. Reply to every comment within the first hours; the FAQ answers in section 7
   cover the predictable questions.
4. Post a build-in-public update if anything lands during the day.

## 7. FAQ answers for comment replies (from the live landing page)

- **Do files go through the cloud?** No — direct peer-to-peer over local Wi-Fi,
  encrypted with TLS 1.3 and 6-digit PIN pairing.
- **Do I need an account?** No account required; Google Sign-In is optional and
  only adds your name/photo to the pairing UI.
- **Which OS versions?** Android 8.0+ (API 26), macOS 14.0+, Windows 10
  version 2004 (build 19041)+.
- **Is the Windows app finished?** The Windows client is available; gesture
  detection on Windows is **beta** (MediaPipe sidecar).
- **Does Mac ↔ Windows work?** Not yet — Android ↔ Mac and Android ↔ Windows
  work today; Mac ↔ Windows is coming soon.
- **Is it on Google Play / Microsoft Store?** Both are coming soon — today the
  downloads are the GitHub releases (DMG, APK, MSIX/EXE).
- **Who made it?** Preet Patel (Instagram `@latestinssan`), open source under MIT,
  hosted on the Ponsri School domain.

## 8. Claims rules (non-negotiable)

Follow [`POSITIONING.md`](POSITIONING.md): no latency superlatives, no download
numbers, Windows gestures always marked **beta**, Mac ↔ Windows never claimed,
Play/Store always **coming soon**, "no account required" (never absolute
"no accounts").

---

### Sources

- Landing page (live): `https://aavija.ponsrischool.in/` — hero, features,
  comparison, FAQ
- Google Play listing copy: `docs/play-store/STORE_LISTING_METADATA.md` and
  `fastlane/metadata/android/*/full_description.txt`
- Claims whitelist: `docs/marketing/POSITIONING.md`
- Composer limits, topic/category IDs and eligibility: Product Hunt MCP
  `get_launch_context`, read 2026-12-12
