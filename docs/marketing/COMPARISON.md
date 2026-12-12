# Aavija — Comparison (source for the site's #compare section)

Rules: only claim what Aavija's code backs; credit competitors where they are
equal; never trash anyone. "—" means Aavija makes no claim about that cell.

| Feature | Aavija | AirDrop | Quick Share | LocalSend |
| --- | :---: | :---: | :---: | :---: |
| Hand-gesture GRAB / RELEASE transfer | ✅ | — | — | — |
| Android + Windows + macOS in one app | ✅ \* | ❌ | ❌ | ✅ |
| Works without an account | ✅ | ✅ | ✅ | ✅ |
| No cloud — direct peer-to-peer | ✅ | ✅ | ✅ | ✅ |
| TLS 1.3 + certificate fingerprint pinning | ✅ | — | — | — |
| Open source (MIT) | ✅ | ❌ | ❌ | ✅ |
| Gujarati UI | ✅ | — | — | — |

\* Mac ↔ Windows pairing is not available yet — always annotate it.

## Why each competitor row says what it says

- **AirDrop** — Apple-only (no Android/Windows client), proprietary. It does
  not require an account and is direct peer-to-peer, so those rows get ✅.
- **Quick Share** (Google) — Android + Windows, no account required, local
  peer-to-peer, but proprietary and not on macOS.
- **LocalSend** — open source and cross-platform including macOS, so it gets
  ✅ on those rows. We make no claim about its transport crypto (—).

## One-line summaries (English)

- vs AirDrop: "AirDrop only talks to Apple hardware — Aavija talks to Android,
  Windows and Mac, and it's open source."
- vs Quick Share: "Quick Share is Android-ecosystem; Aavija adds macOS, hand
  gestures, a Gujarati UI and an open codebase."
- vs LocalSend: "LocalSend is a great open-source button-based sender; Aavija
  adds mid-air hand gestures, screen/app capture and fingerprint-pinned
  TLS 1.3 — pick your input style."
