"""
Prepare V9 3D tree textures (512x512 RGBA, clean white-keyed alpha + RGB dilation, zero halos)
plus a shared 3-strip alpine_bark_atlas.png (dark spruce | pale silver birch lenticels | reddish stone pine).
"""
import os
import random
from PIL import Image, ImageDraw, ImageFilter
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART_DIR = r"C:\Users\DELL\.gemini\antigravity\brain\2dd7fa6d-c812-4ccb-96b5-18c51182cb83"
OUT_DIR = os.path.join(ROOT, "assets", "textures_v9")
os.makedirs(OUT_DIR, exist_ok=True)

SOURCES = {
    "branch_spruce.png": "norway_spruce_bough_cutout_v2_1798816415519.jpg",
    "branch_larch.png": "golden_alpine_larch_bough_cutout_v2_1798816357944.jpg",
    "leaf_birch_gold.png": "birch_beech_autumn_leaf_cluster_1798816334821.jpg",
    "branch_stone_pine.png": "alpine_pine_needle_pad_cutout_final_1798816425294.jpg",
}


def key_white_and_dilate(src_path: str, size: int = 512) -> Image.Image:
    im = Image.open(src_path).convert("RGB")
    arr = np.array(im, dtype=np.float32)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    sat = (mx - mn) / np.maximum(mx, 1.0)
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    # Background is neutral bright white (high lum, very low sat)
    is_bg = (lum > 235.0) & (sat < 0.085)
    alpha = np.where(is_bg, 0.0, 255.0).astype(np.float32)
    fringe = (~is_bg) & (lum > 205.0) & (sat < 0.15)
    af = np.clip((242.0 - lum) / 40.0, 0.0, 1.0) * 255.0
    alpha = np.where(fringe, np.minimum(alpha, af), alpha)

    rgb = arr.copy()
    semi = (alpha > 8.0) & (alpha < 245.0)
    an = np.maximum(alpha / 255.0, 0.25)
    for c in range(3):
        unmix = (rgb[:, :, c] - (1.0 - an) * 252.0) / an
        rgb[:, :, c] = np.where(semi, np.clip(unmix, 0.0, 255.0), rgb[:, :, c])

    out = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), np.clip(alpha, 0, 255)]).astype(np.uint8))
    # Tight crop with slight padding & fit into 512x512 square
    bb = out.getchannel("A").point(lambda p: 255 if p > 28 else 0).getbbox()
    if bb:
        out = out.crop(bb)
    pad = int(size * 0.04)
    tw = size - pad * 2
    sc = min(tw / out.width, tw / out.height)
    nw, nh = max(1, int(out.width * sc)), max(1, int(out.height * sc))
    out = out.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(out, ((size - nw) // 2, (size - nh) // 2), out)

    # RGB edge dilation so bilinear/mipmap sampling NEVER pulls dark or white halos!
    carr = np.array(canvas, dtype=np.float32)
    calpha = carr[:, :, 3]
    crgb = carr[:, :, :3].copy()
    valid = calpha > 24.0
    for _ in range(12):
        if valid.all():
            break
        inv = ~valid
        acc = np.zeros_like(crgb)
        cnt = np.zeros((size, size), dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            acc += np.roll(crgb, (dy, dx), axis=(0, 1)) * np.roll(valid, (dy, dx), axis=(0, 1))[:, :, None]
            cnt += np.roll(valid, (dy, dx), axis=(0, 1)).astype(np.float32)
        fill = inv & (cnt > 0)
        crgb[fill] = acc[fill] / cnt[fill][:, None]
        valid |= fill
    return Image.fromarray(np.dstack([np.clip(crgb, 0, 255), calpha]).astype(np.uint8))


def build_bark_atlas():
    """3 vertical strips (768x512): U 0..1/3 dark spruce | 1/3..2/3 silver birch | 2/3..1 reddish stone pine."""
    W, H = 768, 512
    sw = W // 3
    img = Image.new("RGB", (W, H), (60, 48, 38))
    rng = random.Random(101)
    draw = ImageDraw.Draw(img)

    # Strip 0: Dark furrowed Norway Spruce bark
    draw.rectangle([0, 0, sw - 1, H], fill=(64, 48, 36))
    for _ in range(380):
        x = rng.randint(0, sw - 1)
        y = rng.randint(0, H - 1)
        lh = rng.randint(18, 64)
        col = rng.choice([(46, 34, 25), (78, 58, 42), (92, 68, 48), (38, 28, 21)])
        draw.line([(x, y), (x + rng.randint(-2, 2), y + lh)], fill=col, width=rng.randint(2, 5))

    # Strip 1: Pale Silver Birch bark with crisp dark horizontal lenticels!
    x0 = sw
    draw.rectangle([x0, 0, x0 + sw - 1, H], fill=(214, 208, 196))
    for _ in range(180):
        x = rng.randint(x0, x0 + sw - 1)
        y = rng.randint(0, H - 1)
        draw.line([(x, y), (x + rng.randint(8, 34), y + rng.randint(-1, 1))],
                  fill=rng.choice([(190, 184, 172), (226, 222, 212)]), width=rng.randint(2, 6))
    for _ in range(210):
        x = rng.randint(x0 + 2, x0 + sw - 26)
        y = rng.randint(0, H - 1)
        lw = rng.randint(10, 48)
        col = rng.choice([(48, 44, 40), (68, 60, 52), (38, 35, 32)])
        draw.line([(x, y), (min(x0 + sw - 2, x + lw), y + rng.randint(-1, 1))], fill=col, width=rng.randint(1, 4))

    # Strip 2: Warm reddish-cinnamon plated Swiss Stone / Scots Pine bark
    x0 = sw * 2
    draw.rectangle([x0, 0, W - 1, H], fill=(122, 68, 42))
    for _ in range(360):
        x = rng.randint(x0, W - 1)
        y = rng.randint(0, H - 1)
        lh = rng.randint(20, 58)
        col = rng.choice([(82, 42, 26), (148, 82, 48), (168, 96, 56), (62, 34, 22)])
        draw.line([(x, y), (x + rng.randint(-3, 3), y + lh)], fill=col, width=rng.randint(2, 6))

    img = img.filter(ImageFilter.GaussianBlur(radius=0.35))
    out_p = os.path.join(OUT_DIR, "alpine_bark_atlas.png")
    img.save(out_p, "PNG")
    print(f"SAVED: {out_p} ({img.size[0]}x{img.size[1]}, {os.path.getsize(out_p)//1024} KB)")


def main():
    for out_name, src_name in SOURCES.items():
        src = os.path.join(ART_DIR, src_name)
        res = key_white_and_dilate(src, 512)
        dst = os.path.join(OUT_DIR, out_name)
        res.save(dst, "PNG")
        print(f"SAVED: {dst} ({res.size[0]}x{res.size[1]}, {os.path.getsize(dst)//1024} KB)")
    build_bark_atlas()


if __name__ == "__main__":
    main()
