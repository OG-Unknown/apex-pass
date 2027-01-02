import os
import math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

OUT = r"D:\apex-pass-main\apex-pass-main\reboot\assets\textures\props"
os.makedirs(OUT, exist_ok=True)

def load_font(size):
    for p in [
        r"C:\Windows\Fonts\impact.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\segoeui.ttf",
    ]:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()

def add_grime(img, strength=18, seed=42):
    rng = np.random.default_rng(seed)
    arr = np.array(img, dtype=np.float32)
    h, w = arr.shape[:2]
    noise = rng.normal(0.0, strength, (h, w, 1))
    # Subtle lower dirt darkening
    grad = np.linspace(0.95, 0.72, h, dtype=np.float32).reshape(h, 1, 1)
    arr[:, :, :3] = np.clip(arr[:, :, :3] * grad + noise, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), mode=img.mode)

# 1. Tunnel red/white diagonal hazard stripe walkway texture (512x256, tileable horizontally!)
img = Image.new("RGB", (512, 256), (226, 224, 218))
dr = ImageDraw.Draw(img)
stripe_w = 64
for x in range(-256, 768, stripe_w * 2):
    poly = [(x, 256), (x + stripe_w, 256), (x + stripe_w + 180, 0), (x + 180, 0)]
    dr.polygon(poly, fill=(182, 26, 22))
# Top concrete cap lip & bottom rubber scuff strip
dr.rectangle([0, 0, 512, 22], fill=(120, 118, 114))
dr.rectangle([0, 226, 512, 256], fill=(54, 52, 48))
img = add_grime(img, strength=12, seed=7)
img.save(os.path.join(OUT, "tunnel_hazard_stripe.png"))

# 2. Hanging mid-tunnel APEX PASS overhead sign (1024x256)
img = Image.new("RGB", (1024, 256), (18, 22, 30))
dr = ImageDraw.Draw(img)
# Subtle metallic border + red Asphalt-style accent bar
dr.rectangle([10, 10, 1014, 246], outline=(95, 105, 120), width=10)
dr.rectangle([24, 24, 1000, 44], fill=(215, 32, 36))
dr.rectangle([24, 212, 1000, 232], fill=(0, 196, 255))
f_big = load_font(118)
f_sm = load_font(38)
dr.text((62, 54), "APEX PASS", fill=(248, 250, 255), font=f_big)
dr.text((670, 74), "ALPINE TUNNEL", fill=(255, 200, 88), font=f_sm)
dr.text((670, 126), "KEEP CLEAR  >>>", fill=(160, 232, 255), font=f_sm)
img.save(os.path.join(OUT, "tunnel_sign_apex.png"))

# 3. Glowing holographic cyan corner chevron arrow (512x256, RGBA transparent!)
img = Image.new("RGBA", (512, 256), (0, 0, 0, 0))
dr = ImageDraw.Draw(img)
# Two bold sleek left-pointing chevrons with soft outer glow
def draw_chev(d, ox, col):
    pts = [(ox + 150, 22), (ox + 235, 22), (ox + 115, 128), (ox + 235, 234), (ox + 150, 234), (ox + 30, 128)]
    d.polygon(pts, fill=col)

glow = Image.new("RGBA", (512, 256), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
draw_chev(gd, 0, (0, 218, 255, 230))
draw_chev(gd, 230, (0, 218, 255, 200))
glow = glow.filter(ImageFilter.GaussianBlur(radius=14))
img = Image.alpha_composite(img, glow)
dr = ImageDraw.Draw(img)
draw_chev(dr, 0, (125, 248, 255, 255))
draw_chev(dr, 230, (110, 240, 255, 240))
img.save(os.path.join(OUT, "chevron_cyan_glow.png"))

# 4. Red/white painted concrete Jersey barrier texture (512x256)
img = Image.new("RGB", (512, 256), (208, 204, 196))
dr = ImageDraw.Draw(img)
dr.rectangle([0, 0, 256, 256], fill=(178, 30, 26))
dr.rectangle([256, 0, 512, 256], fill=(208, 204, 196))
# Joint crease + tire scuff near base
dr.line([255, 0, 255, 256], fill=(60, 58, 55), width=4)
dr.line([0, 0, 0, 256], fill=(55, 52, 48), width=4)
img = add_grime(img, strength=16, seed=21)
img.save(os.path.join(OUT, "jersey_stripe.png"))

# 5. Yellow/black striped corner apex block (512x256)
img = Image.new("RGB", (512, 256), (232, 182, 24))
dr = ImageDraw.Draw(img)
for x in range(-256, 768, 128):
    poly = [(x, 256), (x + 64, 256), (x + 64 + 140, 0), (x + 140, 0)]
    dr.polygon(poly, fill=(26, 26, 28))
img = add_grime(img, strength=14, seed=33)
img.save(os.path.join(OUT, "block_yellow_black.png"))

print("Generated all 5 Pass 07 textures in", OUT)
for f in sorted(os.listdir(OUT)):
    if f.endswith(".png"):
        print(" ", f, os.path.getsize(os.path.join(OUT, f)), "bytes")
