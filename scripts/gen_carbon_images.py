#!/usr/bin/env python3
"""Generate Full-OLED TWRP Carbon image assets while preserving twres/images_stock/."""
import math
import os
import shutil
from PIL import Image, ImageDraw, ImageFont

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TW = os.path.join(PROJ, "twres")
IMG_LIVE = os.path.join(TW, "images")
IMG_STOCK = os.path.join(TW, "images_stock")
IMG_CARBON = os.path.join(TW, "images_carbon")
FONT_PATH = os.path.join(TW, "fonts", "RobotoCondensed-Regular.ttf")

# Full-OLED Carbon Palette (Zero blue!)
BG_CARD = (17, 19, 24, 255)      # #111318 matte carbon surface
BG_CARD_DARK = (13, 15, 20, 255) # #0D0F14 deep carbon header/tab
BG_TRACK = (20, 23, 30, 255)     # #14171E track
BORDER = (42, 48, 60, 255)       # #2A303C crisp hairline
BORDER_MUTED = (75, 85, 99, 255) # #4B5563 checkbox/radio outline
SILVER = (229, 231, 235, 255)    # #E5E7EB brushed silver
SILVER_DIM = (156, 163, 175, 255)# #9CA3AF secondary metallic
WHITE = (245, 246, 248, 255)     # #F5F6F8 crisp white
PURE_BLACK = (0, 0, 0, 255)      # #000000 OLED black
TRANSPARENT = (0, 0, 0, 0)


def ss(w, h, scale=4):
    img = Image.new("RGBA", (w * scale, h * scale), TRANSPARENT)
    return img, ImageDraw.Draw(img), scale


def save_ss(img, w, h, name):
    out = img.resize((w, h), Image.Resampling.LANCZOS)
    out.save(os.path.join(IMG_CARBON, name), "PNG", optimize=True)


def neutralize_blue(src_path, dst_path):
    """Replace TWRP cyan/blue pixels with brushed silver while preserving alpha."""
    im = Image.open(src_path).convert("RGBA")
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0 and b > r + 30 and b > 80:
                lum = int(0.2126 * r + 0.7152 * g + 0.0722 * b)
                # Map blue accent cleanly to bright crisp silver
                v = max(185, min(245, int(lum * 1.18 + 75)))
                px[x, y] = (v, v + 1 if v < 254 else 255, min(255, v + 3), a)
    im.save(dst_path, "PNG", optimize=True)


def draw_button(name, w, h, margin=8, radius=28, stroke=2):
    im, d, s = ss(w, h)
    m = margin * s
    r = radius * s
    st = stroke * s
    d.rounded_rectangle([m, m, w * s - m - 1, h * s - m - 1],
                        radius=r, fill=BG_CARD, outline=BORDER, width=st)
    # Subtle top metallic edge highlight for tactile OLED depth
    d.line([m + r, m + st + 1, w * s - m - r, m + st + 1],
           fill=(255, 255, 255, 22), width=max(1, s // 2))
    save_ss(im, w, h, name)


def draw_carbon_emblem(d, cx, cy, target_h, s):
    """Exact vector recreation of the original Carbon logo:
    hexagonal open 'C' (hollow top/bottom trapezoids + left chevron)
    with a 3-hexagon honeycomb triad at the top-right."""
    k = target_h / 77.0
    sw = max(2, int(round(4.2 * k)))

    def pt(px, py):
        return (cx + (px - 45.0) * k, cy + (py - 49.5) * k)

    def flat_hex(hx, hy, hr):
        pts = [pt(hx + hr * math.cos(math.radians(a)), hy + hr * math.sin(math.radians(a)))
               for a in (0, 60, 120, 180, 240, 300)]
        _draw_rounded_line(d, pts + [pts[0]], WHITE, sw)

    # 3-hexagon honeycomb triad (top-right)
    r_hex = 10.5
    h_hex = r_hex * math.sqrt(3)
    flat_hex(50.0, 29.0, r_hex)
    flat_hex(50.0 + 1.5 * r_hex, 29.0 - 0.5 * h_hex, r_hex)
    flat_hex(50.0 + 1.5 * r_hex, 29.0 + 0.5 * h_hex, r_hex)

    # Hexagonal open 'C' (bottom-left)
    top_trap = [pt(25.5, 43.5), pt(50.5, 43.5), pt(56.0, 54.0), pt(20.0, 54.0), pt(25.5, 43.5)]
    bot_trap = [pt(20.0, 75.0), pt(56.0, 75.0), pt(50.5, 85.5), pt(25.5, 85.5), pt(20.0, 75.0)]
    left_chev = [pt(20.0, 54.0), pt(14.0, 64.5), pt(20.0, 75.0)]
    _draw_rounded_line(d, top_trap, WHITE, sw)
    _draw_rounded_line(d, bot_trap, WHITE, sw)
    _draw_rounded_line(d, left_chev, WHITE, sw)


def draw_logo():
    w, h = 184, 256
    im, d, s = ss(w, h)
    # Center emblem in y=72..256 header band (below 72px status bar)
    draw_carbon_emblem(d, (w * s) / 2, 164 * s, 114 * s, s)
    save_ss(im, w, h, "logo.png")


def draw_splashlogo():
    w, h = 500, 500
    im, d, s = ss(w, h)
    draw_carbon_emblem(d, (w * s) / 2, (h * s) / 2, 340 * s, s)
    save_ss(im, w, h, "splashlogo.png")


def _draw_rounded_line(d, pts, color, width):
    d.line(pts, fill=color, width=width, joint="curve")
    r = width / 2.0
    for x, y in pts:
        d.ellipse([x - r, y - r, x + r, y + r], fill=color)


def _draw_main_card_base(w, h, s):
    im = Image.new("RGBA", (w * s, h * s), TRANSPARENT)
    d = ImageDraw.Draw(im)
    mx, my, r, st = 12 * s, 10 * s, 30 * s, 2 * s
    fill = (15, 17, 21, 255)      # #0F1115 OLED card
    border = (38, 42, 51, 255)    # #262A33 crisp hairline
    d.rounded_rectangle([mx, my, w * s - mx - 1, h * s - my - 1],
                        radius=r, fill=fill, outline=border, width=st)
    # Subtle top metallic edge highlight
    d.line([mx + r, my + st + 1, w * s - mx - r, my + st + 1],
           fill=(255, 255, 255, 20), width=max(1, s // 2))
    return im, d


def _icon_install(d, cx, cy, s, col, sw):
    # Downward arrow into open tray
    _draw_rounded_line(d, [(cx, cy - 34 * s), (cx, cy + 12 * s)], col, sw)
    _draw_rounded_line(d, [(cx - 18 * s, cy - 6 * s), (cx, cy + 12 * s), (cx + 18 * s, cy - 6 * s)], col, sw)
    _draw_rounded_line(d, [
        (cx - 32 * s, cy + 14 * s),
        (cx - 32 * s, cy + 28 * s),
        (cx + 32 * s, cy + 28 * s),
        (cx + 32 * s, cy + 14 * s),
    ], col, sw)


def _icon_wipe(d, cx, cy, s, col, sw):
    # Trash can with lid + handle + 2 vertical bars
    _draw_rounded_line(d, [(cx - 32 * s, cy - 20 * s), (cx + 32 * s, cy - 20 * s)], col, sw)
    _draw_rounded_line(d, [
        (cx - 13 * s, cy - 20 * s),
        (cx - 13 * s, cy - 32 * s),
        (cx + 13 * s, cy - 32 * s),
        (cx + 13 * s, cy - 20 * s),
    ], col, sw)
    d.rounded_rectangle([cx - 24 * s, cy - 20 * s, cx + 24 * s, cy + 32 * s],
                        radius=8 * s, outline=col, width=sw)
    _draw_rounded_line(d, [(cx - 9 * s, cy - 4 * s), (cx - 9 * s, cy + 18 * s)], col, sw)
    _draw_rounded_line(d, [(cx + 9 * s, cy - 4 * s), (cx + 9 * s, cy + 18 * s)], col, sw)


def _icon_backup(d, cx, cy, s, col, sw):
    # Tray/inbox with upward arrow
    _draw_rounded_line(d, [(cx, cy + 8 * s), (cx, cy - 32 * s)], col, sw)
    _draw_rounded_line(d, [(cx - 18 * s, cy - 14 * s), (cx, cy - 32 * s), (cx + 18 * s, cy - 14 * s)], col, sw)
    tray = [
        (cx - 18 * s, cy - 2 * s),
        (cx - 34 * s, cy + 10 * s),
        (cx - 34 * s, cy + 26 * s),
        (cx + 34 * s, cy + 26 * s),
        (cx + 34 * s, cy + 10 * s),
        (cx + 18 * s, cy - 2 * s),
    ]
    _draw_rounded_line(d, tray, col, sw)
    _draw_rounded_line(d, [
        (cx - 32 * s, cy + 10 * s),
        (cx - 14 * s, cy + 10 * s),
        (cx - 8 * s, cy + 17 * s),
        (cx + 8 * s, cy + 17 * s),
        (cx + 14 * s, cy + 10 * s),
        (cx + 32 * s, cy + 10 * s),
    ], col, sw)


def _icon_restore(d, cx, cy, s, col, sw):
    # Counter-clockwise history arc + arrowhead + clock hands
    r = 30 * s
    d.arc([cx - r, cy - r, cx + r, cy + r], start=215, end=145, fill=col, width=sw)
    # Arrowhead at ~215 deg (top-left) pointing down-left
    ang = math.radians(215)
    ax, ay = cx + r * math.cos(ang), cy + r * math.sin(ang)
    _draw_rounded_line(d, [(ax - 4 * s, ay - 15 * s), (ax, ay), (ax + 15 * s, ay - 2 * s)], col, sw)
    # Clock hands
    _draw_rounded_line(d, [(cx, cy - 18 * s), (cx, cy + 2 * s), (cx + 14 * s, cy + 10 * s)], col, sw)


def _icon_mount(d, cx, cy, s, col, sw):
    # Drive enclosure trapezoid + front bay with 2 dots
    pts = [
        (cx - 24 * s, cy - 24 * s),
        (cx + 24 * s, cy - 24 * s),
        (cx + 34 * s, cy + 4 * s),
        (cx - 34 * s, cy + 4 * s),
        (cx - 24 * s, cy - 24 * s),
    ]
    _draw_rounded_line(d, pts, col, sw)
    d.rounded_rectangle([cx - 34 * s, cy + 4 * s, cx + 34 * s, cy + 26 * s],
                        radius=6 * s, outline=col, width=sw)
    dr = 3.5 * s
    for dx in (10, 22):
        d.ellipse([cx + dx * s - dr, cy + 15 * s - dr, cx + dx * s + dr, cy + 15 * s + dr], fill=col)


def _icon_settings(d, cx, cy, s, col, sw):
    # 8-tooth gear outline with center hole
    pts = []
    n = 8
    r_out = 33 * s
    r_in = 24 * s
    for i in range(n):
        base = math.radians(i * (360.0 / n) - 90)
        half_out = math.radians(9)
        half_in = math.radians(13)
        pts.append((cx + r_in * math.cos(base - half_in), cy + r_in * math.sin(base - half_in)))
        pts.append((cx + r_out * math.cos(base - half_out), cy + r_out * math.sin(base - half_out)))
        pts.append((cx + r_out * math.cos(base + half_out), cy + r_out * math.sin(base + half_out)))
        pts.append((cx + r_in * math.cos(base + half_in), cy + r_in * math.sin(base + half_in)))
    pts.append(pts[0])
    _draw_rounded_line(d, pts, col, max(2, int(sw * 0.85)))
    hr = 12 * s
    d.ellipse([cx - hr, cy - hr, cx + hr, cy + hr], outline=col, width=sw)


def _icon_advanced(d, cx, cy, s, col, sw):
    # Rounded terminal rectangle with >_
    d.rounded_rectangle([cx - 34 * s, cy - 28 * s, cx + 34 * s, cy + 28 * s],
                        radius=10 * s, outline=col, width=sw)
    _draw_rounded_line(d, [
        (cx - 18 * s, cy - 12 * s),
        (cx - 3 * s, cy),
        (cx - 18 * s, cy + 12 * s),
    ], col, sw)
    _draw_rounded_line(d, [(cx + 4 * s, cy + 12 * s), (cx + 20 * s, cy + 12 * s)], col, sw)


def _icon_reboot(d, cx, cy, s, col, sw):
    # Power symbol: open circle + top vertical bar
    r = 28 * s
    d.arc([cx - r, cy - r + 4 * s, cx + r, cy + r + 4 * s], start=308, end=232, fill=col, width=sw)
    _draw_rounded_line(d, [(cx, cy - 32 * s), (cx, cy - 2 * s)], col, sw)


def draw_main_icons():
    w, h = 96, 96
    s = 4
    col = (216, 220, 227, 255)  # #D8DCE3 minimalist silver-white
    sw = int(5.5 * s)
    cx, cy = (w * s) / 2, (h * s) / 2
    specs = [
        ("icon_install.png", _icon_install),
        ("icon_wipe.png", _icon_wipe),
        ("icon_backup.png", _icon_backup),
        ("icon_restore.png", _icon_restore),
        ("icon_mount.png", _icon_mount),
        ("icon_settings.png", _icon_settings),
        ("icon_advanced.png", _icon_advanced),
        ("icon_reboot.png", _icon_reboot),
    ]
    for name, fn in specs:
        im = Image.new("RGBA", (w * s, h * s), TRANSPARENT)
        d = ImageDraw.Draw(im)
        fn(d, cx, cy, s, col, sw)
        save_ss(im, w, h, name)
    return [name for name, _ in specs]


def draw_ota_icon():
    w, h = 160, 160
    s = 4
    im = Image.new("RGBA", (w * s, h * s), TRANSPARENT)
    d = ImageDraw.Draw(im)
    col = (229, 231, 235, 255)  # #E5E7EB brushed silver
    sw = 7 * s
    cx, cy = (w * s) / 2, (h * s) / 2
    r = 58 * s
    # Two sleek curved update arcs forming a circle
    d.arc([cx - r, cy - r, cx + r, cy + r], start=205, end=335, fill=col, width=sw)
    d.arc([cx - r, cy - r, cx + r, cy + r], start=25, end=155, fill=col, width=sw)
    # Arrowhead on top arc (at 335 deg, pointing clockwise/down-right)
    a1 = math.radians(335)
    x1, y1 = cx + r * math.cos(a1), cy + r * math.sin(a1)
    _draw_rounded_line(d, [(x1 - 15 * s, y1 - 8 * s), (x1, y1), (x1 - 4 * s, y1 - 18 * s)], col, max(2, int(sw * 0.85)))
    # Arrowhead on bottom arc (at 155 deg, pointing clockwise/up-left)
    a2 = math.radians(155)
    x2, y2 = cx + r * math.cos(a2), cy + r * math.sin(a2)
    _draw_rounded_line(d, [(x2 + 15 * s, y2 + 8 * s), (x2, y2), (x2 + 4 * s, y2 + 18 * s)], col, max(2, int(sw * 0.85)))
    # Centered downward install arrow inside
    _draw_rounded_line(d, [(cx, cy - 26 * s), (cx, cy + 20 * s)], col, sw)
    _draw_rounded_line(d, [(cx - 18 * s, cy + 2 * s), (cx, cy + 20 * s), (cx + 18 * s, cy + 2 * s)], col, sw)
    save_ss(im, w, h, "icon_ota.png")
    return "icon_ota.png"


def draw_splash_wordmark():
    w, h = 708, 96
    im, d, s = ss(w, h)
    font = ImageFont.truetype(FONT_PATH, 72 * s)
    text = "TWRP CARBON"
    bbox = d.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w * s - tw) / 2 - bbox[0]
    ty = (h * s - th) / 2 - bbox[1]
    d.text((tx, ty), text, font=font, fill=WHITE)
    save_ss(im, w, h, "splashteamwin.png")


def draw_slider_assets():
    w, h = 936, 192
    # Track
    im, d, s = ss(w, h)
    pad_y = 48 * s
    d.rounded_rectangle([12 * s, pad_y, w * s - 12 * s, h * s - pad_y],
                        radius=48 * s, fill=BG_CARD, outline=BORDER, width=2 * s)
    save_ss(im, w, h, "slider.png")

    # Used track
    im, d, s = ss(w, h)
    d.rounded_rectangle([12 * s, pad_y, w * s - 12 * s, h * s - pad_y],
                        radius=48 * s, fill=(38, 43, 54, 255), outline=SILVER_DIM, width=2 * s)
    save_ss(im, w, h, "slider_used.png")

    # Thumb (288x192)
    tw, th = 288, 192
    im, d, s = ss(tw, th)
    d.rounded_rectangle([14 * s, 32 * s, tw * s - 14 * s, th * s - 32 * s],
                        radius=64 * s, fill=WHITE, outline=SILVER_DIM, width=2 * s)
    # Crisp dark >>> chevrons
    cy = (th * s) / 2
    for dx in (-38, 0, 38):
        cx = (tw * s) / 2 + dx * s
        pts = [(cx - 12 * s, cy - 22 * s), (cx + 12 * s, cy), (cx - 12 * s, cy + 22 * s)]
        d.line(pts, fill=PURE_BLACK, width=9 * s, joint="curve")
    save_ss(im, tw, th, "slider_touch.png")


def draw_progress_assets():
    w, h = 1008, 64
    py = 22
    # Empty
    im, d, s = ss(w, h)
    d.rounded_rectangle([8 * s, py * s, w * s - 8 * s, (h - py) * s],
                        radius=10 * s, fill=BG_TRACK, outline=BORDER, width=2 * s)
    save_ss(im, w, h, "progress_empty.png")

    # Fill
    im, d, s = ss(w, h)
    d.rounded_rectangle([8 * s, py * s, w * s - 8 * s, (h - py) * s],
                        radius=10 * s, fill=WHITE)
    save_ss(im, w, h, "progress_fill.png")

    # Indeterminate 001..012
    seg_w = 240
    track_start = 8
    track_end = w - 8
    span = (track_end - track_start) - seg_w
    for idx in range(1, 13):
        im, d, s = ss(w, h)
        d.rounded_rectangle([track_start * s, py * s, track_end * s, (h - py) * s],
                            radius=10 * s, fill=BG_TRACK, outline=BORDER, width=2 * s)
        t = (idx - 1) / 11.0
        sx = track_start + span * t
        d.rounded_rectangle([sx * s, py * s, (sx + seg_w) * s, (h - py) * s],
                            radius=10 * s, fill=WHITE)
        save_ss(im, w, h, f"indeterminate{idx:03d}.png")


def draw_checkbox_radio_handle_fab():
    # Checkboxes (72x96)
    w, h = 72, 96
    cx, cy = w / 2, h / 2
    hs = 22
    im, d, s = ss(w, h)
    d.rounded_rectangle([(cx - hs) * s, (cy - hs) * s, (cx + hs) * s, (cy + hs) * s],
                        radius=9 * s, fill=BG_CARD, outline=BORDER_MUTED, width=3 * s)
    save_ss(im, w, h, "checkbox_false.png")

    im, d, s = ss(w, h)
    d.rounded_rectangle([(cx - hs) * s, (cy - hs) * s, (cx + hs) * s, (cy + hs) * s],
                        radius=9 * s, fill=WHITE, outline=WHITE, width=2 * s)
    check = [((cx - 12) * s, (cy + 1) * s), ((cx - 3) * s, (cy + 11) * s), ((cx + 13) * s, (cy - 10) * s)]
    d.line(check, fill=PURE_BLACK, width=5 * s, joint="curve")
    save_ss(im, w, h, "checkbox_true.png")

    # Radios (72x96)
    r = 22
    im, d, s = ss(w, h)
    d.ellipse([(cx - r) * s, (cy - r) * s, (cx + r) * s, (cy + r) * s],
              fill=BG_CARD, outline=BORDER_MUTED, width=3 * s)
    save_ss(im, w, h, "radio_false.png")

    im, d, s = ss(w, h)
    d.ellipse([(cx - r) * s, (cy - r) * s, (cx + r) * s, (cy + r) * s],
              fill=BG_CARD, outline=WHITE, width=3 * s)
    ir = 11
    d.ellipse([(cx - ir) * s, (cy - ir) * s, (cx + ir) * s, (cy + ir) * s], fill=WHITE)
    save_ss(im, w, h, "radio_true.png")

    # Scrollbar handle (72x108)
    hw, hh = 72, 108
    im, d, s = ss(hw, hh)
    d.rounded_rectangle([24 * s, 10 * s, 48 * s, (hh - 10) * s], radius=12 * s, fill=WHITE)
    save_ss(im, hw, hh, "handle.png")

    # FAB select folder (216x192)
    fw, fh = 216, 192
    fcx, fcy, fr = fw / 2, fh / 2, 74
    im, d, s = ss(fw, fh)
    d.ellipse([(fcx - fr) * s, (fcy - fr) * s, (fcx + fr) * s, (fcy + fr) * s],
              fill=WHITE, outline=SILVER_DIM, width=2 * s)
    fcheck = [((fcx - 26) * s, (fcy + 2) * s), ((fcx - 6) * s, (fcy + 22) * s), ((fcx + 28) * s, (fcy - 20) * s)]
    d.line(fcheck, fill=PURE_BLACK, width=9 * s, joint="curve")
    save_ss(im, fw, fh, "fab_selectfolder.png")


def draw_tabs_and_sort():
    for name, w, h in [
        ("tab_3.png", 312, 128),
        ("tab_4.png", 225, 128),
        ("sort_empty.png", 312, 128),
    ]:
        im, d, s = ss(w, h)
        d.rounded_rectangle([6 * s, 12 * s, (w - 6) * s, (h - 12) * s],
                            radius=18 * s, fill=BG_CARD_DARK, outline=BORDER, width=2 * s)
        save_ss(im, w, h, name)

    for name, up in [("sort_asc.png", True), ("sort_desc.png", False)]:
        w, h = 312, 128
        im, d, s = ss(w, h)
        d.rounded_rectangle([6 * s, 12 * s, (w - 6) * s, (h - 12) * s],
                            radius=18 * s, fill=BG_CARD_DARK, outline=BORDER, width=2 * s)
        cx, cy = (w * s) / 2, (h * s) / 2
        if up:
            pts = [(cx - 16 * s, cy + 8 * s), (cx, cy - 10 * s), (cx + 16 * s, cy + 8 * s)]
        else:
            pts = [(cx - 16 * s, cy - 8 * s), (cx, cy + 10 * s), (cx + 16 * s, cy - 8 * s)]
        d.line(pts, fill=WHITE, width=4 * s, joint="curve")
        save_ss(im, w, h, name)


def main():
    # 1. Preserve original stock PNGs once
    if not os.path.exists(IMG_STOCK):
        shutil.copytree(IMG_LIVE, IMG_STOCK)
        print(f"Backed up stock images -> {IMG_STOCK}")

    # 2. Rebuild images_carbon from images_stock (neutralize any TWRP blue)
    if os.path.exists(IMG_CARBON):
        shutil.rmtree(IMG_CARBON)
    os.makedirs(IMG_CARBON, exist_ok=True)
    for name in sorted(os.listdir(IMG_STOCK)):
        src = os.path.join(IMG_STOCK, name)
        dst = os.path.join(IMG_CARBON, name)
        if os.path.isfile(src) and name.lower().endswith(".png"):
            neutralize_blue(src, dst)
        elif os.path.isfile(src):
            shutil.copy2(src, dst)

    # 3. Redraw hero assets in Full-OLED Carbon style
    draw_button("main_button.png", 504, 288, margin=10, radius=30, stroke=2)
    draw_button("main_button_half_height.png", 504, 192, margin=8, radius=28, stroke=2)
    draw_button("main_button_half_height_full_width.png", 1008, 192, margin=8, radius=28, stroke=2)
    draw_logo()
    draw_splashlogo()
    draw_splash_wordmark()
    draw_slider_assets()
    draw_progress_assets()
    draw_checkbox_radio_handle_fab()
    draw_tabs_and_sort()
    icon_files = draw_main_icons()
    ota_icon = draw_ota_icon()

    # 4. Verify EVERY stock PNG dimension matches stock exactly + 8 icon_*.png (96x96) + icon_ota.png (160x160)
    stock_files = sorted(f for f in os.listdir(IMG_STOCK) if f.lower().endswith(".png"))
    carbon_files = sorted(f for f in os.listdir(IMG_CARBON) if f.lower().endswith(".png"))
    expected_carbon = sorted(stock_files + icon_files + [ota_icon])
    assert expected_carbon == carbon_files, f"Mismatch: {len(expected_carbon)} vs {len(carbon_files)}"
    for name in stock_files:
        sw, sh = Image.open(os.path.join(IMG_STOCK, name)).size
        cw, ch = Image.open(os.path.join(IMG_CARBON, name)).size
        assert (sw, sh) == (cw, ch), f"Size mismatch for {name}: stock=({sw},{sh}) carbon=({cw},{ch})"
    for name in icon_files:
        cw, ch = Image.open(os.path.join(IMG_CARBON, name)).size
        assert (cw, ch) == (96, 96), f"Size mismatch for {name}: expected (96,96), got ({cw},{ch})"
    ow, oh = Image.open(os.path.join(IMG_CARBON, ota_icon)).size
    assert (ow, oh) == (160, 160), f"Size mismatch for {ota_icon}: expected (160,160), got ({ow},{oh})"
    print(f"Verified {len(stock_files)} stock-matched + {len(icon_files)} main icons + 1 OTA icon ({len(carbon_files)} total)!")

    # 5. Remove stale main_btn_*.png from live dir and copy carbon set into twres/images/
    for name in list(os.listdir(IMG_LIVE)):
        if name.startswith("main_btn_") and name.lower().endswith(".png"):
            os.remove(os.path.join(IMG_LIVE, name))
    for name in carbon_files:
        shutil.copy2(os.path.join(IMG_CARBON, name), os.path.join(IMG_LIVE, name))
    print(f"Installed Carbon images -> {IMG_LIVE}")


if __name__ == "__main__":
    main()
