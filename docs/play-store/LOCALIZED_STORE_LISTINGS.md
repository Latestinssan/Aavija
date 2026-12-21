# Aavija — Language-Based Store Listings & CSV Files

Google Play Store listings have been generated for **8 locales**, validated against Google Play's strict character limits (`title ≤ 30`, `short_description ≤ 80`, `full_description ≤ 4000`, `changelog ≤ 500`), and stored in both **Fastlane Supply** format and **CSV** format.

---

## 1. CSV Files Included (`docs/play-store/csv/`)

| File | Purpose |
| :--- | :--- |
| `store_listing_translations.csv` | Complete localized **App Name**, **Short Description**, **Full Description**, and **What's New (`v1.2.3`)** with character counts across all 8 languages. |
| `release_notes_by_language.csv` | Per-language release notes for `versionCode = 10` (`v1.2.3`), including ready-to-paste `<locale>...</locale>` Play Console XML blocks. |
| `closed_testing_testers_template.csv` | Play Console Closed Testing email list import CSV (`Email` column, 15 placeholder rows — replace with your 12+ real tester Gmail addresses and upload under **Closed testing → Testers → Import CSV**). |
| `play_console_launch_checklist.csv` | Trackable end-to-end Play Console release & compliance checklist. |

---

## 2. Supported Store Listing Locales (`fastlane/metadata/android/`)

| Locale | Language | Title (≤30) | Short Desc (≤80) | Full Desc (≤4000) | Changelog v4 (≤500) |
| :--- | :--- | :---: | :---: | :---: | :---: |
| `en-US` | English (United States) | 27 | 49 | 1731 | 417 |
| `en-IN` | English (India) | 27 | 49 | 1487 | 357 |
| `gu` | Gujarati (ગુજરાતી) | 28 | 49 | 1106 | 309 |
| `hi-IN` | Hindi (हिन्दी) | 26 | 58 | 1166 | 289 |
| `es-ES` | Spanish (Español) | 29 | 60 | 1373 | 334 |
| `fr-FR` | French (Français) | 27 | 60 | 1308 | 324 |
| `de-DE` | German (Deutsch) | 29 | 60 | 1258 | 332 |
| `ja-JP` | Japanese (日本語) | 17 | 30 | 644 | 178 |

Each locale folder under `fastlane/metadata/android/<locale>/` contains:
- `title.txt`
- `short_description.txt`
- `full_description.txt`
- `changelogs/4.txt`

---

## 3. How to Use in Google Play Console

1. **Manual / Copy-Paste:** Open `docs/play-store/csv/store_listing_translations.csv` in Google Sheets or Excel, add each language under **Grow users → Store presence → Main store listing → Manage translations**, and paste `App Name`, `Short Description`, and `Full Description`.
2. **Closed Testing Testers Import:** Replace the placeholder addresses in `docs/play-store/csv/closed_testing_testers_template.csv` with at least **12–20 tester Google account emails** and import directly in **Closed testing → Testers → Create email list → Upload CSV**.
3. **Release Notes:** Paste the full `<en-US>...</en-US>...` XML block from `RELEASE_NOTES_MULTILINGUAL.md` directly into Play Console's **Release notes** editor.
4. **Fastlane Supply Automation (Optional):** Once you configure a Google Play Console service account JSON key, you can sync all 8 languages and release notes via `fastlane supply`.
