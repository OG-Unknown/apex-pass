import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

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

def weather_concrete(img, grain=16, streak=18, bot_dark=0.40, seed=11):
    rng = np.random.default_rng(seed)
    arr = np.array(img, dtype=np.float32)
    h, w = arr.shape[:2]
    # Fine concrete pore grain
    noise = rng.normal(0.0, grain, (h, w, 1))
    # Vertical dirty water/oil runoff streaks
    col_noise = rng.normal(0.0, streak, (1, w, 1))
    col_smooth = np.convolve(col_noise.ravel(), np.ones(7)/7.0, mode='same').reshape(1, w, 1)
    y_norm = np.linspace(0.0, 1.0, h, dtype=np.float32).reshape(h, 1, 1)
    # Heavy tire/exhaust soot darkening toward road base
    grad = np.linspace(0.92, bot_dark, h, dtype=np.float32).reshape(h, 1, 1)
    # Subtle mottled blotches
    low_n = rng.uniform(0.84, 1.06, (h // 16, w // 16, 1)).astype(np.float32)
    mottle = np.array(Image.fromarray((low_n[:,:,0]*128).clip(0,255).astype(np.uint8)).resize((w, h), Image.BILINEAR), dtype=np.float32).reshape(h, w, 1) / 128.0
    arr = arr * grad * mottle + noise + col_smooth * (0.4 + 0.6 * y_norm)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))

# 1. Heavily weathered muted diagonal crimson (#8C2D28) & dusty off-white (#B8B2A4) curb face (512x256)
img = Image.new("RGB", (512, 256), (184, 178, 164)) # dusty off-white #B8B2A4
dr = ImageDraw.Draw(img)
sw = 64
for x in range(-256, 768, sw * 2):
    dr.polygon([(x, 256), (x + sw, 256), (x + sw + 150, 0), (x + 150, 0)], fill=(140, 45, 40)) # muted dirty crimson #8C2D28
dr.rectangle([0, 0, 512, 24], fill=(82, 78, 72))      # chipped dark concrete top lip
dr.rectangle([0, 198, 512, 256], fill=(38, 35, 31))   # heavy dark exhaust/rubber soot base
img = weather_concrete(img, grain=15, streak=20, bot_dark=0.44, seed=11)
img.save(os.path.join(OUT, "tunnel_hazard_stripe.png"))

# 2. Grimy paneled concrete wall + muted weathered ochre maintenance stripe & heavy soot base (512x256)
img = Image.new("RGB", (512, 256), (108, 104, 96))
dr = ImageDraw.Draw(img)
# Subtle vertical concrete panel seams
for px in (0, 128, 256, 384):
    dr.line([px, 0, px, 256], fill=(54, 52, 48), width=4)
# Lower dark oil/exhaust grime splash band
dr.rectangle([0, 168, 512, 256], fill=(46, 43, 38))
# Muted dusty industrial ochre/charcoal safety stripe (NOT neon yellow!)
dr.rectangle([0, 104, 512, 152], fill=(152, 122, 54))
for x in range(-128, 640, 64):
    dr.polygon([(x, 152), (x + 28, 152), (x + 56, 104), (x + 28, 104)], fill=(42, 40, 38))
dr.rectangle([0, 96, 512, 104], fill=(38, 36, 34))
dr.rectangle([0, 152, 512, 168], fill=(38, 36, 34))
img = weather_concrete(img, grain=16, streak=22, bot_dark=0.42, seed=29)
img.save(os.path.join(OUT, "tunnel_wall_band.png"))

# 3. Slim, restrained Asphalt 8-style overhead tunnel banner (1024x160 — 40% slimmer!)
img = Image.new("RGB", (1024, 160), (16, 18, 22))
dr = ImageDraw.Draw(img)
dr.rectangle([6, 6, 1018, 154], outline=(68, 72, 78), width=8)
dr.rectangle([18, 16, 1006, 26], fill=(168, 34, 30)) # restrained red motorsport accent
dr.text((48, 30), "APEX PASS", fill=(238, 236, 230), font=load_font(96))
dr.text((590, 42), "CANYON TUNNEL", fill=(224, 186, 118), font=load_font(34))
dr.text((590, 88), "EXIT  80M  >>>", fill=(195, 198, 202), font=load_font(30))
img.save(os.path.join(OUT, "tunnel_sign_apex.png"))

# 4. Crisp weathered green EXIT sign box texture (512x192)
img = Image.new("RGB", (512, 192), (14, 118, 56))
dr = ImageDraw.Draw(img)
dr.rectangle([10, 10, 502, 182], outline=(198, 240, 212), width=10)
dr.text((134, 28), "EXIT", fill=(232, 250, 236), font=load_font(118))
img.save(os.path.join(OUT, "tunnel_exit_sign.png"))

print("Generated heavily weathered Pass 08A-v2 tunnel textures!")
for f in sorted(os.listdir(OUT)):
    if f.startswith("tunnel_"):
        print(" ", f, os.path.getsize(os.path.join(OUT, f)), "bytes")
