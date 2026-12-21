#!/usr/bin/env python3
"""Render Aavija Microsoft Store artwork from untouched PNG captures.

Put ordered captures in raw/ as 01-*.png, 02-*.png, and run:
    python3 store-shots/make_shots.py

Only Pillow and the Python standard library are used. Original files in raw/
are opened read-only; generated artwork is written to out/.
"""

from __future__ import annotations

from pathlib import Path
import re

from PIL import Image, ImageDraw, ImageFilter, ImageFont


HERE = Path(__file__).resolve().parent
RAW_DIR = HERE / "raw"
OUT_DIR = HERE / "out"
LOGO_PATH = HERE.parent / "logo.png"

CANVAS = (1920, 1080)
CAPTIONS = [
    "Send files to your phone, instantly",
    "Tap to send over local Wi-Fi",
    "Or just grab and release (beta)",
    "Pair once with a 6-digit PIN",
    "No cloud. No account required.",
]

# Screenshot 2 shows the Gesture Eye / GRAB-RELEASE page, not a tap-to-send
# flow. Screenshot 3 shows Settings, not a GRAB-RELEASE transfer. Those two
# caption/screenshot pairs are deliberately skipped instead of miscaptioned.
CAPTION_MATCHES = {
    1: CAPTIONS[0],
    4: CAPTIONS[3],
}
SKIP_REASONS = {
    2: "Gesture Eye page; the supplied caption describes tapping to send.",
    3: "Settings page; the supplied caption describes a GRAB/RELEASE transfer.",
}

# The captures have a 3600x2336 desktop canvas. This normalized crop removes
# the surrounding desktop and emulator toolbar while retaining the complete
# Aavija app window. It is scaled proportionally for same-layout recaptures.
APP_CROP_NORMALIZED = (224 / 3600, 190 / 2336, 3355 / 3600, 2166 / 2336)

# These boxes cover only the personal values described below, in original
# screenshot coordinates. The app window crop is applied after redaction.
DEVICE_BADGE_BOX = (1640, 215, 1815, 265)  # phone model in the header badge
REDACTIONS = {
    1: [
        (748, 410, 1030, 468),  # paired phone model heading
        (930, 474, 1180, 517),  # same model in the explanatory sentence
        (830, 1058, 1400, 1095),  # transferred image filename
        (865, 1090, 1055, 1134),  # phone model in transfer details
    ],
    2: [],
    3: [
        (795, 540, 1510, 596),  # user name and folder path
        (795, 720, 1450, 778),  # user name and screenshot folder path
    ],
    4: [],
}

BG_TOP = (5, 16, 38)       # deep navy
BG_BOTTOM = (30, 30, 75)   # slightly lighter indigo
WHITE = (248, 250, 255)


def ordered_raw_files() -> list[Path]:
    files = [p for p in RAW_DIR.glob("*.png") if p.is_file()]
    return sorted(files, key=lambda p: (int(re.match(r"\d+", p.name).group())
                                        if re.match(r"\d+", p.name) else 10**9,
                                        p.name.casefold()))


def gradient(size: tuple[int, int]) -> Image.Image:
    width, height = size
    im = Image.new("RGB", size)
    pixels = im.load()
    for y in range(height):
        t = y / max(1, height - 1)
        color = tuple(round(a * (1 - t) + b * t) for a, b in zip(BG_TOP, BG_BOTTOM))
        for x in range(width):
            pixels[x, y] = color
    return im


def load_font(size: int, bold: bool = True) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    names = (
        [
            "C:/Windows/Fonts/seguisb.ttf",
            "C:/Windows/Fonts/segoeuib.ttf",
            "/Library/Fonts/Inter-SemiBold.otf",
            "/Library/Fonts/Inter-Bold.otf",
            "/System/Library/Fonts/Supplemental/Arial Bold.ttf",
            "/System/Library/Fonts/Supplemental/Arial.ttf",
        ] if bold else [
            "C:/Windows/Fonts/segoeui.ttf",
            "/Library/Fonts/Inter-Regular.otf",
            "/System/Library/Fonts/Supplemental/Arial.ttf",
        ]
    )
    for name in names:
        try:
            return ImageFont.truetype(name, size=size)
        except OSError:
            continue
    # Pillow's built-in font keeps the script functional on minimal systems.
    return ImageFont.load_default(size=size)


def wrap_caption(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.ImageFont,
                 max_width: int) -> list[str]:
    words = text.split()
    lines: list[str] = []
    current = ""
    for word in words:
        candidate = f"{current} {word}".strip()
        if current and draw.textbbox((0, 0), candidate, font=font)[2] > max_width:
            lines.append(current)
            current = word
        else:
            current = candidate
    if current:
        lines.append(current)
    return lines[:2]


def redact(image: Image.Image, boxes: list[tuple[int, int, int, int]],
           scale_x: float, scale_y: float) -> Image.Image:
    """Strongly blur personal values with a little padding to prevent leakage."""
    for x1, y1, x2, y2 in boxes:
        pad_x, pad_y = 10, 8
        box = (
            max(0, round((x1 - pad_x) * scale_x)),
            max(0, round((y1 - pad_y) * scale_y)),
            min(image.width, round((x2 + pad_x) * scale_x)),
            min(image.height, round((y2 + pad_y) * scale_y)),
        )
        patch = image.crop(box).filter(ImageFilter.GaussianBlur(radius=18))
        image.paste(patch, box)
    return image


def crop_app_window(image: Image.Image) -> Image.Image:
    x0, y0, x1, y1 = APP_CROP_NORMALIZED
    box = (round(x0 * image.width), round(y0 * image.height),
           round(x1 * image.width), round(y1 * image.height))
    return image.crop(box)


def compose_screenshot(source: Path, caption: str, index: int) -> tuple[Path, tuple[int, int]]:
    original = Image.open(source).convert("RGB")
    sx, sy = original.width / 3600, original.height / 2336
    boxes = [DEVICE_BADGE_BOX, *REDACTIONS.get(index, [])]
    redact(original, boxes, sx, sy)
    app = crop_app_window(original)

    canvas = gradient(CANVAS)
    draw = ImageDraw.Draw(canvas)
    font = load_font(72)
    max_caption_width = CANVAS[0] - 240
    lines = wrap_caption(draw, caption, font, max_caption_width)
    line_gap = 8
    line_heights = [draw.textbbox((0, 0), line, font=font)[3] - draw.textbbox((0, 0), line, font=font)[1]
                    for line in lines]
    caption_height = sum(line_heights) + line_gap * max(0, len(lines) - 1)
    caption_top = 28
    y = caption_top
    for line, line_height in zip(lines, line_heights):
        bbox = draw.textbbox((0, 0), line, font=font)
        text_width = bbox[2] - bbox[0]
        draw.text(((CANVAS[0] - text_width) / 2, y - bbox[1]), line,
                  font=font, fill=WHITE, stroke_width=0)
        y += line_height + line_gap

    # Fit within 60 px of the bottom and retain the source aspect ratio.
    pad_left = 60
    image_top = caption_top + caption_height + 22
    image_bottom = CANVAS[1] - 80  # shadow can extend 20 px toward the 60 px margin
    max_w = CANVAS[0] - 2 * pad_left
    max_h = image_bottom - image_top
    scale = min(max_w / app.width, max_h / app.height)
    placed_size = (max(1, round(app.width * scale)), max(1, round(app.height * scale)))
    app = app.resize(placed_size, Image.Resampling.LANCZOS)

    x = (CANVAS[0] - app.width) // 2
    y = image_top + (max_h - app.height) // 2
    radius = 16
    mask = Image.new("L", placed_size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, app.width - 1, app.height - 1),
                                           radius=radius, fill=255)

    shadow_layer = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    shadow_draw = ImageDraw.Draw(shadow_layer)
    shadow_draw.rounded_rectangle((x, y + 15, x + app.width, y + app.height + 15),
                                  radius=radius, fill=(0, 0, 0, 145))
    shadow_layer = shadow_layer.filter(ImageFilter.GaussianBlur(22))
    canvas = Image.alpha_composite(canvas.convert("RGBA"), shadow_layer)
    canvas.paste(app, (x, y), mask)

    output = OUT_DIR / f"{index:02d}-{source.stem.split('-', 1)[-1]}.png"
    canvas.convert("RGB").save(output, format="PNG", optimize=True)
    return output, placed_size


def trim_logo() -> Image.Image:
    logo = Image.open(LOGO_PATH).convert("RGBA")
    alpha = logo.getchannel("A")
    # Ignore nearly transparent halo pixels when finding the visible logo box.
    visible = alpha.point(lambda value: 255 if value > 18 else 0)
    bbox = visible.getbbox()
    if bbox:
        logo = logo.crop(bbox)
    return logo


def make_brand_assets() -> list[Path]:
    logo = trim_logo()
    paths: list[Path] = []

    box_size = (1080, 1080)
    box_art = gradient(box_size).convert("RGBA")
    max_logo = (790, 790)
    scale = min(max_logo[0] / logo.width, max_logo[1] / logo.height)
    logo_box = logo.resize((round(logo.width * scale), round(logo.height * scale)),
                           Image.Resampling.LANCZOS)
    pos = ((box_size[0] - logo_box.width) // 2, (box_size[1] - logo_box.height) // 2)
    box_art.alpha_composite(logo_box, pos)
    box_path = OUT_DIR / "box-art-1080x1080.png"
    box_art.convert("RGB").save(box_path, format="PNG", optimize=True)
    paths.append(box_path)

    poster_size = (720, 1080)
    poster = gradient(poster_size).convert("RGBA")
    max_logo = (580, 580)
    scale = min(max_logo[0] / logo.width, max_logo[1] / logo.height)
    logo_box = logo.resize((round(logo.width * scale), round(logo.height * scale)),
                           Image.Resampling.LANCZOS)
    pos = ((poster_size[0] - logo_box.width) // 2, 185)
    poster.alpha_composite(logo_box, pos)
    name_font = load_font(66)
    draw = ImageDraw.Draw(poster)
    name = "Aavija"
    bbox = draw.textbbox((0, 0), name, font=name_font)
    name_width = bbox[2] - bbox[0]
    name_y = 800
    draw.text(((poster_size[0] - name_width) / 2, name_y - bbox[1]), name,
              font=name_font, fill=WHITE)
    poster_path = OUT_DIR / "poster-720x1080.png"
    poster.convert("RGB").save(poster_path, format="PNG", optimize=True)
    paths.append(poster_path)
    return paths


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    files = ordered_raw_files()
    if not files:
        raise SystemExit(f"No PNG screenshots found in {RAW_DIR}")
    if len(files) > len(CAPTIONS):
        print(f"Note: found {len(files)} screenshots; only the first five captions are defined.")

    rows: list[tuple[str, str, str, tuple[int, int], int]] = []
    skipped: list[tuple[str, str]] = []
    for index, source in enumerate(files, start=1):
        if index not in CAPTION_MATCHES:
            skipped.append((source.name, SKIP_REASONS.get(index, "No matching caption was supplied.")))
            continue
        caption = CAPTION_MATCHES[index]
        output, placed_size = compose_screenshot(source, caption, index)
        rows.append((output.name, source.name, caption, placed_size,
                     round(output.stat().st_size / 1024)))

    extra_assets = make_brand_assets()

    print("\nStore screenshot outputs")
    print("| Output filename | Source filename | Caption | Final pixels | UI pixels after scale | File size |")
    print("|---|---|---|---:|---:|---:|")
    for output, source, caption, placed, size_kb in rows:
        print(f"| {output} | {source} | {caption} | 1920x1080 | {placed[0]}x{placed[1]} | {size_kb} KB |")

    print("\nExtra assets")
    for path in extra_assets:
        with Image.open(path) as im:
            print(f"| {path.name} | {im.width}x{im.height} | {round(path.stat().st_size / 1024)} KB |")

    if skipped:
        print("\nSkipped screenshots (caption does not match the visible UI)")
        for filename, reason in skipped:
            print(f"- {filename}: {reason}")
        if any(filename.startswith("02-") for filename, _ in skipped):
            print("  It also shows a phone model in the header badge; raw is untouched and no output was made.")
        if any(filename.startswith("03-") for filename, _ in skipped):
            print("  The skipped Settings capture contains a Windows username and two folder paths; it is not included in out/.")

    print("\nPersonal information blurred in output screenshots")
    print("- 01-studio.png: phone model in the header badge, paired-device heading and text, transfer filename, and transfer metadata.")
    print("- 04-setup-guide.png: phone model in the header badge.")

    low = [(output, placed) for output, _, _, placed, _ in rows
           if placed[0] < 1366 or placed[1] < 768]
    if low:
        print("\nScreenshots below the 1366x768 placed-size guide")
        for output, placed in low:
            print(f"- {output}: {placed[0]}x{placed[1]}")
    else:
        print("\nAll placed screenshots are at least 1366x768.")

    oversized = [output for output, _, _, _, size_kb in rows if size_kb >= 5 * 1024]
    if oversized:
        raise SystemExit(f"Output exceeds 5 MB: {', '.join(oversized)}")


if __name__ == "__main__":
    main()
