#!/usr/bin/env python3
"""Frame current Aavija Android screens in a consistent Play Store set."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
OUTS = [ROOT / "fastlane/metadata/android" / locale / "images/phoneScreenshots"
        for locale in ("en-US", "en-GB")]
SOURCES = [
    (Path("/tmp/aavija_onboard1.png"), "Meet your new setup guide", "A quick, cinematic walkthrough", (31, 62, 142), ("6 SIMPLE STEPS", "SET UP AT YOUR PACE")),
    (Path("/tmp/aavija_permission.png"), "Camera stays on-device", "Practice gestures without recording or sending frames", (4, 112, 104), ("NO VIDEO SAVED", "PRACTICE ONLY")),
    (Path("/tmp/aavija_practice.png"), "Close to GRAB", "Open to RELEASE. Your hand is the shortcut.", (0, 104, 126), ("REAL HAND TRACKING", "NO TOUCH DEMO")),
    (Path("/tmp/aavija_dashboard.png"), "Find devices over Wi-Fi", "Pair once. Share directly between your devices.", (4, 93, 122), ("PHONE  •  MAC  •  PC", "NO CLOUD HOPS")),
    (Path("/tmp/aavija_pairing_pin.png"), "Same Wi-Fi. One secure PIN.", "Pair once, then send directly between your devices.", (16, 91, 118), ("ONE-TIME CODE", "SAMPLE SCREEN")),
]

W, H = 1440, 2560
FONT = "/System/Library/Fonts/Supplemental/Arial.ttf"
BOLD = "/System/Library/Fonts/Supplemental/Arial Bold.ttf"

def font(size, bold=False):
    path = BOLD if bold else FONT
    return ImageFont.truetype(path, size) if Path(path).exists() else ImageFont.load_default()

def rounded_mask(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0]-1, size[1]-1), radius=radius, fill=255)
    return mask

def wrap(draw, text, fnt, max_width):
    lines, current = [], ""
    for word in text.split():
        test = f"{current} {word}".strip()
        if draw.textbbox((0, 0), test, font=fnt)[2] <= max_width:
            current = test
        else:
            if current: lines.append(current)
            current = word
    if current: lines.append(current)
    return lines

def make_pairing_screen(path):
    """A readable in-app pairing screen with a clearly labeled sample PIN."""
    w,h=1080,2400
    im=Image.new("RGB",(w,h),(4,16,28)); d=ImageDraw.Draw(im)
    for y in range(h):
        t=y/h
        d.line((0,y,w,y),fill=(int(13*(1-t)+4*t),int(66*(1-t)+16*t),int(82*(1-t)+28*t)))
    d.text((64,45),"9:41",font=font(36,True),fill="#EAF6FB")
    d.text((760,45),"●  Wi-Fi  100%",font=font(27,True),fill="#EAF6FB")
    d.rounded_rectangle((54,165,1026,180),radius=7,fill="#6FE0F2")
    d.rounded_rectangle((102,250,350,320),radius=30,fill="#071A29",outline="#315F6C",width=2)
    d.text((132,270),"SETUP  •  5 OF 6",font=font(25,True),fill="#6FE0F2")
    d.text((72,395),"Same Wi-Fi.",font=font(67,True),fill="#EAF6FB")
    d.text((72,485),"One secure PIN.",font=font(67,True),fill="#EAF6FB")
    d.multiline_text((76,600),"Connect your phone and computer to the same\nWi-Fi, then enter the one-time code.",font=font(33),fill="#93B4C2",spacing=12)
    d.rounded_rectangle((52,825,1028,2040),radius=40,fill="#091D2A",outline="#286174",width=3)
    d.ellipse((105,890,185,970),fill="#12495A",outline="#6FE0F2",width=3)
    d.arc((126,911,164,950),205,335,fill="#6FE0F2",width=5)
    d.arc((134,920,156,944),205,335,fill="#6FE0F2",width=4)
    d.text((215,887),"Same network",font=font(38,True),fill="#EAF6FB")
    d.text((215,940),"Aavija devices found on Wi-Fi",font=font(26),fill="#93B4C2")
    for y,title,detail in ((1060,"This computer","Ready to pair securely"),(1235,"Phone","Enter the PIN shown here")):
        d.rounded_rectangle((105,y,975,y+135),radius=22,fill="#102B39",outline="#31515D",width=2)
        d.text((145,y+22),title,font=font(34,True),fill="#EAF6FB")
        d.text((145,y+76),detail,font=font(25),fill="#93B4C2")
    d.text((110,1450),"SAMPLE PIN",font=font(25,True),fill="#6FE0F2")
    x=110
    for c in "482915":
        d.rounded_rectangle((x,1510,x+115,1655),radius=20,fill="#112A38",outline="#6FE0F2",width=3)
        bbox=d.textbbox((0,0),c,font=font(68,True))
        d.text((x+(115-bbox[2])/2,1535),c,font=font(68,True),fill="#EAF6FB")
        x+=137
    d.text((110,1715),"Example only — your PIN is unique every time.",font=font(24),fill="#93B4C2")
    d.rounded_rectangle((105,1820,975,1940),radius=58,fill="#EAF6FB")
    txt="Confirm pairing"; b=d.textbbox((0,0),txt,font=font(34,True))
    d.text(((w-(b[2]-b[0]))/2,1853),txt,font=font(34,True),fill="#04101C")
    im.save(path)

def render(src_path, title, subtitle, accent, chips, out_path):
    if not src_path.exists():
        raise FileNotFoundError(src_path)
    # Matching luminous teal/blue backdrop with a rounded gradient hero panel.
    bg = Image.new("RGB", (W, H), (3, 13, 24))
    pix = bg.load()
    for y in range(H):
        t = y / H
        base = tuple(int(c * (1 - .32*t) + (3, 13, 24)[i] * (.32*t)) for i, c in enumerate(accent))
        for x in range(W):
            dx, dy = (x-W*.5)/(W*.82), (y-H*.36)/(H*.68)
            glow = max(0.0, 1.0-(dx*dx+dy*dy)**.5) * .28
            pix[x, y] = tuple(min(255, int(v + (76, 206, 225)[i]*glow)) for i, v in enumerate(base))
    panel = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    pd = ImageDraw.Draw(panel)
    top=tuple(min(255,c+16) for c in accent)
    bottom=tuple(max(0,int(c*.62)) for c in accent)
    for yy in range(64,H-64):
        t=(yy-64)/(H-128)
        col=tuple(int(top[i]*(1-t)+bottom[i]*t) for i in range(3))
        pd.line((58,yy,W-58,yy),fill=(*col,255))
    mask=Image.new("L",(W,H),0)
    ImageDraw.Draw(mask).rounded_rectangle((58,64,W-58,H-64),radius=38,fill=255)
    panel.putalpha(mask)
    bloom=Image.new("RGBA",(W,H),(0,0,0,0)); bd=ImageDraw.Draw(bloom)
    bd.ellipse((-180,80,500,900),fill=(111,224,242,65))
    bd.ellipse((950,950,1660,1850),fill=(78,115,235,50))
    panel=Image.alpha_composite(panel,bloom.filter(ImageFilter.GaussianBlur(150)))
    ImageDraw.Draw(panel).rounded_rectangle((58,64,W-58,H-64),radius=38,outline=(255,255,255,75),width=2)
    bg = Image.alpha_composite(bg.convert("RGBA"), panel)
    d = ImageDraw.Draw(bg)
    title_font, sub_font = font( sixty:=58, True), font(29)
    # Branded eyebrow and copy, like the existing Play feature panels.
    eyebrow = "AAVIJA  /  PRIVATE SHARING"
    eb = d.textbbox((0,0),eyebrow,font=font(22,True))
    ey=(W-(eb[2]-eb[0]))//2
    d.rounded_rectangle((ey-24,88,ey+(eb[2]-eb[0])+24,132),radius=22,fill=(4,16,28,125),outline=(140,235,246,130),width=2)
    d.text((ey,96),eyebrow,font=font(22,True),fill=(179,242,249,255))
    y = 177
    for line in wrap(d, title, title_font, 1180):
        box=d.textbbox((0,0),line,font=title_font)
        d.text(((W-(box[2]-box[0]))//2,y),line,font=title_font,fill=(250,253,255,255),stroke_width=1,stroke_fill=(4,16,28,100))
        y += 80
    y += 11
    for line in wrap(d, subtitle, sub_font, 1160):
        box=d.textbbox((0,0),line,font=sub_font)
        d.text(((W-(box[2]-box[0]))//2,y),line,font=sub_font,fill=(225,244,249,240))
        y += 43

    # Two compact feature badges add useful product context around the real UI.
    chip_font=font(20,True)
    gap=24
    widths=[d.textbbox((0,0),t,font=chip_font)[2]+46 for t in chips]
    total=sum(widths)+gap*(len(widths)-1)
    cx=(W-total)//2
    for label,cw in zip(chips,widths):
        d.rounded_rectangle((cx,465,cx+cw,518),radius=26,fill=(4,16,28,155),outline=(160,236,246,110),width=2)
        d.ellipse((cx+13,481,cx+31,499),fill=(111,224,242,255))
        d.text((cx+40,478),label,font=chip_font,fill=(238,250,253,255))
        cx+=cw+gap

    phone_w, phone_h = 780, 1732
    px, py = (W-phone_w)//2, 575
    # Shadow, graphite titanium rim, dark bezel.
    shadow=Image.new("RGBA",(W,H),(0,0,0,0)); sd=ImageDraw.Draw(shadow)
    sd.rounded_rectangle((px-16,py+18,px+phone_w+16,py+phone_h+28),radius=106,fill=(0,0,0,170))
    shadow=shadow.filter(ImageFilter.GaussianBlur(28)); bg=Image.alpha_composite(bg,shadow)
    d=ImageDraw.Draw(bg)
    d.rounded_rectangle((px,py,px+phone_w,py+phone_h),radius=98,fill=(12,17,25,255),outline=(98,119,140,255),width=4)
    bezel=24
    screen=Image.open(src_path).convert("RGB").resize((phone_w-2*bezel,phone_h-2*bezel),Image.Resampling.LANCZOS).convert("RGBA")
    mask=rounded_mask(screen.size,76); screen.putalpha(mask)
    bg.alpha_composite(screen,(px+bezel,py+bezel))
    d=ImageDraw.Draw(bg)
    # Minimal camera island keeps the UI framing consistent across every shot.
    island_w,island_h=204,42
    ix=px+(phone_w-island_w)//2; iy=py+18
    d.rounded_rectangle((ix,iy,ix+island_w,iy+island_h),radius=22,fill=(3,7,13,255),outline=(26,37,51,255),width=2)
    d.ellipse((ix+island_w-37,iy+12,ix+island_w-18,iy+31),fill=(14,39,58,255))
    d.ellipse((ix+island_w-31,iy+18,ix+island_w-24,iy+25),fill=(0,150,205,220))
    # Bottom home indicator.
    bg.convert("RGB").save(out_path,optimize=True)

def main():
    make_pairing_screen(Path("/tmp/aavija_pairing_pin_screen.png"))
    SOURCES[-1] = (Path("/tmp/aavija_pairing_pin_screen.png"), *SOURCES[-1][1:])
    # Hold source pixels before replacing the old, visually mixed listing set.
    sources=[(Image.open(src).convert("RGB"),title,subtitle,accent,chips)
             for src,title,subtitle,accent,chips in SOURCES]
    for folder in OUTS:
        folder.mkdir(parents=True,exist_ok=True)
        for old in folder.glob("*.png"):
            old.unlink()
        for index,(src,title,subtitle,accent,chips) in enumerate(sources,1):
            temp=Path(f"/tmp/aavija_play_shot_{index}.png")
            src.save(temp)
            render(temp,title,subtitle,accent,chips,folder/f"{index}.png")

if __name__ == "__main__": main()
