# Aavija — Design Tokens (research)

Read-only inventory of colors, gradients, radii, typography, spacing and motion,
gathered from the live source. Every value is quoted with `file:line`. Nothing here
is invented; where a token class does not exist, it says **NOT FOUND**.

Use this file to keep any demo/mock screen visually identical to the real apps.

---

## 1. Shared brand palette (cross-platform)

The same core accents recur on all four surfaces:

| Token | Hex | Android | macOS | Windows | Web |
|---|---|---|---|---|---|
| Primary cyan | `#00E5FF` | `AavijaTheme.kt:70` `primary` | HUD accent `GestureEyeHUD.swift:344` (`0.30,0.84,1.00`) | `App.xaml:12` `CyanGlowColor` | `index.html:171` `brand.cyan` |
| Blue / azure | `#38BDF8` | `AavijaTheme.kt:73` `accentCyan` | — | `App.xaml:13` `AzureColor` | `index.html:172` `brand.blue` = `#0066FF` |
| Violet | `#7C4DFF` | `AavijaTheme.kt:71` `secondary` = `#8B5CF6` | sharing accent `GestureEyeHUD.swift:350` | `App.xaml:14` `VioletGlowColor` | `index.html:173` `brand.purple` |
| Emerald / success | `#10B981` | `AavijaTheme.kt:75` | success `GestureEyeHUD.swift:352` | `App.xaml:15` `EmeraldColor` | — |
| Amber / warning | `#F59E0B` | `AavijaTheme.kt:76` | closed-lid `GestureEyeHUD.swift:346` (`0.38,0.60,1.00`) | `App.xaml:16` `AmberColor` | — |
| Crimson / error | `#EF4444` | `AavijaTheme.kt:77` | failure `GestureEyeHUD.swift:354` | `App.xaml:17` `CrimsonColor` | — |
| Text primary | `#F8FAFC` | `AavijaTheme.kt:67` | — | `App.xaml:18` `TextPrimaryColor` | `index.html:221` body `#F8FAFD` |
| Text secondary | `#94A3B8` | `AavijaTheme.kt:68` | — | `App.xaml:19` `TextSecondaryColor` | `:root` `--text-muted: #94a3b8` (`index.html:206`) |
| Text tertiary | `#64748B` | `AavijaTheme.kt:69` | — | `App.xaml:20` `TextMutedColor` | `--text-dim: #64748b` (`index.html:207`) |
| Background deep | `#080B11` | `AavijaTheme.kt:61` `bgTop` | — | `App.xaml:9` `BgDeepColor` = `#060913` | `--bg-dark: #080B11` (`index.html:205`), `<meta theme-color>` `:12` |

The site header (`web/index.html:220`) sets `body { background-color: #080B11; color: #F8FAFD; }`.

---

## 2. Android — `android/app/src/main/java/com/aartiq/aavija/AavijaTheme.kt`

### 2.1 Dark palette `DarkAavijaColors` (`:60-79`)

```kotlin
bgTop = Color(0xFF080B11)                 bgBottom = Color(0xFF0F1522)
surface = Color(0xCC131926)               surfaceElevated = Color(0xD91A2335)
surfaceBorder = Color(0x26FFFFFF)         surfaceBorderHighlight = Color(0x5900E5FF)
textPrimary = Color(0xFFF8FAFC)           textSecondary = Color(0xFF94A3B8)
textTertiary = Color(0xFF64748B)          primary = Color(0xFF00E5FF)
primaryVariant = Color(0xFF0284C7)        secondary = Color(0xFF8B5CF6)
accentCyan = Color(0xFF38BDF8)            accentPurple = Color(0xFFA855F7)
statusSuccess = Color(0xFF10B981)         statusWarning = Color(0xFFF59E0B)
statusError = Color(0xFFEF4444)           isDark = true
```

### 2.2 Light palette `LightAavijaColors` (`:81-100`)

```kotlin
bgTop = Color(0xFFF8FAFD)                 bgBottom = Color(0xFFEEF2F8)
surface = Color(0xE6FFFFFF)               surfaceElevated = Color(0xE6F1F5F9)
surfaceBorder = Color(0x33000000)         surfaceBorderHighlight = Color(0x660284C7)
textPrimary = Color(0xFF0F172A)           textSecondary = Color(0xFF475569)
textTertiary = Color(0xFF94A3B8)          primary = Color(0xFF0284C7)
primaryVariant = Color(0xFF0369A1)        secondary = Color(0xFF6366F1)
accentCyan = Color(0xFF0EA5E9)            accentPurple = Color(0xFF7C3AED)
statusSuccess = Color(0xFF059669)         statusWarning = Color(0xFFD97706)
statusError = Color(0xFFDC2626)           isDark = false
```

- CompositionLocals: `LocalAavijaColors` (default Dark), `LocalThemeMode` (default DARK) — `:102-103`.
- Theme modes cycle `SYSTEM → DARK → LIGHT` — `:17-27`.
- Every color token animates with `animateColorAsState(..., tween(300))` — `:120-128`.
- Material mapping `:142-164`: `onPrimary = Color.Black` (dark) / `Color.White` (light), `onSecondary = Color.White`.

### 2.3 Gradients (`AavijaTheme.kt:50-57`)

```kotlin
val bgGradient: Brush get() = Brush.verticalGradient(listOf(bgTop, bgBottom))
val cardGradient: Brush get() = Brush.linearGradient(listOf(surfaceElevated, surface))
val activeGlowBrush: Brush get() = Brush.linearGradient(listOf(primary, secondary))
```

### 2.4 Onboarding palette (`StartupGuideSheet.kt:145-150`)

```
pad = 24.dp, deep = Color(0xFF04101C), sea = Color(0xFF12495A),
cyan = Color(0xFF6FE0F2), ice = Color(0xFFEAF6FB), mist = Color(0xFF93B4C2)
```

`CinematicBackdrop` (`:1246-1462`): sea gradient `0xFF12495A → 0xFF04101C` (`:1311`);
glow blobs `0xFF1FB6C9`, `0xFF3B5BDB`, `0xFF17A589` (`:1332,1342,1352`);
210 particles in `0xFFBEAAFF` / `0xFF6FE0F2` (`:1362,1376,1378`); rings `0xFF6FE0F2`,
tick `0xFFEAF6FB` (`:1395,1404`); light core `0xFFEAF6FB`/`0xFF6FE0F2` (`:1419-1420`).

### 2.5 Typography — **FontFamily NOT FOUND**

No `FontFamily`/`typeface`/`fontFamily` anywhere in `android/` — all text uses the
default system font with inline `sp` sizes and weights. Representative tokens:

| Element | Style | Ref |
|---|---|---|
| Onboarding headline | `30.sp` / `32.sp` Bold | `StartupGuideSheet.kt:930` |
| Onboarding subtitle | `16.sp`, lineHeight `23.sp` | `StartupGuideSheet.kt:938-939` |
| Caption button label | `16.sp` Bold, height `54.dp`, radius `27.dp`, shadow `12.dp` | `StartupGuideSheet.kt:944-964` |
| Home intro | `27.sp`/`32sp` Bold | `MainActivity.kt:1014-1016` |
| Section eyebrow | `10.sp` Bold, letterSpacing `1.2sp` | `MainActivity.kt:1038-1041` |
| Section title | `19.sp` Bold | `MainActivity.kt:1047` |
| Section detail | `12.sp`, lineHeight `17sp` | `MainActivity.kt:1054-1055` |
| Settings row title | `13.sp` SemiBold/Bold; subtitle `11.sp`, lineHeight `15.sp` | `SettingsSheet.kt:1248-1258` |
| PIN display | `30.sp` Black, letterSpacing `8sp` | `MainActivity.kt:2394-2397` |

### 2.6 Corner radii (dp)

| Radius | Used for | Ref |
|---|---|---|
| `32.dp` | bottom sheets | `SettingsSheet.kt:238`, `StartupGuideSheet.kt:1502`, `GeminiSheet.kt:116` |
| `27.dp` | onboarding primary button | `StartupGuideSheet.kt:947` |
| `24.dp` | large cards | `UnifiedDevicesCard.kt:101`, `MainActivity.kt:1313,1493,1927` |
| `22.dp` | quick-share card, search field | `MainActivity.kt:1071,1227` |
| `20.dp` | settings sections | `SettingsSheet.kt:1148`, `MainActivity.kt:2022` |
| `18.dp` | blackout card, secondary buttons | `MainActivity.kt:1138,1748`, `StartupGuideSheet.kt:1035` |
| `16.dp` | device rows, photo buttons | `UnifiedDevicesCard.kt:205`, `PhotoViewer.kt:413` |
| `14.dp` | status pills, search | `MainActivity.kt:1671`, `SettingsSheet.kt:316` |
| `12.dp` | badges | `MainActivity.kt:1152` |
| `10.dp` | count badges | `UnifiedDevicesCard.kt:322` |
| `3.dp` | onboarding progress segments | `StartupGuideSheet.kt:574` |

### 2.7 Spacing

- Onboarding outer padding `horizontal = 28.dp` (`StartupGuideSheet.kt:423,924`), caption bottom `26.dp` (`:925`), top bar `20.dp`/`16.dp` (`:556`).
- Home column `horizontal = 20.dp`, `top = 32.dp`, `bottom = 24.dp` (`MainActivity.kt:682-683`).
- Card padding `20.dp` (`UnifiedDevicesCard.kt:109`); settings content `spacedBy(16.dp)` (`SettingsSheet.kt:335`); sheet padding `24.dp` (`:245`).

### 2.8 Motion

| Animation | Value | Ref |
|---|---|---|
| Splash auto-dismiss | `delay(reduceMotion ? 900L : 2400L)` | `SplashScreen.kt:50` |
| Splash entrance | `tween(1800, delayMillis=250, FastOutSlowInEasing)`, start scale `0.90f`, shift `26f` | `SplashScreen.kt:57-70` |
| System splash | `windowSplashScreenAnimationDuration = 350`; bg `#FFFFFF` / `#080B11` | `res/values/themes.xml:7,10-11` |
| Onboarding crossfade | `tween(420, FastOutSlowInEasing)` | `StartupGuideSheet.kt:414` |
| Word reveal | `delay(110)`/word + `tween(520, FastOutSlowInEasing)` | `StartupGuideSheet.kt:1175-1191` |
| Subtitle | `delay(360)` + `tween(700)` | `StartupGuideSheet.kt:1221-1227` |
| Guide button entrance | `tween(1600, delay 300)` + spring `damping 0.80 / stiffness 160` | `StartupGuideSheet.kt:608-627` |
| Backdrop orb loop | `tween(18_000, LinearEasing)` | `StartupGuideSheet.kt:1262` |
| Backdrop burst / palm | `tween(950, FastOutSlowInEasing)` / `tween(220)` | `StartupGuideSheet.kt:1274-1278` |
| Home aurora drift | `tween(8_000, FastOutSlowInEasing, Reverse)` | `MainActivity.kt:948` |
| Discoverability pulse | `tween(1_200, FastOutSlowInEasing, Reverse)` | `MainActivity.kt:1219` |
| Radar sweep / pulse | `tween(4000, LinearEasing)` / `tween(1200, LinearEasing, Reverse)` | `UnifiedDevicesCard.kt:83,93` |
| Transfer orb enter | `fadeIn(tween(220))` + spring `damping 0.68 / StiffnessMediumLow`; exit `fadeOut(tween(260))` | `TransferAnimation.kt:64-70` |
| Transfer orb spins | `tween(3_000)` / `tween(2_400)` Linear; pulse `tween(900)`; ripple `tween(1_500)`; shimmer `tween(2_200)` | `TransferAnimation.kt:84-222` |
| Photo viewer backdrop / entrance | `tween(200)` / spring `damping 0.80, StiffnessMediumLow` | `PhotoViewer.kt:173,164-167` |
| Photo arrival words | delay `1100` ms, word `tween(520)`, overall `tween(700)` | `PhotoViewer.kt:139,550-576` |
| Blackout hint | `fadeIn(tween(180))` / `fadeOut(tween(400))`, auto-hide `delay(2500)` | `MainActivity.kt:606-611` |

Reduced motion is respected via `!ValueAnimator.areAnimatorsEnabled()`
(`SplashScreen.kt:45`, `StartupGuideSheet.kt:152`, `PhotoViewer.kt:131`).

**Backdrop blur:** `AavijaGlass.kt:10-16` — `dev.chrisbanes.haze` via `Modifier.aavijaBackdropBlur()`.

---

## 3. macOS — SwiftUI (RGB triples as written in code)

### 3.1 Palette / accents

| Token | Hex (derived) | Ref |
|---|---|---|
| Eye open | `#4DD7FF` (`0.30,0.84,1.00`) | `GestureEyeHUD.swift:344` |
| Eye closed | `#6199FF` (`0.38,0.60,1.00`) | `GestureEyeHUD.swift:346` |
| Eye capturing | `#2EF5E0` (`0.18,0.96,0.88`) | `GestureEyeHUD.swift:348` |
| Eye sharing | `#A078FF` (`0.63,0.47,1.00`) | `GestureEyeHUD.swift:350` |
| Eye success | `#52F29C` (`0.32,0.95,0.61`) | `GestureEyeHUD.swift:352` |
| Eye failure | `#FF8F4D` (`1.00,0.56,0.30`) | `GestureEyeHUD.swift:354` |
| Iris dark inner | `#0A172E` (`0.04,0.09,0.18`) | `GestureEyeHUD.swift:491` |
| Sclera gradient | `#FDFFFF → #CCE9FC → #F5FCFF` | `GestureEyeHUD.swift:426-428` |
| Check badge | `#1FC073` (`0.12,0.75,0.45`) | `GestureEyeHUD.swift:551` |
| Setup guide card | `#051421` @0.78 + `.cyan` @0.24 stroke | `ContentView.swift:368-369` |
| Setup guide button tint | `#2EB8D1` (`0.18,0.72,0.82`) | `ContentView.swift:363` |
| Setup guide radial bg | `#1F8FA8` @0.48 → `#050F1C` | `ContentView.swift:342` |
| Orb backdrop | `#124A59` @0.72 → `#050F1C` @0.96 | `TransferOrbView.swift:21-22` |
| Orb particles | `#80D9FF` (`0.50,0.85,1.0`) | `TransferOrbView.swift:37` |
| Orb ring gradient | `#29B5F5 → #7D4DFF → #26C7D9 → #29B5F5` | `TransferOrbView.swift:49-52` |
| Orb title gradient | `#33E6FF → white → #B366FF` | `TransferOrbView.swift:75-77` |
| Aurora blobs | `#24B8FF`, `#9547FF`, `#1AEBC7`, `#F55CB8` | `LiquidGlassCapture.swift:105-108` |

### 3.2 Corner radii

- Eye HUD card `26` (continuous) — `GestureEyeHUD.swift:242,301,597,603`
- Camera preview `8` — `ContentView.swift:192`
- Setup guide card `16` — `ContentView.swift:368-369`

### 3.3 Fonts

| Element | Style | Ref |
|---|---|---|
| HUD title | `.system(size: 15, weight: .black, design: .rounded)` | `GestureEyeHUD.swift:266` |
| Phase title | `.system(size: 12.5, weight: .semibold, design: .rounded)` | `GestureEyeHUD.swift:281` |
| Phase detail | `.system(size: 10.5, weight: .medium, design: .rounded)` | `GestureEyeHUD.swift:287` |
| PIN | `.system(size: 32, weight: .bold, design: .monospaced)` + `.kerning(4)` | `ContentView.swift:92-93` |
| Guide headline | `.system(size: 19, weight: .bold, design: .rounded)` | `ContentView.swift:354` |
| Orb title | `.system(size: 26, weight: .black, design: .rounded)` | `TransferOrbView.swift:71` |
| Section label | `.system(size: 9, weight: .bold)` + `.tracking(0.5)` | `ContentView.swift:244-246` |

### 3.4 Motion

| Animation | Value | Ref |
|---|---|---|
| HUD entrance | `.spring(response: 0.38, dampingFraction: 0.78)` | `GestureEyeHUD.swift:233` |
| Eye squash | `.spring(response: 0.42, dampingFraction: 0.72)` | `GestureEyeHUD.swift:463` |
| Blink | interval `2.7…4.5 s`; close `.easeIn(0.09)`, hold `115 ms`, open `.easeOut(0.17)` | `GestureEyeHUD.swift:471-477` |
| HUD dismiss | fade `0.22 s` after `300 ms` delay, `240 ms` before `orderOut` | `GestureEyeHUD.swift:149-157` |
| Auto-hide timings | release `2.4 s`, ready `2.2 s`, delivered `2.5 s`, failure `3.4 s` | `GestureEyeHUD.swift:53,71,84,91` |
| Eye frame rate | 30 fps (`minimumInterval: 1.0 / 30.0`) | `GestureEyeHUD.swift:248` |
| Orb overlay | `.spring(response: 0.35, dampingFraction: 0.68)`; `.scale(0.70)+opacity` | `ContentView.swift:319-323` |
| Orb loop | `2.2 s` linear spin, `0.8 s` easeInOut pulse, `1.3 s` easeOut burst | `TransferOrbView.swift:94-102` |
| Capture effect | `0.32 s` in, `0.62 s` flash-out, `850 ms` bloom, `0.50 s` fade, `520 ms` tail | `LiquidGlassCapture.swift:50-97` |
| Guide particle drift | `.easeInOut(duration: 4).repeatForever(autoreverses: true)` | `ContentView.swift:352` |
| Heartbeat | `3 s` (4 s timeout); gesture mode `1.5 s` | `Connector.swift:308-319` |

---

## 4. Windows — WPF/XAML

### 4.1 Palette (`windows/AavijaWindows/App.xaml:8-20`, "Aavija Obsidian + Aurora Palette")

| Key | Hex |
|---|---|
| `BgDeepColor` | `#060913` |
| `BgPanelColor` | `#0B1120` |
| `CardBgColor` | `#CC0F172A` |
| `CardBorderColor` | `#1E2B45` |
| `CyanGlowColor` | `#00E5FF` |
| `AzureColor` | `#38BDF8` |
| `VioletGlowColor` | `#7C4DFF` |
| `EmeraldColor` | `#10B981` |
| `AmberColor` | `#F59E0B` |
| `CrimsonColor` | `#EF4444` |
| `TextPrimaryColor` | `#F8FAFC` |
| `TextSecondaryColor` | `#94A3B8` |
| `TextMutedColor` | `#64748B` |

### 4.2 Gradients

- `AuroraGradientBrush` (`App.xaml:36-40`): `#00E5FF @0.0 → #38BDF8 @0.5 → #7C4DFF @1.0` (diagonal 0,0→1,1).
- `CyanActionBrush` (`App.xaml:42-45`): `#00E5FF → #0EA5E9` (horizontal).
- Window aurora glows (`MainWindow.xaml:141-157`): `#2200E5FF→#0000E5FF`, `#221FB6C9→#001FB6C9`.
- Guide hero radial (`MainWindow.xaml:909`): `#886FE0F2 → #0012495A`.
- Transfer orb ring (`TransferOrbOverlay.xaml:54-56`): `#00E5FF`, `#7C4DFF`, `#22D3EE`; core radial `#FFFFFF → #99ECFF → #00E5FF` (`:68-70`); particles `#00E5FF`, `#7C4DFF`, `#38BDF8`, `#A78BFA` (`:41-44`).

### 4.3 Corner radii

| Radius | Element | Ref |
|---|---|---|
| `16` | window shell / chrome / drop zone | `MainWindow.xaml:138,23,407` |
| `14` | `GlassCardStyle` | `App.xaml:57` |
| `12` / `9` | toggle track / thumb | `App.xaml:254,260` |
| `10` | buttons, nav rail | `App.xaml:75,112,181` |
| `9` | text box | `App.xaml:297` |
| `8` | segmented control | `App.xaml:227` |
| `7` | caption buttons | `App.xaml:151` |
| `26` / `17` | HUD pill / eye ring | `FloatingHudWindow.xaml:18,33` |
| `22` / `16` | orb card / outer | `TransferOrbOverlay.xaml:31,24` |
| `6` | PIN badge | `MainWindow.xaml:179` |
| `3` | scrollbar thumb | `App.xaml:328` |

### 4.4 Fonts

- Default: `Segoe UI Variable Text, Segoe UI, sans-serif` (`App.xaml:49`).
- Primary button `13` SemiBold (`App.xaml:66`); secondary `12.5` Medium (`:100`); nav `13` Medium (`:169`).
- PIN display `36` Bold `Consolas` (`MainWindow.xaml:562`); headings `21` Bold.
- HUD phase `12.5` SemiBold / detail `11` (`FloatingHudWindow.xaml:60,65`).
- Orb Gujarati title `24` Bold (`TransferOrbOverlay.xaml:79`).

### 4.5 Opacity / state + motion

- Primary button hover `0.90`, pressed `0.76`, disabled `0.38` (`App.xaml:81-87`).
- Secondary hover bg `#1C2B4A` + border `#00E5FF`, pressed `#0F172A` (`App.xaml:118-122`).
- Danger `#2A1219` / `#5C2230` / `#FCA5A5` (`App.xaml:135-137`).
- Nav checked bg `#15243D` border `#254266` (`MainWindow.xaml:202-203`); segmented checked bg `#1D3354` fg `#00E5FF` (`:236-237`).
- Toggle on track `#0A3A4A`, border/thumb `#00E5FF` (`App.xaml:267-270`).
- Guide particle animation `TimeSpan.FromSeconds(4)` AutoReverse forever (`MainWindow.xaml.cs:378-382`).
- HUD auto-hide `2.6 s` (`FloatingHudWindow.xaml.cs:25`); HUD pill bg `#EB090F1E`, shadow blur `16` depth `3` opacity `0.55` (`FloatingHudWindow.xaml:14-22`).
- HUD accent colors: default `#00E5FF`, Closed `#F59E0B`, Capturing `#38BDF8`, Sharing `#7C4DFF`, Success `#10B981`, Failure `#EF4444` (`FloatingHudWindow.xaml.cs:39-47`).
- Orb storyboard: ring rotate `1.9 s`, outer orbit `3.2 s`, core scale `0.90→1.10` `0.75 s` AutoReverse, all Forever (`TransferOrbOverlay.xaml:9-19`).
- Orb overlay backdrop `#C8040710`, card `#E80D1528` (`TransferOrbOverlay.xaml:24-32`).

---

## 5. Web — `web/index.html`

### 5.1 Google Fonts (`index.html:151-154`)

`Noto Sans+Gujarati:wght@400;500;600;700;800;900`, `Outfit:wght@400;500;600;700;800;900`,
`Plus+Jakarta+Sans:wght@400;500;600;700;800`, `display=swap`.

### 5.2 Tailwind config (`index.html:158-195`)

- fontFamily: `gujarati`/`sans` = `"Noto Sans Gujarati", "Plus Jakarta Sans", sans-serif`; `display` = `"Outfit", "Noto Sans Gujarati", sans-serif` (`:164-166`).
- colors: `brand.cyan #00E5FF`, `brand.blue #0066FF`, `brand.purple #7C4DFF`, `brand.dark #080B11`, `brand.card #0F1623`, `brand.border rgba(255,255,255,0.08)` (`:170-175`).
- animations: `glow-pulse: glowPulse 4s ease-in-out infinite`, `float: float 6s ease-in-out infinite`, `shimmer: shimmer 2.5s linear infinite` (`:179-181`).
- keyframes (`:184-194`): `glowPulse` opacity `.4↔.8`, scale `1↔1.05`; `float translateY(0 → -12px)`; `shimmer backgroundPosition -200% 0 → 200% 0`.

### 5.3 `:root` (`index.html:203-217`)

```css
--font-display: 'Outfit', 'Noto Sans Gujarati', sans-serif;
--bg-dark: #080B11;
--text-muted: #94a3b8;
--text-dim: #64748b;
--border-subtle: rgba(255, 255, 255, 0.08);
--radius-lg: 24px;  --radius-md: 14px;  --radius-sm: 8px;  --radius-full: 9999px;
--transition-smooth: all 0.3s cubic-bezier(0.4, 0, 0.2, 1);
--transition-fast: all 0.15s ease;
--ig-grad: linear-gradient(45deg, #f09433 0%, #e6683c 25%, #dc2743 50%, #cc2366 75%, #bc1888 100%);
--ig-glow: rgba(220, 39, 67, 0.4);
```

### 5.4 Surfaces & text

- `body` bg `#080B11`, color `#F8FAFD`, font `Noto Sans Gujarati, Plus Jakarta Sans` (`:220-222`).
- `.glass-card` bg `rgba(15,22,35,0.72)`, `backdrop-filter: blur(16px)`, border `1px rgba(255,255,255,0.09)` (`:226-229`).
- Hover: `border-color rgba(0,229,255,0.35)`, `box-shadow: 0 12px 40px -10px rgba(0,229,255,0.15)` (`:232-233`).
- `.custom-gradient-text`: `linear-gradient(135deg, #FFFFFF 20%, #00E5FF 60%, #9D4EDD 100%)` (`:236`).
- `.section-kicker` color `#ff3366` (`:262`); `.section-title` `clamp(2rem,3.8vw,3rem)` weight `800`, letterSpacing `-1px` (`:270`).
- Focus: `outline: 2px solid #00E5FF; outline-offset: 3px; border-radius: 8px` (`:683`).

### 5.5 FX layer (`index.html:565-691`)

- Title shine gradient `linear-gradient(100deg,#fff 4%,#00E5FF 28%,#7C8CFF 50%,#9D4EDD 72%,#fff 96%)`, `fxShine 8s ease-in-out infinite alternate` (`:573-575`).
- Reveal transition `opacity/filter/transform 1s cubic-bezier(.22,.8,.25,1) var(--d,0ms)` (`:585-588`); start states `blur(14px) translateY(26px)` etc. (`:590-596`).
- Word stagger `.9s cubic-bezier(.22,.8,.25,1) calc(var(--d) + var(--i)*85ms)` (`:598-600`).
- Progress bar `linear-gradient(90deg,#00E5FF,#7C4DFF,#ff3366)`, glow `0 0 14px rgba(0,229,255,.7)`, height `3px` (`:606`).
- Grid lines `rgba(255,255,255,.035)`, size `64px`, `fxGridDrift 40s linear infinite` (`:608-612`).
- `#fxGlow` radial `rgba(0,229,255,.12) → rgba(124,77,255,.06) 40% → transparent 68%`, 620×620 (`:615`).
- Aurora `conic-gradient(from 0deg,#00E5FF,#0066FF,#7C4DFF,#ff3366 70%,#00E5FF)`, `blur(90px)`, `opacity .34`, `fxSpin360 32s linear infinite` (`:618`).
- Header scrolled: `rgba(8,11,17,.62)` + `blur(18px) saturate(160%)`, shadow `0 18px 50px -18px rgba(0,229,255,.28)`, radius `22px` (`:622-626`).
- Nav underline `linear-gradient(90deg,#00E5FF,#7C4DFF)`, `.35s cubic-bezier(.22,.8,.25,1)` (`:629`).
- Card spotlight `radial-gradient(420px circle at var(--mx) var(--my), rgba(0,229,255,.12), transparent 46%)` (`:636`).
- Card rim `conic-gradient(from var(--fx-a), transparent 0 58%, rgba(0,229,255,.95) 76%, rgba(124,77,255,.95) 90%, transparent 100%)`, `fxRim 6s linear infinite` (`:639-642`).
- Button shine `linear-gradient(105deg, transparent 36%, rgba(255,255,255,.38) 50%, transparent 64%)`, `.8s cubic-bezier(.22,.8,.25,1)` (`:650`).
- Beam `linear-gradient(90deg,transparent,#00E5FF,#7C4DFF,transparent)`, glow `0 0 16px #00E5FF`, `fxBeam 1.4s linear infinite` (`:657-658`).
- Chip: radius `999px`, `700 .82rem/1 Outfit`, `rgba(255,255,255,.06)` bg, border `rgba(255,255,255,.17)`, `fxFloat 7s` amplitude `translate:0 -16px` (`:663-670`).
- `fxPing 3s ease-out infinite` with delays `.55s/1.1s/1.65s` for the 4 architecture badges (`:673-677`).
- FAQ open `fxFaq .5s cubic-bezier(.22,.8,.25,1)` (`:678-679`).
- `prefers-reduced-motion: reduce` disables everything (`:686-691`).

`web/docs.html:57-68`: sidebar links `#94a3b8` hover `#22d3ee`; `h2 1.5rem/700`, `h3 1.125rem/600`; text `#cbd5e1`; `code` bg `#1e293b` radius `4px`; `pre` bg `#0f172a` radius `8px`; `summary` color `#22d3ee`.

---

## 6. Cross-platform summary (for the demo)

- **Backgrounds:** near-black blue `#080B11` (web/Android) / `#060913` (Windows) / deep teal-black `#04101C` (Android onboarding).
- **Primary accent:** cyan `#00E5FF` everywhere; secondary violet `#7C4DFF`; azure `#38BDF8`.
- **Success/warn/error:** `#10B981` / `#F59E0B` / `#EF4444` on all platforms.
- **Radii:** sheets `32`, cards `24/22/20`, rows `16`, pills `14`, badges `10-12`; web `24/14/8`; Windows `16/14/10/8`.
- **Type:** Outfit + Noto Sans Gujarati (web); system default (Android — no custom font family); SF rounded (macOS); Segoe UI Variable (Windows); Consolas for PINs (Windows), monospaced SF (macOS).
- **Motion:** 300 ms color transitions (Android), 0.3 s `cubic-bezier(0.4,0,0.2,1)` (web), spring `0.35-0.42` responses (macOS), 1.9-3.2 s infinite storyboard loops (Windows orb).
- **Glass:** Android haze blur (`AavijaGlass.kt:10-16`); web `backdrop-filter: blur(16px)`; Windows `CardBgColor #CC0F172A` (alpha card); macOS `.opacity(0.78)` fill.
