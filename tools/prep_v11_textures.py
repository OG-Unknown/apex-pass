import os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ART = "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/41093a16-c738-4bba-be88-29d895ecfffb"
OUT = "/home/antigravity/apex_pass/assets/textures_v11"
os.makedirs(OUT, exist_ok=True)

# 1. Seamless 4096x2048 equirectangular storm-break sky dome (NO ocean strip!)
sky_src = Image.open(os.path.join(ART, "sky_storm_gold_v11_1798604336662.jpg")).convert("RGB")
sw, sh = sky_src.size
# Crop bottom ocean strip (keep top 92% sky + glowing horizon break)
sky_crop = sky_src.crop((0, 0, sw, int(sh * 0.925)))
# Resize sky band to cover full top half of equirectangular (4096x1024)
# Build seamless wrap by horizontal mirror+blend
W, H = 4096, 2048
band = sky_crop.resize((W // 2 + 256, H // 2), Image.LANCZOS)
band_arr = np.asarray(band, dtype=np.float32)
bw, bh = band_arr.shape[1], band_arr.shape[0]
half = W // 2
# Left half normal, right half mirrored, cross-faded at seam (0 and half)
right_arr = band_arr[:, ::-1, :]
pano_top = np.zeros((bh, W, 3), dtype=np.float32)
ov = 256
# Fill center-left and center-right
pano_top[:, :half, :] = band_arr[:, :half, :]
pano_top[:, half:, :] = right_arr[:, ov:ov + half, :]
# Smooth blend around x=half
for i in range(ov):
    t = 0.5 - 0.5 * math.cos(math.pi * i / ov)
    pano_top[:, half - ov // 2 + i, :] = (
        band_arr[:, half - ov // 2 + i, :] * (1.0 - t)
        + right_arr[:, i, :] * t
    )
# Smooth blend around wrap seam x=0 / x=W
wrap_ov = 256
left_edge = pano_top[:, :wrap_ov, :].copy()
right_edge = pano_top[:, W - wrap_ov:, :].copy()
for i in range(wrap_ov):
    t = 0.5 - 0.5 * math.cos(math.pi * i / wrap_ov)
    avg = right_edge[:, i, :] * (1.0 - t) + left_edge[:, i, :] * t
    pano_top[:, W - wrap_ov + i, :] = avg * (1.0 - t) + right_edge[:, i, :] * (0.0)
    # Symmetrical blend right across boundary
for i in range(wrap_ov):
    t = 0.5 - 0.5 * math.cos(math.pi * (i + 1) / (wrap_ov + 1))
    a = left_edge[:, i, :]
    b = right_edge[:, wrap_ov - 1 - i, :]
    pano_top[:, i, :] = b * (1.0 - t) * 0.5 + a * (0.5 + t * 0.5)
    pano_top[:, W - 1 - i, :] = a * (1.0 - t) * 0.5 + b * (0.5 + t * 0.5)

# Mirror/darken lower hemisphere slightly for smooth natural ambient ground bounce & puddle horizon
pano_bot = pano_top[::-1, :, :] * 0.34
# Cool misty forest bounce gradient toward nadir
yy = np.linspace(0.0, 1.0, bh, dtype=np.float32)[:, None, None]
nadir_col = np.array([12.0, 16.0, 18.0], dtype=np.float32)[None, None, :]
pano_bot = pano_bot * (1.0 - yy * 0.72) + nadir_col * (yy * 0.72)

# Slightly widen zenith fade so top pole doesn't pinch
zen_col = np.mean(pano_top[:16, :, :], axis=(0, 1), keepdims=True)
zy = np.linspace(1.0, 0.0, 96, dtype=np.float32)[:, None, None]
pano_top[:96, :, :] = pano_top[:96, :, :] * (1.0 - zy ** 2 * 0.65) + zen_col * (zy ** 2 * 0.65)

pano = np.concatenate([pano_top, pano_bot], axis=0)
pano = np.clip(pano, 0, 255).astype(np.uint8)
sky_out = os.path.join(OUT, "sky_panorama_v11.jpg")
Image.fromarray(pano).save(sky_out, quality=95)
print("SAVED", sky_out, pano.shape)

# 2. Perforated Hexagonal Anodized Black Aluminum Mesh Grill (1024x1024)
GS = 1024
mask_img = Image.new("L", (GS, GS), 255)  # 255 = metal wire, 0 = dark recessed hole
draw = ImageDraw.Draw(mask_img)
r = 22.0
dx = r * 1.5
dy = r * math.sqrt(3.0)
for col in range(-2, int(GS / dx) + 3):
    for row in range(-2, int(GS / dy) + 3):
        cx = col * dx
        cy = row * dy + (dy * 0.5 if (col % 2) else 0.0)
        hr = r * 0.70  # generous open dark hole
        pts = [(cx + hr * math.cos(math.radians(60 * k)), cy + hr * math.sin(math.radians(60 * k))) for k in range(6)]
        draw.polygon(pts, fill=0)

# Slight bevel heightmap for realistic normal map
h_img = mask_img.filter(ImageFilter.GaussianBlur(radius=2.2))
h = np.asarray(h_img, dtype=np.float32) / 255.0
# Albedo: dark anodized charcoal metal on ribs, pure shadow cavity inside holes
alb = np.zeros((GS, GS, 3), dtype=np.uint8)
m = np.asarray(mask_img, dtype=np.float32) / 255.0
for c, base_v in enumerate([26, 28, 30]):
    alb[:, :, c] = np.clip(base_v * (0.08 + 0.92 * m * (0.65 + 0.35 * h)), 0, 255).astype(np.uint8)
Image.fromarray(alb).save(os.path.join(OUT, "grill_hex_albedo.png"))

# Normal map from bevel heightmap
gx = np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)
gy = np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)
strength = 3.8
nx = -gx * strength
ny = gy * strength
nz = np.ones_like(h)
ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
nrm = np.stack([(nx / ln * 0.5 + 0.5), (ny / ln * 0.5 + 0.5), (nz / ln * 0.5 + 0.5)], axis=-1)
Image.fromarray(np.clip(nrm * 255, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "grill_hex_normal.png"))

rough = np.clip((0.88 - 0.52 * m) * 255, 0, 255).astype(np.uint8)
Image.fromarray(rough).save(os.path.join(OUT, "grill_hex_rough.png"))
print("SAVED grill_hex maps")

# 3. Embossed Brushed-Aluminum Alpine/EU License Plate (1024x224)
PW, PH = 1024, 224
plate = Image.new("RGB", (PW, PH), (218, 222, 220))
pd = ImageDraw.Draw(plate)
# Subtle vertical metal brushing noise
rng = np.random.default_rng(42)
pa = np.asarray(plate, dtype=np.float32)
pa += rng.normal(0, 2.2, (PH, 1, 1))
plate = Image.fromarray(np.clip(pa, 0, 255).astype(np.uint8))
pd = ImageDraw.Draw(plate)
# Black thin outer bezel border
pd.rounded_rectangle([6, 6, PW - 7, PH - 7], radius=16, outline=(18, 20, 22), width=10)
# Left alpine emerald-slate EU band
pd.rounded_rectangle([16, 16, 118, PH - 17], radius=8, fill=(14, 58, 48))
# Try bold font
font_big = None
font_sm = None
for fp in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"]:
    if os.path.exists(fp):
        font_big = ImageFont.truetype(fp, 128)
        font_sm = ImageFont.truetype(fp, 42)
        break
if font_big is None:
    font_big = ImageFont.load_default()
    font_sm = ImageFont.load_default()
# Circle of tiny gold stars
scx, scy, sr = 67, 82, 28
for k in range(12):
    ang = math.radians(k * 30)
    px, py = scx + sr * math.cos(ang), scy + sr * math.sin(ang)
    pd.ellipse([px - 3, py - 3, px + 3, py + 3], fill=(235, 198, 72))
pd.text((67, 162), "CH", fill=(238, 240, 238), font=font_sm, anchor="mm")
# Embossed registration text (cleanly spaced with emerald badge dot between APEX and 458)
pd.text((365, 118), "APEX", fill=(18, 20, 22), font=font_big, anchor="mm")
pd.ellipse([592, 102, 622, 132], fill=(16, 96, 70))
pd.text((806, 118), "458", fill=(18, 20, 22), font=font_big, anchor="mm")
plate.save(os.path.join(OUT, "license_plate_apex.png"))
print("SAVED license_plate_apex.png")
