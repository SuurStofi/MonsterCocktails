"""Draws the hand-drawn UI pieces in UI/art/drawn/ (panels and buttons).

Run: python3 tools/draw_ui.py   (needs Pillow)
The PNGs are used as 9-slice StyleBoxTextures by UI/ui_style.gd and UI/game_theme.tres,
so they can also be redrawn by hand in any paint program: keep the size and keep the
corners inside the margins listed in ui_style.gd (DRAWN_MARGINS).
"""
import math, random
from PIL import Image, ImageDraw, ImageFilter

S = 4  # supersampling
INK = (34, 20, 30, 255)
OUT = "UI/art/drawn/"

def wobble_rect(w, h, inset, radius, seed, amp):
    """Points of a rounded rectangle whose outline wobbles like a hand-drawn line."""
    rnd = random.Random(seed)
    phases = [rnd.uniform(0, 6.28) for _ in range(4)]
    pts = []
    x0, y0, x1, y1 = inset, inset, w - inset, h - inset
    r = radius
    # walk the perimeter: corners are quarter circles
    segs = []
    def arc(cx, cy, a0, a1):
        for i in range(12):
            a = math.radians(a0 + (a1 - a0) * i / 12)
            segs.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    def line(xa, ya, xb, yb):
        n = max(int(math.hypot(xb - xa, yb - ya) / (6 * S)), 2)
        for i in range(n):
            segs.append((xa + (xb - xa) * i / n, ya + (yb - ya) * i / n))
    line(x0 + r, y0, x1 - r, y0); arc(x1 - r, y0 + r, -90, 0)
    line(x1, y0 + r, x1, y1 - r); arc(x1 - r, y1 - r, 0, 90)
    line(x1 - r, y1, x0 + r, y1); arc(x0 + r, y1 - r, 90, 180)
    line(x0, y1 - r, x0, y0 + r); arc(x0 + r, y0 + r, 180, 270)
    cx, cy = w / 2, h / 2
    n = len(segs)
    for i, (x, y) in enumerate(segs):
        t = i / n * 6.283
        d = amp * (0.6 * math.sin(3 * t + phases[0]) + 0.3 * math.sin(7 * t + phases[1]) + 0.25 * math.sin(13 * t + phases[2]))
        dx, dy = x - cx, y - cy
        l = math.hypot(dx, dy) or 1
        pts.append((x + dx / l * d, y + dy / l * d))
    return pts

def draw_piece(name, w, h, fill, line_col=INK, radius=26, seed=1, shade=True, inner=None, press=0):
    W, H = w * S, h * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    inset = 7 * S
    # soft drawn shadow under the shape
    sh = wobble_rect(W, H, inset, radius * S, seed + 5, 2.5 * S)
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).polygon([(x + 2 * S, y + (5 - press) * S) for x, y in sh], fill=(0, 0, 0, 90))
    im.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(2 * S)))
    off = press * S
    pts = [(x, y + off) for x, y in wobble_rect(W, H, inset + 2 * S, radius * S, seed, 2.5 * S)]
    d.polygon(pts, fill=fill)
    if shade:
        # darker marker band along the bottom, lighter streak along the top
        dark = tuple(int(c * 0.78) for c in fill[:3]) + (255,)
        light = tuple(min(255, int(c + (255 - c) * 0.45)) for c in fill[:3]) + (255,)
        mask = Image.new("L", (W, H), 0)
        ImageDraw.Draw(mask).polygon(pts, fill=255)
        band = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        bd = ImageDraw.Draw(band)
        rnd = random.Random(seed + 9)
        # wavy edge, like a marker band coloured in by hand
        top = H * 0.64 + off
        wave = [(x, top + math.sin(x / W * 9 + seed) * 2.2 * S + math.sin(x / W * 23) * 1.2 * S) for x in range(0, W + S * 8, S * 8)]
        bd.polygon(wave + [(W, H), (0, H)], fill=dark)
        hatch = tuple(int(c * 0.66) for c in fill[:3]) + (200,)
        for x in range(-H, W, 11 * S):  # diagonal hatching in the shadow
            bd.line([(x, H), (x + H * 0.45, top + 3 * S)], fill=hatch, width=int(1.6 * S))
        for i in range(3):  # top streaks, like a quick highlight with a marker
            y = inset + (9 + i * 6) * S + off + rnd.randint(-S, S)
            x0 = inset + radius * S * 0.9 + rnd.randint(0, 10 * S)
            x1 = x0 + W * (0.22 - i * 0.06)
            bd.line([(x0, y), (x1, y + rnd.randint(-S, S))], fill=light, width=int((4 - i) * S))
        im.paste(band, (0, 0), Image.composite(band, Image.new("RGBA", (W, H)), mask).split()[3])
    if not shade and fill[0] < 120:
        # faint scribbles on dark panels so they don't look flat
        rnd = random.Random(seed + 4)
        scr = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        sd = ImageDraw.Draw(scr)
        lighter = tuple(min(255, c + 16) for c in fill[:3]) + (255,)
        for i in range(26):
            x = rnd.uniform(0, W); y = rnd.uniform(0, H); l = rnd.uniform(20, 60) * S
            sd.line([(x, y), (x + l, y - l * 0.5)], fill=lighter, width=int(2 * S))
        mask = Image.new("L", (W, H), 0)
        ImageDraw.Draw(mask).polygon(pts, fill=255)
        im.paste(scr, (0, 0), Image.composite(scr, Image.new("RGBA", (W, H)), mask).split()[3])
    if inner:
        ip = [(x, y + off) for x, y in wobble_rect(W, H, inset + 16 * S, max(radius - 10, 8) * S, seed + 3, 2 * S)]
        d.line(ip + [ip[0]], fill=inner, width=3 * S, joint="curve")
    # ink outline, drawn twice with a small offset so it looks like a real pen stroke
    d.line(pts + [pts[0]], fill=line_col, width=6 * S, joint="curve")
    pts2 = [(x, y + off) for x, y in wobble_rect(W, H, inset + 2.5 * S, radius * S, seed + 1, 2.8 * S)]
    d.line(pts2 + [pts2[0]], fill=line_col[:3] + (150,), width=2 * S, joint="curve")
    im = im.resize((w, h), Image.LANCZOS)
    im.save(OUT + name + ".png", optimize=True)

ORANGE = (247, 150, 52, 255)
PURPLE = (138, 84, 196, 255)
GREY = (150, 140, 150, 255)
PANEL = (46, 24, 66, 245)

for key, col in (("orange", ORANGE), ("purple", PURPLE)):
    hover = tuple(min(255, int(c * 1.1 + 10)) for c in col[:3]) + (255,)
    draw_piece(f"button_{key}", 240, 112, col, seed=11)
    draw_piece(f"button_{key}_hover", 240, 112, hover, seed=11)
    draw_piece(f"button_{key}_pressed", 240, 112, tuple(int(c * 0.85) for c in col[:3]) + (255,), seed=11, press=3)
draw_piece("button_disabled", 240, 112, GREY, line_col=(70, 60, 70, 255), seed=11)
draw_piece("panel", 320, 240, PANEL, radius=34, seed=21, shade=False, inner=(247, 150, 52, 200))
draw_piece("panel_light", 320, 240, (250, 232, 190, 255), radius=34, seed=31, shade=False, inner=(200, 150, 90, 180))
draw_piece("chip", 160, 80, PANEL, radius=20, seed=41, shade=False)

def draw_bubble(name, w=200, h=190):
    """Thought/speech bubble with a tail at the bottom, for café customers."""
    W, H = w * S, h * S
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    body_h = int(H * 0.78)
    pts = wobble_rect(W, body_h, 8 * S, 46 * S, 51, 3 * S)
    tail = [(W * 0.42, body_h - 12 * S), (W * 0.30, H - 6 * S), (W * 0.60, body_h - 12 * S)]
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.polygon([(x + 3 * S, y + 5 * S) for x, y in pts], fill=(0, 0, 0, 80))
    sd.polygon([(x + 3 * S, y + 5 * S) for x, y in tail], fill=(0, 0, 0, 80))
    im.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(2 * S)))
    fill = (255, 248, 228, 255)
    d.polygon(pts, fill=fill)
    d.polygon(tail, fill=fill)
    d.line(pts + [pts[0]], fill=INK, width=6 * S, joint="curve")
    d.line([tail[0], tail[1], tail[2]], fill=INK, width=6 * S, joint="curve")
    d.line([(tail[0][0] + 4 * S, tail[0][1] - 2 * S), (tail[2][0] - 4 * S, tail[2][1] - 2 * S)], fill=fill, width=8 * S)
    im = im.resize((w, h), Image.LANCZOS)
    im.save(OUT + name + ".png", optimize=True)

draw_bubble("bubble")
print("done")
