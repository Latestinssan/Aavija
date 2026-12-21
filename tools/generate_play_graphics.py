#!/usr/bin/env python3
"""Generate Play Store notched device mockups and feature graphic for Aavija."""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

REPO_ROOT = Path(__file__).resolve().parent.parent
METADATA_DIR = REPO_ROOT / "fastlane" / "metadata" / "android"
LOCALES = sorted(
    path.name for path in METADATA_DIR.iterdir()
    if (path / "images" / "phoneScreenshots").is_dir()
)
SOURCE_DIR = REPO_ROOT / "docs" / "play-store" / "source-screenshots"

LOGO_PATH = REPO_ROOT / "web" / "logo-wide-header.png"
ICON_PATH = REPO_ROOT / "logo.png"

SHOTS = {
    "home_multi": SOURCE_DIR / "home.png",
    "guide_1": SOURCE_DIR / "setup_grab.png",
    "guide_2": SOURCE_DIR / "setup_welcome.png",
    "guide_3": SOURCE_DIR / "setup_camera.png",
    "settings": SOURCE_DIR / "settings.png",
    "pairing_pin": SOURCE_DIR / "pairing_pin.png",
}


def load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    candidates = (
        [
            "/System/Library/Fonts/SFNS.ttf",
            "/System/Library/Fonts/Avenir Next.ttc",
            "/System/Library/Fonts/HelveticaNeue.ttc",
            "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
        ]
        if bold
        else [
            "/System/Library/Fonts/SFNS.ttf",
            "/System/Library/Fonts/Avenir Next.ttc",
            "/System/Library/Fonts/HelveticaNeue.ttc",
            "/System/Library/Fonts/Supplemental/Arial.ttf",
        ]
    )
    for path in candidates:
        p = Path(path)
        if not p.exists():
            continue
        try:
            # Avenir Next.ttc index 0 is Regular, 2 is DemiBold/Bold on macOS
            if p.name == "Avenir Next.ttc":
                return ImageFont.truetype(str(p), size=size, index=2 if bold else 0)
            if p.name == "HelveticaNeue.ttc":
                return ImageFont.truetype(str(p), size=size, index=1 if bold else 0)
            return ImageFont.truetype(str(p), size=size)
        except Exception:
            continue
    return ImageFont.load_default()


def rounded_mask(size: tuple[int, int], radius: int, scale: int = 4) -> Image.Image:
    w, h = size
    m = Image.new("L", (w * scale, h * scale), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, w * scale - 1, h * scale - 1], radius=radius * scale, fill=255)
    return m.resize((w, h), Image.Resampling.LANCZOS)


def make_gradient_bg(w: int, h: int, top_rgb: tuple[int, int, int], bot_rgb: tuple[int, int, int],
                     glow_xy: tuple[float, float] = (0.5, 0.25),
                     glow_rgb: tuple[int, int, int] = (0, 212, 235)) -> Image.Image:
    # Vertical gradient via 1px wide strip stretched horizontally for speed
    strip = Image.new("RGBA", (1, h))
    px = strip.load()
    for y in range(h):
        t = y / max(1, h - 1)
        r = int(top_rgb[0] * (1 - t) + bot_rgb[0] * t)
        g = int(top_rgb[1] * (1 - t) + bot_rgb[1] * t)
        b = int(top_rgb[2] * (1 - t) + bot_rgb[2] * t)
        px[0, y] = (r, g, b, 255)
    bg = strip.resize((w, h), Image.Resampling.BILINEAR)

    # Subtle ambient radial glow
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    cx, cy = int(w * glow_xy[0]), int(h * glow_xy[1])
    rad = int(max(w, h) * 0.55)
    gd.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=(*glow_rgb, 68))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=max(30, min(w, h) // 7)))
    return Image.alpha_composite(bg, glow)


def prepare_clean_app_screen(src_path: Path, target_w: int, target_h: int, notch_height: int) -> Image.Image:
    """Crops out raw emulator status icons and paints a crisp status strip beneath the phone notch."""
    raw = Image.open(src_path).convert("RGBA")
    rw, rh = raw.size
    # Remove the emulator's status row completely; redraw one clean neutral row
    # below the phone notch instead of duplicating the live clock and indicators.
    crop_top = int(rh * 0.055)
    cropped = raw.crop((0, crop_top, rw, rh))

    # Top OLED bar matching the screenshot top-left color so notch blends naturally
    sample = cropped.getpixel((rw // 2, 4))
    bar_bg = (sample[0], sample[1], sample[2], 255)

    scale = target_w / rw
    scaled_h = int(cropped.height * scale)
    resized = cropped.resize((target_w, scaled_h), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (target_w, target_h), bar_bg)
    top_pad = int(notch_height * 0.72)
    canvas.paste(resized, (0, top_pad))

    # Draw clean 9:41 clock on left and crisp Wi-Fi + Signal + 100% battery on right
    d = ImageDraw.Draw(canvas)
    f_status = load_font(max(16, int(target_w * 0.036)), bold=True)
    text_y = max(10, int(top_pad * 0.28))
    d.text((int(target_w * 0.065), text_y), "9:41", font=f_status, fill=(242, 246, 252, 245))

    # Right status cluster (Signal bars + Wi-Fi arcs + Battery pill)
    rx = int(target_w * 0.925)
    by = text_y + max(3, int(target_w * 0.006))
    bw = max(24, int(target_w * 0.056))
    bh = max(12, int(target_w * 0.026))
    # Battery outline + full charge
    d.rounded_rectangle([rx - bw, by, rx, by + bh], radius=max(3, bh // 4), outline=(242, 246, 252, 230), width=max(1, target_w // 450))
    d.rounded_rectangle([rx - bw + 3, by + 3, rx - 3, by + bh - 3], radius=max(2, bh // 6), fill=(242, 246, 252, 245))
    d.rectangle([rx + 1, by + bh // 3, rx + 3, by + (2 * bh) // 3], fill=(242, 246, 252, 220))

    # Signal bars just left of battery
    sx = rx - bw - int(target_w * 0.048)
    for i in range(4):
        bar_h = max(4, int(bh * (0.4 + 0.2 * i)))
        bx = sx + i * max(4, int(target_w * 0.01))
        d.rounded_rectangle([bx, by + bh - bar_h, bx + max(2, target_w // 260), by + bh], radius=1, fill=(242, 246, 252, 240))

    return canvas


def build_notched_phone(shot_path: Path, phone_w: int, phone_h: int) -> Image.Image:
    """Renders a high-craft dark titanium smartphone frame with rounded notch and shadow."""
    pad = int(phone_w * 0.14)
    out = Image.new("RGBA", (phone_w + pad * 2, phone_h + pad * 2), (0, 0, 0, 0))

    bezel = max(14, int(phone_w * 0.036))
    outer_r = int(phone_w * 0.135)
    inner_r = max(18, outer_r - bezel)

    # Ambient drop shadow
    shadow = Image.new("RGBA", out.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle(
        [pad, pad + int(phone_h * 0.015), pad + phone_w, pad + phone_h + int(phone_h * 0.015)],
        radius=outer_r,
        fill=(0, 8, 16, 155),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=max(14, int(phone_w * 0.05))))
    out = Image.alpha_composite(out, shadow)

    # Metallic titanium frame + crisp rim highlight
    frame_layer = Image.new("RGBA", out.size, (0, 0, 0, 0))
    fd = ImageDraw.Draw(frame_layer)
    # Side power/volume hardware buttons
    btn_w = max(4, int(phone_w * 0.009))
    fd.rounded_rectangle([pad - btn_w + 1, pad + int(phone_h * 0.21), pad + 2, pad + int(phone_h * 0.28)], radius=2, fill=(58, 72, 92, 255))
    fd.rounded_rectangle([pad - btn_w + 1, pad + int(phone_h * 0.30), pad + 2, pad + int(phone_h * 0.37)], radius=2, fill=(58, 72, 92, 255))
    fd.rounded_rectangle([pad + phone_w - 2, pad + int(phone_h * 0.25), pad + phone_w + btn_w - 1, pad + int(phone_h * 0.34)], radius=2, fill=(58, 72, 92, 255))

    fd.rounded_rectangle(
        [pad, pad, pad + phone_w, pad + phone_h],
        radius=outer_r,
        fill=(14, 18, 25, 255),
        outline=(74, 92, 114, 210),
        width=max(2, int(phone_w * 0.005)),
    )
    # Inner dark bezel hairline
    fd.rounded_rectangle(
        [pad + bezel - 2, pad + bezel - 2, pad + phone_w - bezel + 2, pad + phone_h - bezel + 2],
        radius=inner_r + 2,
        outline=(4, 7, 12, 255),
        width=3,
    )
    out = Image.alpha_composite(out, frame_layer)

    # Screen content
    scr_w = phone_w - bezel * 2
    scr_h = phone_h - bezel * 2
    notch_h = int(scr_w * 0.072)
    screen = prepare_clean_app_screen(shot_path, scr_w, scr_h, notch_h)
    mask = rounded_mask((scr_w, scr_h), radius=inner_r)
    screen.putalpha(mask)
    out.paste(screen, (pad + bezel, pad + bezel), screen)

    # Top Center Dynamic-Pill / Notch cutout overlaid crisply at 4x supersampling
    sc = 4
    n_layer = Image.new("RGBA", (scr_w * sc, int(notch_h * 1.4) * sc), (0, 0, 0, 0))
    nd = ImageDraw.Draw(n_layer)
    nw = int(scr_w * 0.285 * sc)
    nh = int(notch_h * 0.72 * sc)
    nx = (scr_w * sc - nw) // 2
    ny = int(notch_h * 0.16 * sc)
    # Dynamic Island / top notch pill
    nd.rounded_rectangle(
        [nx, ny, nx + nw, ny + nh],
        radius=nh // 2,
        fill=(6, 9, 14, 255),
        outline=(30, 41, 59, 180),
        width=1 * sc,
    )
    # Front camera lens inside notch
    cam_r = max(4 * sc, int(nh * 0.24))
    cam_cx = nx + nw - int(nh * 0.55)
    cam_cy = ny + nh // 2
    nd.ellipse([cam_cx - cam_r, cam_cy - cam_r, cam_cx + cam_r, cam_cy + cam_r], fill=(17, 29, 48, 255))
    nd.ellipse([cam_cx - cam_r // 2, cam_cy - cam_r // 2, cam_cx + cam_r // 2, cam_cy + cam_r // 2], fill=(0, 150, 210, 140))
    # Tiny speaker slit
    spk_w = int(nw * 0.34)
    spk_h = max(2 * sc, int(nh * 0.14))
    spk_x = nx + int(nh * 0.48)
    spk_y = cam_cy - spk_h // 2
    nd.rounded_rectangle([spk_x, spk_y, spk_x + spk_w, spk_y + spk_h], radius=spk_h // 2, fill=(32, 41, 56, 255))

    n_small = n_layer.resize((scr_w, int(notch_h * 1.4)), Image.Resampling.LANCZOS)
    out.alpha_composite(n_small, (pad + bezel, pad + bezel))
    return out


def render_desktop_companion_ui(w: int, h: int) -> Image.Image:
    """Renders an ultra-sharp representation of the Aavija Desktop Companion UI for the laptop showcase."""
    ui = Image.new("RGBA", (w, h), (6, 9, 19, 255))
    d = ImageDraw.Draw(ui)

    # Ambient cyan + violet corner glows matching MainWindow.xaml
    glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([-120, -120, 320, 320], fill=(0, 229, 255, 42))
    gd.ellipse([w - 300, h - 260, w + 140, h + 140], fill=(124, 77, 255, 38))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=60))
    ui = Image.alpha_composite(ui, glow)
    d = ImageDraw.Draw(ui)

    # Top Window Title Bar
    bar_h = int(h * 0.085)
    d.rectangle([0, 0, w, bar_h], fill=(9, 15, 30, 235))
    d.line([0, bar_h, w, bar_h], fill=(28, 42, 68, 255), width=2)

    f_sm_b = load_font(max(13, int(h * 0.025)), bold=True)
    f_xs = load_font(max(11, int(h * 0.021)), bold=False)
    f_md_b = load_font(max(16, int(h * 0.032)), bold=True)
    f_lg_b = load_font(max(22, int(h * 0.044)), bold=True)

    # Mini logo + AAVIA title
    if ICON_PATH.exists():
        ico = Image.open(ICON_PATH).convert("RGBA").resize((bar_h - 16, bar_h - 16), Image.Resampling.LANCZOS)
        ui.alpha_composite(ico, (16, 8))
    d.text((16 + bar_h, (bar_h - int(h * 0.026)) // 2), "AAVIJA  DESKTOP", font=f_sm_b, fill=(248, 250, 252, 255))

    # Center live connection pill
    pw, ph = int(w * 0.30), int(bar_h * 0.62)
    px, py = (w - pw) // 2, (bar_h - ph) // 2
    d.rounded_rectangle([px, py, px + pw, py + ph], radius=ph // 2, fill=(16, 26, 48, 255), outline=(34, 54, 88, 255), width=1)
    d.ellipse([px + 14, py + ph // 2 - 4, px + 22, py + ph // 2 + 4], fill=(16, 185, 129, 255))
    d.text((px + 30, py + (ph - int(h * 0.021)) // 2), "Connected to Pixel 9 Pro", font=f_xs, fill=(226, 232, 240, 255))

    # Left Navigation Rail
    rail_w = int(w * 0.22)
    d.rectangle([0, bar_h + 1, rail_w, h], fill=(8, 14, 27, 220))
    d.line([rail_w, bar_h, rail_w, h], fill=(28, 42, 68, 255), width=2)

    nav_items = [("Studio", True), ("Devices & Pair", False), ("Gesture Eye", False), ("Activity", False), ("Settings", False)]
    ny = bar_h + 26
    for label, active in nav_items:
        nh = int(h * 0.068)
        if active:
            d.rounded_rectangle([14, ny, rail_w - 14, ny + nh], radius=10, fill=(21, 36, 61, 255), outline=(37, 66, 102, 255), width=1)
            d.rounded_rectangle([18, ny + 10, 22, ny + nh - 10], radius=2, fill=(0, 229, 255, 255))
        d.text((34, ny + (nh - int(h * 0.025)) // 2), label, font=f_sm_b if active else f_xs,
               fill=(248, 250, 252, 255) if active else (148, 163, 184, 255))
        ny += nh + 8

    # Gesture Eye quick status card at bottom of rail
    gw, gh = rail_w - 28, int(h * 0.16)
    gy = h - gh - 18
    d.rounded_rectangle([14, gy, 14 + gw, gy + gh], radius=12, fill=(13, 22, 40, 255), outline=(29, 45, 75, 255), width=1)
    d.text((26, gy + 14), "Gesture Eye", font=f_sm_b, fill=(248, 250, 252, 255))
    d.text((26, gy + 38), "Listening • 1.5s", font=f_xs, fill=(0, 229, 255, 255))
    # Active switch pill
    sw_x, sw_y = 14 + gw - 52, gy + 16
    d.rounded_rectangle([sw_x, sw_y, sw_x + 38, sw_y + 20], radius=10, fill=(10, 58, 74, 255), outline=(0, 229, 255, 255), width=1)
    d.ellipse([sw_x + 20, sw_y + 3, sw_x + 34, sw_y + 17], fill=(0, 229, 255, 255))

    # Main Content Canvas
    cx = rail_w + 26
    cw = w - rail_w - 52
    cy = bar_h + 24

    # Hero Connected Card
    hero_h = int(h * 0.21)
    d.rounded_rectangle([cx, cy, cx + cw, cy + hero_h], radius=14, fill=(15, 23, 42, 225), outline=(30, 43, 69, 255), width=1)
    d.rounded_rectangle([cx + 18, cy + 16, cx + 92, cy + 36], radius=6, fill=(15, 46, 38, 255), outline=(16, 185, 129, 180), width=1)
    d.text((cx + 27, cy + 19), "LIVE LINK", font=load_font(11, bold=True), fill=(16, 185, 129, 255))
    d.text((cx + 18, cy + 44), "Pixel 9 Pro", font=f_lg_b, fill=(248, 250, 252, 255))
    d.text((cx + 18, cy + 78), "Encrypted TLS 1.3 tunnel ready • Drag & drop files or pinch-grab", font=f_xs, fill=(148, 163, 184, 255))

    # Right Pull Button
    bx = cx + cw - 154
    d.rounded_rectangle([bx, cy + hero_h // 2 - 18, bx + 134, cy + hero_h // 2 + 18], radius=10, fill=(0, 210, 240, 255))
    d.text((bx + 20, cy + hero_h // 2 - 9), "Pull from Phone", font=f_sm_b, fill=(4, 10, 20, 255))

    # Center Drop & Transfer Orb Card
    cy2 = cy + hero_h + 18
    orb_h = int(h * 0.44)
    d.rounded_rectangle([cx, cy2, cx + cw, cy2 + orb_h], radius=16, fill=(11, 18, 34, 230), outline=(0, 229, 255, 120), width=2)
    d.text((cx + 20, cy2 + 16), "Drop files anywhere to beam", font=f_md_b, fill=(248, 250, 252, 255))
    d.text((cx + 20, cy2 + 44), "TLS 1.3 encrypted • SHA-256 verified", font=f_xs, fill=(148, 163, 184, 255))

    # Glowing Transfer Ring inside card
    ocx, ocy = cx + cw // 2, cy2 + int(orb_h * 0.60)
    orad = int(orb_h * 0.25)
    d.ellipse([ocx - orad, ocy - orad, ocx + orad, ocy + orad], outline=(0, 229, 255, 255), width=6)
    d.ellipse([ocx - int(orad * 0.56), ocy - int(orad * 0.56), ocx + int(orad * 0.56), ocy + int(orad * 0.56)], fill=(215, 248, 255, 240))
    d.ellipse([ocx - int(orad * 1.45), ocy - 4, ocx - int(orad * 1.45) + 8, ocy + 4], fill=(0, 229, 255, 220))
    d.ellipse([ocx + int(orad * 1.38), ocy - 4, ocx + int(orad * 1.38) + 8, ocy + 4], fill=(124, 77, 255, 220))

    # Bottom 4 quick action buttons
    cy3 = cy2 + orb_h + 16
    tile_h = h - cy3 - 20
    gap = 12
    tile_w = (cw - gap * 3) // 4
    tiles = [("Send File", "Ctrl+O", (0, 229, 255)), ("Capture Screen", "All Monitors", (56, 189, 248)),
             ("Active Window", "Front App", (167, 139, 250)), ("Hold Gesture", "GRAB -> RELEASE", (245, 158, 11))]
    for idx, (t1, t2, col) in enumerate(tiles):
        tx = cx + idx * (tile_w + gap)
        d.rounded_rectangle([tx, cy3, tx + tile_w, cy3 + tile_h], radius=10, fill=(17, 27, 48, 255), outline=(36, 54, 86, 255), width=1)
        d.ellipse([tx + 14, cy3 + 16, tx + 24, cy3 + 26], fill=(*col, 255))
        d.text((tx + 32, cy3 + 12), t1, font=f_sm_b, fill=(248, 250, 252, 255))
        d.text((tx + 14, cy3 + 40), t2, font=f_xs, fill=(148, 163, 184, 255))

    return ui


def build_notched_laptop(screen_w: int, screen_h: int) -> Image.Image:
    """Renders a sleek dark aluminum laptop frame with webcam notch and shadow."""
    bezel = 18
    top_bezel = 22
    lid_w = screen_w + bezel * 2
    lid_h = screen_h + top_bezel + bezel
    base_h = 26
    base_ext = 48
    pad = 44

    w = lid_w + base_ext * 2 + pad * 2
    h = lid_h + base_h + pad * 2
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))

    lx = (w - lid_w) // 2
    ly = pad

    # Drop shadow
    sh = Image.new("RGBA", out.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(sh)
    sd.rounded_rectangle([lx, ly + 10, lx + lid_w, ly + lid_h + base_h], radius=24, fill=(0, 8, 16, 150))
    sh = sh.filter(ImageFilter.GaussianBlur(radius=22))
    out = Image.alpha_composite(out, sh)

    d = ImageDraw.Draw(out)
    # Lid shell
    d.rounded_rectangle([lx, ly, lx + lid_w, ly + lid_h], radius=22, fill=(15, 19, 28, 255), outline=(72, 88, 112, 220), width=2)
    # Laptop screen
    scr = render_desktop_companion_ui(screen_w, screen_h)
    scr.putalpha(rounded_mask((screen_w, screen_h), radius=10))
    out.paste(scr, (lx + bezel, ly + top_bezel), scr)

    # Top laptop camera notch housing sticking slightly cleanly at center top like modern MacBook/laptop
    nw, nh = int(screen_w * 0.14), 18
    nx = (w - nw) // 2
    d.rounded_rectangle([nx, ly + top_bezel - 4, nx + nw, ly + top_bezel + nh - 4], radius=7, fill=(12, 16, 24, 255))
    d.ellipse([w // 2 - 4, ly + top_bezel + 2, w // 2 + 4, ly + top_bezel + 10], fill=(24, 58, 92, 255))

    # Aluminum lower deck / lip
    bx0, by0 = lx - base_ext, ly + lid_h - 4
    bx1, by1 = lx + lid_w + base_ext, by0 + base_h
    d.rounded_rectangle([bx0, by0, bx1, by1], radius=10, fill=(32, 41, 56, 255), outline=(88, 106, 130, 180), width=1)
    # Thumb notch indent
    iw = int(lid_w * 0.16)
    d.rounded_rectangle([(w - iw) // 2, by0, (w + iw) // 2, by0 + 8], radius=4, fill=(18, 24, 34, 255))
    return out


def draw_centered_headline(canvas: Image.Image, lines: list[str], top_y: int, font_size: int = 62) -> None:
    d = ImageDraw.Draw(canvas)
    font = load_font(font_size, bold=True)
    w, _ = canvas.size
    y = top_y
    for line in lines:
        bbox = d.textbbox((0, 0), line, font=font)
        tw = bbox[2] - bbox[0]
        th = bbox[3] - bbox[1]
        # Subtle shadow for legibility
        d.text(((w - tw) // 2, y + 3), line, font=font, fill=(0, 10, 20, 90))
        d.text(((w - tw) // 2, y), line, font=font, fill=(255, 255, 255, 255))
        y += th + int(font_size * 0.34)


def draw_dashed_arc(canvas: Image.Image, x0: int, y0: int, x1: int, y1: int, peak: int = 85) -> None:
    d = ImageDraw.Draw(canvas)
    pts = []
    steps = 120
    cx = (x0 + x1) / 2.0
    cy = min(y0, y1) - peak
    for i in range(steps + 1):
        t = i / steps
        px = (1 - t) ** 2 * x0 + 2 * (1 - t) * t * cx + t ** 2 * x1
        py = (1 - t) ** 2 * y0 + 2 * (1 - t) * t * cy + t ** 2 * y1
        pts.append((px, py))

    # Draw dashed segments
    for i in range(0, len(pts) - 5, 8):
        p_a = pts[i]
        p_b = pts[min(i + 4, len(pts) - 1)]
        d.line([p_a, p_b], fill=(165, 243, 252, 220), width=5)

    # Arrowhead at right end (pointing toward phone)
    end = pts[-1]
    prev = pts[-5]
    ang = math.atan2(end[1] - prev[1], end[0] - prev[0])
    head_len = 22
    for offset in (-0.52, 0.52):
        ax = end[0] - head_len * math.cos(ang + offset)
        ay = end[1] - head_len * math.sin(ang + offset)
        d.line([end, (ax, ay)], fill=(165, 243, 252, 240), width=5)

    # Arrowhead at left end (bi-directional seamless transfers)
    start = pts[0]
    nxt = pts[5]
    ang2 = math.atan2(start[1] - nxt[1], start[0] - nxt[0])
    for offset in (-0.52, 0.52):
        ax = start[0] - head_len * math.cos(ang2 + offset)
        ay = start[1] - head_len * math.sin(ang2 + offset)
        d.line([start, (ax, ay)], fill=(165, 243, 252, 240), width=5)


def make_portrait_card(
    shot_key: str,
    headline: list[str],
    top_rgb: tuple[int, int, int],
    bot_rgb: tuple[int, int, int],
    glow_rgb: tuple[int, int, int],
) -> Image.Image:
    w, h = 1080, 1920
    canvas = make_gradient_bg(w, h, top_rgb, bot_rgb, glow_xy=(0.5, 0.55), glow_rgb=glow_rgb)
    draw_centered_headline(canvas, headline, top_y=128, font_size=62)

    phone = build_notched_phone(SHOTS[shot_key], phone_w=815, phone_h=1680)
    px = (w - phone.width) // 2
    py = 315
    canvas.alpha_composite(phone, (px, py))
    return canvas.convert("RGB")


def make_wide_cross_device_card() -> Image.Image:
    w, h = 1920, 1080
    canvas = make_gradient_bg(w, h, (5, 118, 128), (4, 62, 74), glow_xy=(0.45, 0.55), glow_rgb=(0, 229, 255))
    draw_centered_headline(
        canvas,
        ["Get Aavija on your computer and phone", "for seamless gesture transfers"],
        top_y=70,
        font_size=56,
    )

    laptop = build_notched_laptop(screen_w=960, screen_h=600)
    phone = build_notched_phone(SHOTS["home_multi"], phone_w=420, phone_h=875)

    canvas.alpha_composite(laptop, (110, 285))
    canvas.alpha_composite(phone, (1245, 245))
    draw_dashed_arc(canvas, 1080, 255, 1345, 255, peak=75)
    return canvas.convert("RGB")


def make_feature_graphic() -> Image.Image:
    w, h = 1024, 500
    canvas = make_gradient_bg(w, h, (4, 15, 32), (5, 72, 86), glow_xy=(0.76, 0.5), glow_rgb=(0, 229, 255))
    d = ImageDraw.Draw(canvas)

    # Extra soft indigo left aura
    aura = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ad = ImageDraw.Draw(aura)
    ad.ellipse([-120, 180, 380, 620], fill=(99, 102, 241, 70))
    aura = aura.filter(ImageFilter.GaussianBlur(radius=70))
    canvas = Image.alpha_composite(canvas, aura)
    d = ImageDraw.Draw(canvas)

    # Left branding block
    left_x = 58
    if LOGO_PATH.exists():
        logo = Image.open(LOGO_PATH).convert("RGBA")
        lw = 190
        lh = int(logo.height * (lw / logo.width))
        logo = logo.resize((lw, lh), Image.Resampling.LANCZOS)
        canvas.alpha_composite(logo, (left_x, 56))
        title_y = 56 + lh + 18
    else:
        title_y = 90

    f_title = load_font(56, bold=True)
    f_sub = load_font(25, bold=False)
    f_pill = load_font(16, bold=True)

    d.text((left_x, title_y), "Aavija  •  Air Transfer", font=f_title, fill=(255, 255, 255, 255))
    d.text((left_x, title_y + 72), "Share files & screenshots in mid-air\nacross Phone, Mac & Windows over Wi-Fi.", font=f_sub, fill=(195, 222, 232, 255))

    # Feature pills along bottom left
    pills = ["NO CLOUD", "GRAB & RELEASE", "TLS 1.3"]
    px = left_x
    py = 408
    for text in pills:
        tb = d.textbbox((0, 0), text, font=f_pill)
        pw = (tb[2] - tb[0]) + 28
        d.rounded_rectangle([px, py, px + pw, py + 36], radius=18, fill=(8, 38, 56, 220), outline=(0, 229, 255, 165), width=1)
        d.text((px + 14, py + 9), text, font=f_pill, fill=(165, 243, 252, 255))
        px += pw + 12

    # Right Phone Mockup
    phone = build_notched_phone(SHOTS["home_multi"], phone_w=310, phone_h=640)
    canvas.alpha_composite(phone, (635, 28))
    return canvas.convert("RGB")


def make_sample_pairing_screen(path: Path) -> None:
    """Create an in-app-style pairing panel with an explicitly fake PIN."""
    w, h = 1080, 2400
    image = make_gradient_bg(w, h, (9, 62, 78), (4, 16, 28), glow_xy=(0.5, 0.44))
    draw = ImageDraw.Draw(image)
    f = lambda size, bold=False: load_font(size, bold)
    draw.text((66, 52), "9:41", font=f(34, True), fill=(234, 246, 251))
    draw.text((760, 52), "Wi-Fi  •  100%", font=f(27, True), fill=(234, 246, 251))
    draw.rounded_rectangle((60, 168, 1020, 180), radius=6, fill=(111, 224, 242))
    draw.rounded_rectangle((92, 250, 370, 316), radius=28, fill=(7, 26, 41), outline=(49, 95, 108), width=2)
    draw.text((121, 268), "SETUP  •  5 OF 6", font=f(24, True), fill=(111, 224, 242))
    draw.text((70, 400), "Same Wi-Fi.", font=f(66, True), fill=(234, 246, 251))
    draw.text((70, 488), "One secure PIN.", font=f(66, True), fill=(234, 246, 251))
    draw.multiline_text((74, 594), "Connect your phone and computer to the same\nWi-Fi, then enter the one-time code.", font=f(31), fill=(147, 180, 194), spacing=12)
    draw.rounded_rectangle((54, 830, 1026, 2045), radius=38, fill=(9, 29, 42), outline=(40, 97, 116), width=3)
    draw.ellipse((108, 895, 188, 975), fill=(18, 73, 90), outline=(111, 224, 242), width=3)
    draw.arc((130, 917, 166, 953), 205, 335, fill=(111, 224, 242), width=5)
    draw.arc((138, 925, 158, 947), 205, 335, fill=(111, 224, 242), width=4)
    draw.text((218, 894), "Same network", font=f(37, True), fill=(234, 246, 251))
    draw.text((218, 950), "Aavija devices found on Wi-Fi", font=f(25), fill=(147, 180, 194))
    for y, title, detail in ((1070, "This computer", "Ready to pair securely"), (1248, "Phone", "Enter the PIN shown here")):
        draw.rounded_rectangle((108, y, 972, y + 135), radius=22, fill=(16, 43, 57), outline=(49, 81, 93), width=2)
        draw.text((148, y + 23), title, font=f(33, True), fill=(234, 246, 251))
        draw.text((148, y + 77), detail, font=f(24), fill=(147, 180, 194))
    draw.text((112, 1460), "SAMPLE PIN", font=f(24, True), fill=(111, 224, 242))
    x = 112
    for digit in "482915":
        draw.rounded_rectangle((x, 1520, x + 112, 1658), radius=20, fill=(17, 42, 56), outline=(111, 224, 242), width=3)
        bounds = draw.textbbox((0, 0), digit, font=f(66, True))
        draw.text((x + (112 - bounds[2]) / 2, 1541), digit, font=f(66, True), fill=(234, 246, 251))
        x += 135
    draw.text((112, 1724), "Example only — your PIN is unique every time.", font=f(23), fill=(147, 180, 194))
    draw.rounded_rectangle((108, 1830, 972, 1950), radius=58, fill=(234, 246, 251))
    draw.text((368, 1867), "Confirm pairing", font=f(32, True), fill=(4, 16, 28))
    image.save(path, optimize=True)


def main() -> None:
    SOURCE_DIR.mkdir(parents=True, exist_ok=True)
    make_sample_pairing_screen(SHOTS["pairing_pin"])
    cards = [
        ("1.png", make_portrait_card("home_multi", ["Share across your devices.", "Private, direct transfers."], (6, 128, 122), (4, 78, 84), (0, 229, 255))),
        ("2.png", make_portrait_card("guide_2", ["A calmer first run.", "A guide that moves with you."], (8, 108, 140), (6, 52, 92), (56, 189, 248))),
        ("3.png", make_wide_cross_device_card()),
        ("4.png", make_portrait_card("guide_1", ["Close fist to GRAB.", "Open to RELEASE."], (18, 72, 132), (10, 32, 78), (124, 77, 255))),
        ("5.png", make_portrait_card("guide_3", ["Camera stays on-device.", "Practice without recording."], (7, 114, 118), (5, 58, 74), (16, 185, 129))),
        ("6.png", make_portrait_card("settings", ["Settings that fit your flow.", "Privacy, camera, Wi-Fi."], (9, 86, 112), (5, 42, 66), (56, 189, 248))),
        ("7.png", make_portrait_card("pairing_pin", ["Same Wi-Fi. One PIN.", "Pair devices in seconds."], (16, 91, 118), (4, 50, 70), (0, 229, 255))),
    ]
    hero = make_feature_graphic()

    for locale in LOCALES:
        img_dir = REPO_ROOT / "fastlane" / "metadata" / "android" / locale / "images"
        shots_dir = img_dir / "phoneScreenshots"
        shots_dir.mkdir(parents=True, exist_ok=True)
        for old in shots_dir.glob("*.png"):
            old.unlink()
        for name, img in cards:
            out_path = shots_dir / name
            img.save(out_path, format="PNG", optimize=True)
            print(f"Saved {out_path} ({img.size[0]}x{img.size[1]})")

        fg_path = img_dir / "featureGraphic.png"
        hero.save(fg_path, format="PNG", optimize=True)
        print(f"Saved {fg_path} ({hero.size[0]}x{hero.size[1]})")


if __name__ == "__main__":
    main()
