#!/usr/bin/env python3
"""Build the isolated demo folder from the production landing page.

Extracts (never modifies) from ../web/index.html:
  - Google Fonts links
  - Tailwind CDN + inline tailwind.config
  - the full production <style> block        -> demo.css
  - the full production <body> inner markup   -> index.html (inside #stage)
  - the full production main <script>         -> demo.js
then wraps them with demo-only scene overlays, scenes.css and scenes.js.

Run:  python3 demo/build_demo.py
"""
from pathlib import Path
import re
import shutil

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "web" / "index.html"
OUT = Path(__file__).resolve().parent

src = SRC.read_text(encoding="utf-8")

# --- fonts -----------------------------------------------------------------
f0 = src.find('<link rel="preconnect" href="https://fonts.googleapis.com">')
f1 = src.find('rel="stylesheet">', f0) + len('rel="stylesheet">')
fonts = src[f0:f1]

# --- tailwind cdn + inline config --------------------------------------------
cdn = '<script src="https://cdn.tailwindcss.com"></script>'
c0 = src.find(cdn)
if c0 == -1:
    raise SystemExit("tailwind cdn tag not found")
c1 = src.find("</script>", c0) + len("</script>")
# the CDN tag is followed by an inline `tailwind.config = {...}` script —
# without it, custom utilities like `font-display` silently do nothing.
g0 = src.find("tailwind.config", c1)
if g0 == -1:
    raise SystemExit("tailwind.config script not found")
cfg_start = src.rfind("<script>", c1, g0)
cfg_end = src.find("</script>", g0) + len("</script>")
tailwind = src[c0:cfg_end]

# --- production style block --------------------------------------------------
s0 = src.find("<style>") + len("<style>")
s1 = src.find("</style>", s0)
css = src[s0:s1]

# --- production body (markup only, script separated) -------------------------
b0 = src.find("<body")
btag_end = src.find(">", b0) + 1
m = re.search(r'<body[^>]*class="([^"]*)"', src[b0:btag_end])
body_class = m.group(1) if m else ""

p0 = src.rfind("<script>")            # production main script (last one)
p1 = src.find("</script>", p0)
prod_js = src[p0 + len("<script>"):p1]
body_inner = src[btag_end:p0]

# --- demo-only tweaks to the extracted copy (production file untouched) -----
# 1) Drop the GitHub release-fetch script: it rewrites document.body.innerHTML
#    mid-run, which would wipe the demo scene overlays and all listeners, and
#    would rewrite the "v1.2.3" badge to the latest GH release (v1.2.1).
vf = re.search(r"\s*<script>\s*\(async function\(\).*?api\.github\.com.*?</script>",
               body_inner, re.S)
if not vf:
    raise SystemExit("version-fetch script not found in body")
body_inner = body_inner.replace(vf.group(0), "")

# 2) Tag the hero section + header so the demo scene CSS/JS can address them.
hero = '<section class="relative z-10 max-w-7xl mx-auto px-6 pt-12 pb-20 text-center">'
if body_inner.count(hero) != 1:
    raise SystemExit("hero <section> tag changed — update build_demo.py")
body_inner = body_inner.replace(hero, hero.replace("<section ", '<section id="top" '))

hdr = '<header class="relative z-50'
if body_inner.count(hdr) != 1:
    raise SystemExit("<header> tag changed — update build_demo.py")
body_inner = body_inner.replace(hdr, '<header class="site-header relative z-50')

# --- demo-only scene overlays (real-UI image crops live in scenes.css) ------
overlays = """
  <!-- ===== DEMO-ONLY SCENE OVERLAYS (not part of production) ===== -->
  <div class="scene scene-2" data-scene="2">
    <div class="chrome-block">
      <img src="aavija-studio-preview.png" alt="" class="chrome-full">
    </div>
    <div class="beat-caption">AAVIJA · WINDOWS — native desktop client</div>
  </div>

  <div class="scene scene-3" data-scene="3">
    <div class="beat" data-beat="1"><div class="crop card-buttons"></div></div>
    <div class="beat" data-beat="2"><div class="crop card-gesteye"></div></div>
    <div class="beat" data-beat="3"><div class="crop card-topbar"></div></div>
    <div class="beat" data-beat="4"><div class="crop card-radar"></div></div>
  </div>

  <div class="scene scene-5" data-scene="5">
    <div class="s5-stack">
      <div class="s5-item"><div class="crop card-buttons"></div></div>
      <div class="s5-item"><div class="crop card-gesteye"></div></div>
    </div>
    <div class="s5-item s5-phone"><div class="crop android-steps"></div></div>
  </div>

  <div class="scene scene-6" data-scene="6">
    <div class="s6-phone" data-beat="1"><img src="assets/pairing_pin.png" alt=""></div>
    <div class="s6-phone s6-main" data-beat="2"><img src="assets/settings.png" alt=""></div>
    <div class="s6-phone" data-beat="3"><img src="assets/home.png" alt=""></div>
  </div>
"""

# Optional real Gemini assistant screenshot: drop assets/gemini.png in and it
# becomes the centre phone of scene 6.
if (OUT / "assets" / "gemini.png").exists():
    overlays = overlays.replace(
        '<div class="s6-phone s6-main" data-beat="2"><img src="assets/settings.png" alt=""></div>',
        '<div class="s6-phone s6-main" data-beat="2"><img src="assets/gemini.png" alt=""></div>')

html = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex, nofollow">
<title>Aavija — Demo Scenes (local only)</title>
{fonts}
{tailwind}
<link rel="stylesheet" href="demo.css">
<link rel="stylesheet" href="scenes.css">
</head>
<body class="{body_class}">
  <div id="stage">
{body_inner.rstrip()}
{overlays}
  </div>
  <div id="sceneUI" hidden>
    <a href="#scene-1">1 Hero</a>
    <a href="#scene-2">2 Chrome</a>
    <a href="#scene-3">3 Cards</a>
    <a href="#scene-4">4 Table</a>
    <a href="#scene-5">5 Activity</a>
    <a href="#scene-6">6 Mobile</a>
    <a href="#scene-7">7 Sim</a>
    <button id="uiReplay" type="button">Replay (R)</button>
    <button id="uiBg" type="button">BG (T)</button>
  </div>
  <script>
{prod_js}
  </script>
  <script src="scenes.js"></script>
</body>
</html>
"""

OUT.mkdir(exist_ok=True)
(OUT / "index.html").write_text(html, encoding="utf-8")
(OUT / "demo.css").write_text(
    "/* GENERATED from web/index.html <style> block — do not edit; rerun build_demo.py */\n"
    + css, encoding="utf-8")
(OUT / "demo.js").write_text(
    "/* GENERATED from web/index.html main <script> — do not edit; rerun build_demo.py */\n"
    + prod_js, encoding="utf-8")

# --- assets ------------------------------------------------------------------
assets = OUT / "assets"
assets.mkdir(exist_ok=True)
copies = {
    ROOT / "web" / "logo-wide-header.png": OUT / "logo-wide-header.png",
    ROOT / "web" / "aavija-studio-preview.png": OUT / "aavija-studio-preview.png",
    ROOT / "web" / "preet-profile.jpeg": OUT / "preet-profile.jpeg",
    ROOT / "docs/play-store/source-screenshots/home.png": assets / "home.png",
    ROOT / "docs/play-store/source-screenshots/pairing_pin.png": assets / "pairing_pin.png",
    ROOT / "docs/play-store/source-screenshots/settings.png": assets / "settings.png",
}
for a, b in copies.items():
    if a.exists():
        shutil.copy2(a, b)
    else:
        print(f"warning: missing source asset {a}")

print("built demo/index.html, demo.css, demo.js + assets")
