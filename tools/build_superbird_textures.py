"""
Apex Pass — 1970 Plymouth Road Runner Superbird PBR Texture Generator (Pure PIL + math)
Generates razor-sharp 1K/2K automotive textures in assets/textures_superbird/:
  1. superbird_plymouth_decal.png       — crisp white factory rear-quarter 'Plymouth' lettering (RGBA)
  2. superbird_tail_plymouth.png        — satin-black tail panel with metallic 'PLYMOUTH' emblem (RGB)
  3. superbird_wing_decal.png           — alpha-keyed circular 'SUPERBIRD' wing strut decal (RGBA)
  4. superbird_tire_sidewall_albedo.png — Goodyear Polyglas GT F60-15 RWL sidewall (RGB)
  5. superbird_tire_sidewall_normal.png — raised-letter + ribbed sidewall tangent normal map (RGB)
  6. superbird_tire_tread_albedo.png    — deep wet-grip muscle tire tread grooves (RGB)
  7. superbird_tire_tread_normal.png    — crisp tread normal relief (RGB)
  8. superbird_taillight_albedo.png     — fluted ruby-red horizontal lenses + chrome ribs + reverse lights
  9. superbird_taillight_emissive.png   — glowing ruby brake/tail light emission mask
 10. superbird_vinyl_roof_normal.png    — authentic 1970 Mopar cobra/levant pebble-grain vinyl top
 11. superbird_vinyl_roof_rough.png     — micro-sheen roughness map for vinyl roof
 12. superbird_plate_apex70.png         — embossed 1970 APEX • 70 license plate (RGB)
 13. superbird_plate_apex70_normal.png  — embossed plate tangent normal map
 14. superbird_dash_gauges.png          — Rallye 150-MPH speedo / 8000-RPM tach circular cluster
 15. superbird_woodgrain.png            — classic 1970 walnut center console inlay
 16. superbird_nose_grille.png          — recessed dark radiator fins + slats map
"""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops

ROOT = "/home/antigravity/apex_pass_export"
OUT = os.path.join(ROOT, "assets", "textures_superbird")
os.makedirs(OUT, exist_ok=True)

RAW_EMBLEM = "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/41093a16-c738-4bba-be88-29d895ecfffb/superbird_wing_emblem_raw.jpg"

FONT_SERIF_BI = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-BoldItalic.ttf"
FONT_SERIF_B = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
FONT_SANS_B = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FONT_SANS_CB = "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf"
FONT_SANS_CBO = "/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-BoldOblique.ttf"


def height_to_normal(height_img, strength=2.4):
    """Fast pure-PIL finite-difference Sobel height -> tangent-space OpenGL normal map."""
    h = height_img.convert("L")
    w, hh = h.size
    px = h.load()
    nimg = Image.new("RGB", (w, hh), (128, 128, 255))
    npx = nimg.load()
    for y in range(hh):
        ym = (y - 1) % hh
        yp = (y + 1) % hh
        for x in range(w):
            xm = (x - 1) % w
            xp = (x + 1) % w
            dx = (px[xp, y] - px[xm, y]) * (strength / 255.0)
            dy = (px[x, yp] - px[x, ym]) * (strength / 255.0)
            nx = -dx
            ny = dy  # OpenGL +Y up
            nz = 1.0
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            npx[x, y] = (
                max(0, min(255, int((nx * inv * 0.5 + 0.5) * 255))),
                max(0, min(255, int((ny * inv * 0.5 + 0.5) * 255))),
                max(0, min(255, int((nz * inv * 0.5 + 0.5) * 255))),
            )
    return nimg


def make_plymouth_decal():
    """Crisp tall condensed white 'Plymouth' rear quarter decal matching 1970 Superbird."""
    w, h = 1024, 384
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    font = ImageFont.truetype(FONT_SANS_CBO, 168)
    txt = "Plymouth"
    bb = draw.textbbox((0, 0), txt, font=font)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    tx = (w - tw) // 2 - bb[0]
    ty = (h - th) // 2 - bb[1]
    # Subtle dark hairline outline so white vinyl pops crisply off Petty Blue
    draw.text((tx, ty), txt, font=font, fill=(248, 250, 252, 255), stroke_width=3, stroke_fill=(210, 220, 232, 255))
    img.save(os.path.join(OUT, "superbird_plymouth_decal.png"))


def make_tail_panel():
    """Wide satin-black recessed 1970 Road Runner tail panel with metallic PLYMOUTH emblem."""
    w, h = 1536, 320
    img = Image.new("RGB", (w, h), (18, 20, 24))
    draw = ImageDraw.Draw(img)
    rng = random.Random(70)
    # Fine satin-anodized horizontal grain
    px = img.load()
    for y in range(h):
        g = int(rng.uniform(-2.0, 2.0))
        val = max(12, min(28, 19 + g))
        for x in range(0, w, 4):
            v2 = val + int(rng.uniform(-1, 1))
            for k in range(4):
                px[x + k, y] = (v2, v2 + 1, v2 + 3)
    # Center spaced chrome PLYMOUTH letters (sized cleanly between reverse lights)
    font = ImageFont.truetype(FONT_SERIF_B, 52)
    letters = "P L Y M O U T H"
    bb = draw.textbbox((0, 0), letters, font=font)
    tx = (w - (bb[2] - bb[0])) // 2 - bb[0]
    ty = (h - (bb[3] - bb[1])) // 2 - bb[1] + 4
    draw.text((tx + 2, ty + 3), letters, font=font, fill=(6, 7, 9))
    draw.text((tx, ty), letters, font=font, fill=(218, 226, 236), stroke_width=1, stroke_fill=(245, 248, 252))
    img.save(os.path.join(OUT, "superbird_tail_plymouth.png"))


def extract_wing_emblem():
    """Extract chroma-keyed Superbird wing emblem from generated image, fallback to crisp PIL badge."""
    import glob
    matches = sorted(glob.glob(RAW_EMBLEM.replace(".jpg", "*.jpg")))
    if not matches:
        matches = sorted(glob.glob(RAW_EMBLEM.replace(".jpg", "*.png")))
    if matches:
        src = Image.open(matches[-1]).convert("RGBA")
        src = src.resize((1024, 1024), Image.LANCZOS)
        px = src.load()
        for y in range(1024):
            for x in range(1024):
                r, g, b, _ = px[x, y]
                # Aggressive green-screen removal preserving whites, blues, yellows, blacks
                greenness = g - max(r, b)
                if greenness > 42 and g > 95:
                    a = 0
                elif greenness > 18 and g > 85:
                    t = max(0.0, min(1.0, (42 - greenness) / 24.0))
                    a = int(t * 255)
                    # Despill green edge
                    g = int(min(g, max(r, b) + 10))
                else:
                    a = 255
                px[x, y] = (r, g, b, a)
        # Crop tightly to opaque alpha bounds + small padding and center on 1024x1024
        bbox = src.getbbox()
        if bbox:
            pad = 24
            cx0, cy0, cx1, cy1 = max(0, bbox[0] - pad), max(0, bbox[1] - pad), min(1024, bbox[2] + pad), min(1024, bbox[3] + pad)
            crop = src.crop((cx0, cy0, cx1, cy1))
            canvas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
            scale = min(940 / crop.width, 940 / crop.height)
            cw, ch = int(crop.width * scale), int(crop.height * scale)
            crop = crop.resize((cw, ch), Image.LANCZOS)
            canvas.paste(crop, ((1024 - cw) // 2, (1024 - ch) // 2), crop)
            canvas.save(os.path.join(OUT, "superbird_wing_decal.png"))
            print(f"EXTRACTED wing decal from {matches[-1]} -> superbird_wing_decal.png")
            return
    # Fallback crisp vector badge
    img = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((48, 48, 976, 976), fill=(18, 134, 210, 255), outline=(248, 250, 252, 255), width=26)
    d.ellipse((96, 96, 928, 928), outline=(24, 28, 34, 255), width=14)
    f1 = ImageFont.truetype(FONT_SANS_CBO, 138)
    d.text((190, 420), "SUPERBIRD", font=f1, fill=(252, 252, 255, 255), stroke_width=8, stroke_fill=(12, 16, 22, 255))
    img.save(os.path.join(OUT, "superbird_wing_decal.png"))
    print("FALLBACK wing decal saved")


def draw_curved_text(canvas, text, cx, cy, radius, start_deg, step_deg, font, fill, inward=False):
    for i, ch in enumerate(text):
        ang_deg = start_deg + i * step_deg
        ang = math.radians(ang_deg)
        tx = cx + math.cos(ang) * radius
        ty = cy + math.sin(ang) * radius
        glyph = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
        gd = ImageDraw.Draw(glyph)
        bb = gd.textbbox((0, 0), ch, font=font)
        gw, gh = bb[2] - bb[0], bb[3] - bb[1]
        gd.text((80 - gw // 2 - bb[0], 80 - gh // 2 - bb[1]), ch, font=font, fill=fill)
        rot_angle = -(ang_deg + 90) if not inward else -(ang_deg - 90)
        rot = glyph.rotate(rot_angle, resample=Image.BICUBIC, expand=True)
        canvas.alpha_composite(rot, (int(tx - rot.width // 2), int(ty - rot.height // 2)))


def make_tire_sidewall():
    """1024x1024 Goodyear Polyglas GT F60-15 raised-white-letter radial sidewall + normal map."""
    s = 1024
    cx = cy = s // 2
    img = Image.new("RGBA", (s, s), (22, 23, 26, 255))
    h_img = Image.new("L", (s, s), 90)
    d = ImageDraw.Draw(img)
    hd = ImageDraw.Draw(h_img)

    # Molded rubber sidewall concentric rings & rib steps
    for r, col, hv, w in [
        (500, (19, 20, 23, 255), 78, 8),
        (465, (28, 30, 34, 255), 118, 6),
        (448, (20, 21, 24, 255), 82, 4),
        (366, (30, 32, 36, 255), 124, 6),
        (345, (18, 19, 22, 255), 74, 5),
    ]:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=col, width=w)
        hd.ellipse((cx - r, cy - r, cx + r, cy + r), outline=hv, width=w)

    # Shoulder molded serration ticks around outer rim
    for k in range(96):
        a = k * (math.tau / 96.0)
        x0, y0 = cx + math.cos(a) * 468, cy + math.sin(a) * 468
        x1, y1 = cx + math.cos(a) * 498, cy + math.sin(a) * 498
        d.line((x0, y0, x1, y1), fill=(32, 34, 38, 255), width=4)
        hd.line((x0, y0, x1, y1), fill=136, width=4)

    # Raised white sidewall lettering: GOOD YEAR (top arch) & POLYGLAS GT  F60-15 (bottom arch)
    f_rwl = ImageFont.truetype(FONT_SANS_B, 56)
    f_sub = ImageFont.truetype(FONT_SANS_CB, 42)
    mask_layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw_curved_text(mask_layer, "GOODYEAR", cx, cy, 408, -124, 9.8, f_rwl, (238, 240, 236, 255), inward=False)
    draw_curved_text(mask_layer, "POLYGLAS GT • F60-15", cx, cy, 408, 152, -7.0, f_sub, (232, 234, 230, 255), inward=True)

    # Winged divider accent mark between GOOD and YEAR
    # Composite onto sidewall + bump height!
    img = Image.alpha_composite(img, mask_layer)
    alpha = mask_layer.split()[3].filter(ImageFilter.GaussianBlur(1.2))
    h_text = Image.new("L", (s, s), 235)
    h_img.paste(h_text, (0, 0), alpha)

    # Fine rubber micro-grain
    rng = random.Random(1970)
    noise = Image.new("L", (s, s))
    noise.putdata([rng.randint(120, 136) for _ in range(s * s)])
    h_img = ImageChops.add(h_img, Image.eval(noise, lambda v: v - 128), scale=1.0, offset=0)

    img.convert("RGB").save(os.path.join(OUT, "superbird_tire_sidewall_albedo.png"))
    height_to_normal(h_img.filter(ImageFilter.GaussianBlur(0.5)), strength=3.2).save(
        os.path.join(OUT, "superbird_tire_sidewall_normal.png")
    )


def make_tire_tread():
    """512x512 seamless vintage muscle-tire zig-zag longitudinal rib tread."""
    w, h = 512, 512
    alb = Image.new("RGB", (w, h), (22, 23, 25))
    ht = Image.new("L", (w, h), 210)
    ad = ImageDraw.Draw(alb)
    hd = ImageDraw.Draw(ht)
    # 5 circumferential zig-zag channels
    for cx_b in [68, 160, 256, 352, 444]:
        pts = []
        for y in range(0, h + 16, 16):
            off = 10 if (y // 16) % 2 == 0 else -10
            pts.append((cx_b + off, y))
        ad.line(pts, fill=(9, 10, 12), width=16)
        hd.line(pts, fill=28, width=16)
    # Shoulder diagonal sipes
    for y in range(0, h, 32):
        ad.line((0, y, 56, y + 18), fill=(11, 12, 14), width=8)
        hd.line((0, y, 56, y + 18), fill=46, width=8)
        ad.line((w, y, w - 56, y + 18), fill=(11, 12, 14), width=8)
        hd.line((w, y, w - 56, y + 18), fill=46, width=8)
        # Inner block cuts
        for bx in [114, 208, 304, 398]:
            ad.line((bx - 18, y + 8, bx + 18, y + 16), fill=(13, 14, 16), width=4)
            hd.line((bx - 18, y + 8, bx + 18, y + 16), fill=85, width=4)
    alb.save(os.path.join(OUT, "superbird_tire_tread_albedo.png"))
    height_to_normal(ht.filter(ImageFilter.GaussianBlur(0.7)), strength=3.8).save(
        os.path.join(OUT, "superbird_tire_tread_normal.png")
    )


def make_taillight():
    """1970 Road Runner fluted ruby-red horizontal taillight + chrome divider bar + reverse light."""
    w, h = 1024, 288
    alb = Image.new("RGB", (w, h), (16, 18, 22))
    em = Image.new("RGB", (w, h), (0, 0, 0))
    ad = ImageDraw.Draw(alb)
    ed = ImageDraw.Draw(em)

    # Outer bright chrome bezel border
    ad.rounded_rectangle((6, 6, w - 6, h - 6), radius=24, fill=(32, 34, 38), outline=(218, 226, 236), width=16)

    # Left-side clear/silver reverse lens section (mirroring on car side via U flip)
    ad.rounded_rectangle((36, 36, 228, h - 36), radius=14, fill=(195, 202, 208), outline=(235, 240, 245), width=6)
    for y in range(44, h - 44, 10):
        ad.line((44, y, 220, y), fill=(145, 152, 160), width=3)
    # Reverse bullseye center
    ad.ellipse((96, 108, 168, 180), fill=(238, 242, 246), outline=(120, 126, 134), width=5)

    # Main dual horizontal ruby-red fluted tail lamps
    for (y0, y1) in [(36, h // 2 - 12), (h // 2 + 12, h - 36)]:
        ad.rounded_rectangle((252, y0, w - 36, y1), radius=10, fill=(138, 10, 16), outline=(215, 224, 232), width=6)
        ed.rounded_rectangle((260, y0 + 8, w - 44, y1 - 8), radius=8, fill=(240, 20, 24))
        # Fine vertical Fresnel flutes
        for x in range(266, w - 46, 14):
            ad.line((x, y0 + 8, x, y1 - 8), fill=(86, 4, 8), width=3)
            ad.line((x + 4, y0 + 8, x + 4, y1 - 8), fill=(190, 24, 30), width=2)
            ed.line((x, y0 + 10, x, y1 - 10), fill=(145, 8, 12), width=3)
        # Warm glowing bulb core center
        cy_l = (y0 + y1) // 2
        ed.ellipse((460, cy_l - 34, 780, cy_l + 34), fill=(255, 62, 34))

    # Central horizontal bright chrome divider bar
    ad.rectangle((244, h // 2 - 10, w - 28, h // 2 + 10), fill=(225, 232, 240))
    ed.rectangle((244, h // 2 - 10, w - 28, h // 2 + 10), fill=(0, 0, 0))

    alb.save(os.path.join(OUT, "superbird_taillight_albedo.png"))
    em.filter(ImageFilter.GaussianBlur(1.5)).save(os.path.join(OUT, "superbird_taillight_emissive.png"))


def make_vinyl_roof():
    """Seamless 512x512 pebble-grain cobra/levant 1970 Mopar vinyl roof normal + roughness."""
    s = 512
    rng = random.Random(426)
    ht = Image.new("L", (s, s), 120)
    hd = ImageDraw.Draw(ht)
    # Tight staggered organic pebbles (tiling wrapped)
    for gy in range(0, s, 8):
        for gx in range(0, s, 8):
            jx = gx + rng.randint(-2, 2) + (4 if (gy // 8) % 2 else 0)
            jy = gy + rng.randint(-2, 2)
            r = rng.randint(2, 4)
            v = rng.randint(155, 235)
            for ox in (-s, 0, s):
                for oy in (-s, 0, s):
                    if -8 <= jx + ox <= s + 8 and -8 <= jy + oy <= s + 8:
                        hd.ellipse((jx + ox - r, jy + oy - r, jx + ox + r, jy + oy + r), fill=v)
    ht_b = ht.filter(ImageFilter.GaussianBlur(0.6))
    height_to_normal(ht_b, strength=2.6).save(os.path.join(OUT, "superbird_vinyl_roof_normal.png"))
    # Slight sheen variation (matte-satin vinyl 0.56-0.72)
    rimg = Image.eval(ht_b, lambda v: max(125, min(200, 196 - int(v * 0.25))))
    rimg.save(os.path.join(OUT, "superbird_vinyl_roof_rough.png"))


def make_license_plate():
    """Classic embossed 1970 APEX • 70 blue/white alpine plate + normal map."""
    w, h = 1024, 512
    img = Image.new("RGB", (w, h), (236, 238, 232))
    ht = Image.new("L", (w, h), 110)
    d = ImageDraw.Draw(img)
    hd = ImageDraw.Draw(ht)

    # Outer embossed border ridge (classic 1970 Petty-blue stamped frame)
    d.rounded_rectangle((18, 18, w - 18, h - 18), radius=34, outline=(18, 108, 182), width=26)
    hd.rounded_rectangle((18, 18, w - 18, h - 18), radius=34, outline=235, width=24)

    f_top = ImageFont.truetype(FONT_SANS_B, 50)
    f_main = ImageFont.truetype(FONT_SANS_CB, 148)
    f_bot = ImageFont.truetype(FONT_SANS_B, 42)
    t_top = "1970 • SUPERBIRD"
    bb = d.textbbox((0, 0), t_top, font=f_top)
    d.text(((w - (bb[2] - bb[0])) // 2 - bb[0], 54), t_top, font=f_top, fill=(18, 92, 162))

    t_main = "APEX • 70"
    bb = d.textbbox((0, 0), t_main, font=f_main)
    mx = (w - (bb[2] - bb[0])) // 2 - bb[0]
    my = (h - (bb[3] - bb[1])) // 2 - bb[1] + 6
    d.text((mx + 3, my + 4), t_main, font=f_main, fill=(160, 175, 190))
    d.text((mx, my), t_main, font=f_main, fill=(12, 82, 152))
    hd.text((mx, my), t_main, font=f_main, fill=245)

    t_bot = "PLYMOUTH 426 HEMI"
    bb = d.textbbox((0, 0), t_bot, font=f_bot)
    d.text(((w - (bb[2] - bb[0])) // 2 - bb[0], h - 98), t_bot, font=f_bot, fill=(24, 30, 38))

    # Corner mounting bolt slots
    for bx, by in [(165, 68), (w - 165, 68), (165, h - 68), (w - 165, h - 68)]:
        d.ellipse((bx - 16, by - 10, bx + 16, by + 10), fill=(44, 48, 54))
        hd.ellipse((bx - 16, by - 10, bx + 16, by + 10), fill=40)

    img.save(os.path.join(OUT, "superbird_plate_apex70.png"))
    height_to_normal(ht.filter(ImageFilter.GaussianBlur(1.2)), strength=3.0).save(
        os.path.join(OUT, "superbird_plate_apex70_normal.png")
    )


def make_dash_gauges():
    """Classic 1970 Mopar Rallye round speedometer/tach/quad gauge cluster."""
    w, h = 1024, 256
    img = Image.new("RGB", (w, h), (16, 18, 22))
    d = ImageDraw.Draw(img)
    # Thin brushed aluminum bezel strip
    d.rectangle((10, 10, w - 10, h - 10), outline=(140, 146, 154), width=6)
    centers = [(210, 128, 92), (430, 128, 92), (620, 128, 54), (745, 128, 54), (870, 128, 54)]
    for idx, (cx, cy, r) in enumerate(centers):
        d.ellipse((cx - r - 8, cy - r - 8, cx + r + 8, cy + r + 8), fill=(120, 126, 134))
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(14, 16, 19))
        for k in range(13):
            a = math.radians(135 + k * 22.5)
            d.line((cx + math.cos(a) * (r * 0.72), cy + math.sin(a) * (r * 0.72),
                    cx + math.cos(a) * (r * 0.90), cy + math.sin(a) * (r * 0.90)),
                   fill=(235, 240, 236), width=4 if k % 2 == 0 else 2)
        # Vibrant orange classic Mopar needle
        na = math.radians(135 + (idx * 47 + 45) % 210)
        d.line((cx, cy, cx + math.cos(na) * (r * 0.76), cy + math.sin(na) * (r * 0.76)), fill=(255, 86, 22), width=5)
        d.ellipse((cx - 8, cy - 8, cx + 8, cy + 8), fill=(190, 194, 200))
    img.save(os.path.join(OUT, "superbird_dash_gauges.png"))


def make_woodgrain():
    """Warm walnut 1970 Mopar center-console woodgrain texture."""
    w, h = 512, 512
    img = Image.new("RGB", (w, h), (96, 52, 24))
    px = img.load()
    for y in range(h):
        for x in range(w):
            v = math.sin(x * 0.14 + math.sin(y * 0.032) * 3.8 + math.sin(y * 0.09) * 1.1)
            f = 0.5 + 0.5 * v
            r = int(58 + f * 66)
            g = int(30 + f * 38)
            b = int(12 + f * 18)
            px[x, y] = (r, g, b)
    img.filter(ImageFilter.GaussianBlur(0.5)).save(os.path.join(OUT, "superbird_woodgrain.png"))


def make_nose_grille():
    """Dark radiator fin matrix for the lower nose cooling intake."""
    w, h = 512, 192
    img = Image.new("RGB", (w, h), (10, 12, 15))
    d = ImageDraw.Draw(img)
    for y in range(0, h, 8):
        d.line((0, y, w, y), fill=(24, 26, 30), width=2)
    for x in range(0, w, 14):
        d.line((x, 0, x, h), fill=(18, 20, 24), width=2)
    # 5 crisp bright horizontal chrome grille slats
    for sy in [26, 60, 94, 128, 162]:
        d.rectangle((4, sy - 6, w - 4, sy + 6), fill=(195, 202, 212))
        d.rectangle((4, sy - 6, w - 4, sy - 2), fill=(240, 245, 250))
    img.save(os.path.join(OUT, "superbird_nose_grille.png"))


if __name__ == "__main__":
    make_plymouth_decal()
    make_tail_panel()
    extract_wing_emblem()
    make_tire_sidewall()
    make_tire_tread()
    make_taillight()
    make_vinyl_roof()
    make_license_plate()
    make_dash_gauges()
    make_woodgrain()
    make_nose_grille()
    print(f"ALL SUPERBIRD TEXTURES GENERATED -> {OUT}")
