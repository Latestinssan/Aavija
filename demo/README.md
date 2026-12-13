# Aavija demo scenes (local only — never deployed)

An isolated, animated multi-scene environment that shows **Aavija's real UI**
for recording a ~20-second product demo video. Everything you see is live
production markup/CSS/JS or real app screenshots — nothing is mocked up.

This folder is generated from `web/index.html`. The production file is read
only; `build_demo.py` extracts from it and wraps the copy with demo-only scene
overlays. Nothing here ships: `demo/` lives outside `web/`, so Vercel never
sees it, and the pages carry `noindex, nofollow`.

## Run

```sh
python3 demo/build_demo.py          # regenerate after any web/index.html change
python3 -m http.server 8080 --directory demo
# open http://localhost:8080/?ui=1&lang=en#scene-1
```

Any static server works. Opening `demo/index.html` via `file://` also works
except the `assets/` images may be blocked by some browsers — prefer a server.

## Query parameters

| Param | Effect |
| --- | --- |
| `#scene-1` … `#scene-7` | jump to a scene (hash router) |
| `?animate=true` | entrance animations + per-scene timelines (beats, sim auto-run) |
| `?bg=transparent` | transparent stage for compositing over video (no bg, no particles) |
| `?ui=1` | show the scene picker bar (omit while recording) |
| `?lang=en` | force English (default in demo; production default is Gujarati) |
| `?beat=N` | pin scene 3 to card N (static shot, no cycle) |

Keys while focused: `1`–`7` scenes, `R` replay, `T` toggle transparent bg,
`U` toggle UI bar.

## Scenes

| # | Hash | Shows | Source |
| --- | --- | --- | --- |
| 1 | `#scene-1` | Site header + hero + live sim card | production `#top` section |
| 2 | `#scene-2` | Windows app, full window | `web/aavija-studio-preview.png` |
| 3 | `#scene-3` | 4 UI beats: action buttons → Gesture Eye → window chrome → device discovery | real screenshot crops + `assets/home.png` |
| 4 | `#scene-4` | Comparison table → 4-step architecture (swaps at 6.8 s) | production `#compare` + `#architecture` |
| 5 | `#scene-5` | Desktop widget stack + Android send flow | screenshot crops |
| 6 | `#scene-6` | Three Android screens: pairing PIN → settings → home | `docs/play-store/source-screenshots/` |
| 7 | `#scene-7` | Live gesture simulation, auto-runs at 1.7 s | production `#demo` + `runSimulation()` |

## Files

| File | What | Edit? |
| --- | --- | --- |
| `build_demo.py` | generator — extracts from `web/index.html` | yes (demo-only) |
| `index.html` | **generated** — production markup + scene overlays | no, rerun build |
| `demo.css` | **generated** — production `<style>` block | no, rerun build |
| `demo.js` | **generated** — byte-faithful copy of production script | no, rerun build |
| `scenes.css` | demo-only scene visibility, layout, crops, animations | yes |
| `scenes.js` | demo-only hash router, staggers, English shims | yes |
| `assets/` | Android screenshots copied at build time | via build script |

Demo-only behaviour lives entirely in `scenes.css` / `scenes.js`:
scene visibility rules, entrance staggers, the `?lang=en` shims for strings
production hardcodes in Gujarati (sim panel + architecture badges), and the
`setLanguage` wrapper that keeps those shims in sync when the production
language buttons are clicked.

## Recording settings

- Viewport **1920×1080**, DPR 1 (stage is a fixed 1920×1080 canvas scaled to
  fit — at exactly 1080p the scale factor is 1.0 and text is pixel-sharp).
- **60 fps** capture; entrance transitions are 0.5–0.75 s so they read
  cleanly at 60 fps.
- Record with `?animate=true`, no `?ui=1`, no `?beat=`.
- Suggested timing: ~3 s per scene, ~2.5 s for scene 3's beat cycle start,
  scene 4's table→steps swap fires at 6.8 s, scene 7's sim auto-runs at 1.7 s.
- `?bg=transparent` when compositing over a dark background video; the stage
  background, particles and glow are removed.

## Guarantees

- No scrollbars in any scene (`overflow: hidden` + fixed stage).
- No real user data: all screenshot crops come from production assets with
  privacy redactions already baked in, or from Play-store prepared shots.
  Never use anything from `store-shots/raw/`.
- Production code untouched: `git diff web/` stays empty after a build.
