"""
Pass 09 — Procedural Prop, Signage & Desert Foliage Cutout Textures.
Outputs to reboot/assets/textures/props/ (all power-of-two, crisp mipmaps).
"""
import os
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = r"D:\apex-pass-main\apex-pass-main\reboot\assets\textures\props"
os.makedirs(OUT, exist_ok=True)


def load_font(size, impact=True):
    paths = [
        r"C:\Windows\Fonts\impact.ttf" if impact else r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\segoeui.ttf",
    ]
    for p in paths:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def add_grime(img, strength=14, grad_bot=0.76, seed=42):
    rng = np.random.default_rng(seed)
    arr = np.array(img, dtype=np.float32)
    h, w = arr.shape[:2]
    noise = rng.normal(0.0, strength, (h, w, 1))
    grad = np.linspace(1.0, grad_bot, h, dtype=np.float32).reshape(h, 1, 1)
    arr[:, :, :3] = np.clip(arr[:, :, :3] * grad + noise, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), mode=img.mode)


# 1. Highway overhead route sign (1024x256)
img = Image.new("RGB", (1024, 256), (18, 86, 54))
dr = ImageDraw.Draw(img)
dr.rounded_rectangle([10, 10, 1014, 246], radius=16, outline=(234, 236, 230), width=10)
dr.rectangle([28, 28, 210, 228], fill=(18, 52, 118), outline=(230, 234, 238), width=4)
dr.rectangle([28, 28, 210, 68], fill=(196, 36, 32))
f_sm = load_font(30, impact=False)
f_md = load_font(44, impact=True)
f_lg = load_font(62, impact=True)
f_xl = load_font(74, impact=True)
dr.text((54, 32), "APEX", fill=(250, 250, 248), font=f_sm)
dr.text((62, 84), "09", fill=(250, 252, 255), font=f_xl)
dr.text((58, 174), "LOOP", fill=(238, 200, 74), font=f_sm)

dr.text((246, 38), "CANYON EXPRESSWAY", fill=(246, 248, 242), font=f_lg)
dr.line([246, 122, 976, 122], fill=(224, 228, 220), width=4)
dr.text((246, 140), "NEXT EXIT 2 KM   //   APEX PASS GP", fill=(244, 206, 78), font=f_md)
# Right-side highway arrow
dr.polygon([(920, 198), (972, 165), (920, 132), (920, 152), (882, 152), (882, 178), (920, 178)], fill=(244, 246, 240))
img = add_grime(img, strength=10, grad_bot=0.80, seed=101)
img.save(os.path.join(OUT, "highway_route_sign.png"))


# 2. Desert motorsport highway billboard (1024x512)
img = Image.new("RGB", (1024, 512), (24, 26, 32))
dr = ImageDraw.Draw(img)
# Diagonal racing slash stripes
dr.polygon([(0, 0), (340, 0), (200, 512), (0, 512)], fill=(198, 34, 26))
dr.polygon([(340, 0), (410, 0), (270, 512), (200, 512)], fill=(244, 174, 26))
dr.polygon([(830, 0), (1024, 0), (1024, 512), (690, 512)], fill=(16, 118, 178))
dr.rectangle([16, 16, 1008, 496], outline=(228, 224, 214), width=12)
dr.text((54, 48), "NITRO", fill=(252, 250, 245), font=load_font(126))
dr.text((62, 190), "ZONE", fill=(255, 206, 62), font=load_font(126))
dr.rectangle([54, 354, 700, 444], fill=(16, 18, 24))
dr.text((78, 366), "APEX PASS  //  CANYON GP", fill=(238, 242, 248), font=load_font(54))
dr.text((786, 108), ">>>", fill=(140, 240, 255), font=load_font(104))
dr.text((760, 240), "300+", fill=(255, 252, 245), font=load_font(86))
dr.text((786, 340), "KM/H", fill=(255, 206, 62), font=load_font(52))
img = add_grime(img, strength=12, grad_bot=0.78, seed=202)
img.save(os.path.join(OUT, "desert_billboard_atlas.png"))


# 3. Grandstand parapet sponsor banner (1024x128)
img = Image.new("RGB", (1024, 128), (22, 24, 30))
dr = ImageDraw.Draw(img)
panels = [
    (0, 256, (186, 28, 24), "APEX PASS", (250, 248, 244)),
    (256, 512, (230, 178, 34), "CANYON GP", (22, 22, 26)),
    (512, 768, (18, 98, 152), "NITRO FUEL", (244, 248, 252)),
    (768, 1024, (32, 34, 40), "TURBO GT", (244, 198, 66)),
]
f_pan = load_font(44)
for x0, x1, bg, txt, fg in panels:
    dr.rectangle([x0, 0, x1, 128], fill=bg)
    dr.line([x0, 0, x0, 128], fill=(12, 12, 14), width=6)
    dr.rectangle([x0 + 6, 8, x1 - 6, 18], fill=(240, 240, 236))
    dr.text((x0 + 26, 38), txt, fill=fg, font=f_pan)
img = add_grime(img, strength=11, grad_bot=0.80, seed=303)
img.save(os.path.join(OUT, "grandstand_banner.png"))


# 4. Joshua tree spiky rosette leaf card (256x256 RGBA alpha cutout)
rng = np.random.default_rng(404)
jimg = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
jdr = ImageDraw.Draw(jimg)
cx, cy = 128, 136
# Dense radiating sword-like Mojave Yucca / Joshua tree blades
for layer in range(3):
    n_blades = 26 if layer == 0 else (22 if layer == 1 else 16)
    for bi in range(n_blades):
        ang = (bi / float(n_blades)) * math.tau + rng.uniform(-0.12, 0.12)
        if layer == 0:
            length = rng.uniform(96, 122)
            base_c = (48 + int(rng.integers(-8, 10)), 62 + int(rng.integers(-8, 10)), 34 + int(rng.integers(-6, 8)), 255)
            tip_c = (94, 106, 54, 255)
            w_base = 11
        elif layer == 1:
            length = rng.uniform(68, 98)
            base_c = (64 + int(rng.integers(-8, 10)), 80 + int(rng.integers(-8, 10)), 40 + int(rng.integers(-6, 8)), 255)
            tip_c = (128, 132, 68, 255)
            w_base = 9
        else:
            length = rng.uniform(38, 66)
            base_c = (84, 98, 48, 255)
            tip_c = (158, 154, 86, 255)
            w_base = 7
        dx, dy = math.cos(ang), math.sin(ang)
        px, py = -dy, dx
        tip = (cx + dx * length, cy + dy * length)
        mid1 = (cx + dx * length * 0.58 + px * w_base * 0.52, cy + dy * length * 0.58 + py * w_base * 0.52)
        mid2 = (cx + dx * length * 0.58 - px * w_base * 0.52, cy + dy * length * 0.58 - py * w_base * 0.52)
        b1 = (cx + px * w_base, cy + py * w_base)
        b2 = (cx - px * w_base, cy - py * w_base)
        jdr.polygon([b1, mid1, tip, mid2, b2], fill=base_c)
        # Lighter sun-dried sword tip highlight
        jdr.polygon([mid1, tip, mid2], fill=tip_c)
# Dark dry fibrous collar at center
jdr.ellipse([cx - 20, cy - 20, cx + 20, cy + 20], fill=(78, 60, 40, 255))
jdr.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=(46, 36, 26, 255))
jimg.save(os.path.join(OUT, "joshua_rosette_card.png"))


# 5. Desert scrub creosote / sagebrush cutout card (256x256 RGBA alpha cutout)
rng = np.random.default_rng(505)
simg = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
sdr = ImageDraw.Draw(simg)
# Base at bottom center (128, 248) fanning upward/outward into woody twigs & dense olive-sage tufts
for ti in range(18):
    ang = math.radians(-160 + ti * (140.0 / 17.0) + rng.uniform(-6, 6))
    tlen = rng.uniform(118, 215)
    ex = 128 + math.cos(ang) * tlen
    ey = 246 + math.sin(ang) * tlen
    sdr.line([(128 + rng.uniform(-16, 16), 248), (ex, ey)], fill=(78, 64, 44, 255), width=int(rng.integers(3, 6)))
    # Clusters of dusty olive-sage & dry straw leaves along branch
    steps = int(rng.integers(5, 9))
    for si in range(2, steps + 1):
        f = si / float(steps)
        lx = 128 + math.cos(ang) * tlen * f + rng.uniform(-10, 10)
        ly = 246 + math.sin(ang) * tlen * f + rng.uniform(-8, 8)
        for _ in range(5):
            rx = rng.uniform(5, 13)
            ry = rng.uniform(4, 10)
            ox = lx + rng.uniform(-10, 10)
            oy = ly + rng.uniform(-8, 8)
            warm = rng.random()
            if warm < 0.25:
                col = (118 + int(rng.integers(-12, 14)), 108 + int(rng.integers(-10, 12)), 62 + int(rng.integers(-8, 10)), 255)
            else:
                col = (66 + int(rng.integers(-12, 18)), 78 + int(rng.integers(-12, 18)), 42 + int(rng.integers(-8, 12)), 255)
            sdr.ellipse([ox - rx, oy - ry, ox + rx, oy + ry], fill=col)
# Extra dense dark base cushion so bush never looks thin at ground contact
for _ in range(28):
    ox = 128 + rng.uniform(-58, 58)
    oy = 232 + rng.uniform(-24, 12)
    rx = rng.uniform(10, 20)
    ry = rng.uniform(7, 14)
    col = (54 + int(rng.integers(-8, 12)), 62 + int(rng.integers(-8, 12)), 34 + int(rng.integers(-6, 8)), 255)
    sdr.ellipse([ox - rx, oy - ry, ox + rx, oy + ry], fill=col)
simg.save(os.path.join(OUT, "desert_scrub_card.png"))


# 6. Fibrous desert Joshua bark / weathered timber pole texture (256x512, tileable)
rng = np.random.default_rng(606)
h, w = 512, 256
yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
stripes = (
    np.sin(xx * 0.26 + np.sin(yy * 0.04) * 2.2) * 0.45 +
    np.sin(xx * 0.72 - np.cos(yy * 0.09) * 1.4) * 0.30 +
    rng.normal(0.0, 0.18, (h, w))
)
knots = np.sin(yy * 0.08 + np.sin(xx * 0.11) * 1.8) * 0.22
v = np.clip(0.50 + (stripes + knots) * 0.28, 0.0, 1.0)
rgb = np.zeros((h, w, 3), dtype=np.uint8)
rgb[:, :, 0] = np.clip(62 + v * 72, 0, 255).astype(np.uint8)
rgb[:, :, 1] = np.clip(48 + v * 56, 0, 255).astype(np.uint8)
rgb[:, :, 2] = np.clip(36 + v * 38, 0, 255).astype(np.uint8)
Image.fromarray(rgb, mode="RGB").save(os.path.join(OUT, "desert_bark_wood.png"))

print("Generated Pass 09 textures in", OUT)
for f in [
    "highway_route_sign.png",
    "desert_billboard_atlas.png",
    "grandstand_banner.png",
    "joshua_rosette_card.png",
    "desert_scrub_card.png",
    "desert_bark_wood.png",
]:
    print(" ", f, os.path.getsize(os.path.join(OUT, f)), "bytes")
