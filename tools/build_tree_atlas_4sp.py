"""
Build a photorealistic 2x2 RGBA Alpine Tree Atlas (1024x1024) from 4 REAL botanical cutouts:
  (0, 0) Species 0: Norway Spruce / Alpine Fir (fir_spruce_a8.png)
  (1, 0) Species 1: Golden Alpine Larch (fir_larch_a8.png)
  (0, 1) Species 2: Silver Birch / Autumn Beech (raw_birch_a8_v2 JPG -> cleanly matted keeping pale white bark!)
  (1, 1) Species 3: Swiss Stone Pine (raw_stone_pine_a8_v3 JPG -> cleanly matted!)
"""
import os
from collections import deque
from PIL import Image, ImageEnhance
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(ROOT, "assets", "textures_a8")
ART_DIR = r"C:\Users\DELL\.gemini\antigravity\brain\2dd7fa6d-c812-4ccb-96b5-18c51182cb83"
TILE = 512
ATLAS_OUT = os.path.join(TEX_DIR, "trees_atlas_4sp.png")


def key_white_preserve_bark(jpg_path: str, preserve_trunk_bottom: bool = False) -> Image.Image:
    """Cleanly remove pure white studio background & inner sky gaps while protecting pale birch bark."""
    im = Image.open(jpg_path).convert("RGB")
    arr = np.array(im, dtype=np.float32)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    sat = (mx - mn) / np.maximum(mx, 1.0)
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    # Candidate background pixels: very bright AND very low saturation (pure neutral white)
    bg_cand = (lum > 236.0) & (sat < 0.085)

    # Outer flood fill first to classify connected exterior background cleanly
    ext = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if bg_cand[0, x]: ext[0, x] = True; q.append((0, x))
        if bg_cand[h - 1, x]: ext[h - 1, x] = True; q.append((h - 1, x))
    for y in range(h):
        if bg_cand[y, 0]: ext[y, 0] = True; q.append((y, 0))
        if bg_cand[y, w - 1]: ext[y, w - 1] = True; q.append((y, w - 1))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not ext[ny, nx] and bg_cand[ny, nx]:
                ext[ny, nx] = True
                q.append((ny, nx))

    # Also knock out interior bright white sky holes in the crown (above trunk base)
    if preserve_trunk_bottom:
        yy = np.arange(h)[:, None]
        crown_hole = (lum > 238.0) & (sat < 0.07) & (yy < int(h * 0.72))
        is_bg = ext | crown_hole
    else:
        crown_hole = (lum > 234.0) & (sat < 0.09)
        is_bg = ext | crown_hole

    # Soft anti-aliased edge ramp around white pixels touching foliage
    alpha = np.where(is_bg, 0.0, 255.0).astype(np.float32)
    # Feather semi-white fringe pixels directly bordering background
    fringe = (~is_bg) & (lum > 212.0) & (sat < 0.14)
    if preserve_trunk_bottom:
        # Don't eat pale silver birch trunk below y=0.68
        yy = np.arange(h)[:, None]
        fringe = fringe & (yy < int(h * 0.68))
    alpha_fringe = np.clip((242.0 - lum) / 36.0, 0.0, 1.0) * 255.0
    alpha = np.where(fringe, np.minimum(alpha, alpha_fringe), alpha)

    # Mild color defringe: un-mix white background spill on semi-transparent edge pixels
    rgb = arr.copy()
    semi = (alpha > 8.0) & (alpha < 245.0)
    a_n = np.maximum(alpha / 255.0, 0.25)
    for c in range(3):
        unmixed = (rgb[:, :, c] - (1.0 - a_n) * 250.0) / a_n
        rgb[:, :, c] = np.where(semi, np.clip(unmixed, 0.0, 255.0), rgb[:, :, c])

    out = np.dstack([np.clip(rgb, 0, 255), np.clip(alpha, 0, 255)]).astype(np.uint8)
    return Image.fromarray(out)


def fit_tile(im: Image.Image, scale_w: float = 0.90, scale_h: float = 0.94, bottom_pad: int = 4) -> Image.Image:
    im = im.convert("RGBA")
    bbox = im.getchannel("A").point(lambda p: 255 if p > 28 else 0).getbbox()
    if bbox:
        im = im.crop(bbox)
    tw, th = int(TILE * scale_w), int(TILE * scale_h)
    r = min(tw / im.width, th / im.height)
    nw, nh = max(1, int(im.width * r)), max(1, int(im.height * r))
    im = im.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (TILE, TILE), (0, 0, 0, 0))
    canvas.paste(im, ((TILE - nw) // 2, TILE - nh - bottom_pad), im)
    return canvas


def dilate_rgb(im: Image.Image, radius: int = 10) -> Image.Image:
    """Bleed valid foliage RGB outward into transparent pixels -> ZERO dark/white mipmap halos!"""
    arr = np.array(im, dtype=np.float32)
    alpha = arr[:, :, 3]
    rgb = arr[:, :, :3].copy()
    valid = alpha > 24.0
    for _ in range(radius):
        if valid.all():
            break
        inv = ~valid
        acc = np.zeros_like(rgb)
        cnt = np.zeros((rgb.shape[0], rgb.shape[1]), dtype=np.float32)
        for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            sr = np.roll(rgb, shift=(dy, dx), axis=(0, 1))
            sv = np.roll(valid, shift=(dy, dx), axis=(0, 1))
            acc += sr * sv[:, :, None]
            cnt += sv.astype(np.float32)
        fill = inv & (cnt > 0)
        rgb[fill] = acc[fill] / cnt[fill][:, None]
        valid = valid | fill
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha]).astype(np.uint8))


def main():
    spruce = Image.open(os.path.join(TEX_DIR, "fir_spruce_a8.png")).convert("RGBA")
    larch = ImageEnhance.Color(Image.open(os.path.join(TEX_DIR, "fir_larch_a8.png")).convert("RGBA")).enhance(1.30)
    birch = key_white_preserve_bark(os.path.join(ART_DIR, "raw_birch_a8_v2_1798813535732.jpg"), preserve_trunk_bottom=True)
    stone_pine = key_white_preserve_bark(os.path.join(ART_DIR, "raw_stone_pine_a8_v3_1798813571773.jpg"), preserve_trunk_bottom=False)

    t00 = fit_tile(spruce, 0.88, 0.94, 4)      # (0, 0) Norway Spruce
    t10 = fit_tile(larch, 0.90, 0.94, 4)       # (1, 0) Golden Alpine Larch
    t01 = fit_tile(birch, 0.90, 0.94, 4)       # (0, 1) Silver Birch / Autumn Beech
    t11 = fit_tile(stone_pine, 0.92, 0.94, 4)  # (1, 1) Swiss Stone Pine

    atlas = Image.new("RGBA", (TILE * 2, TILE * 2), (0, 0, 0, 0))
    # Dilate each tile independently so colors NEVER bleed across quadrant borders!
    atlas.paste(dilate_rgb(t00, 10), (0, 0))
    atlas.paste(dilate_rgb(t10, 10), (TILE, 0))
    atlas.paste(dilate_rgb(t01, 10), (0, TILE))
    atlas.paste(dilate_rgb(t11, 10), (TILE, TILE))
    atlas.save(ATLAS_OUT, "PNG")
    print(f"SAVED: {ATLAS_OUT} ({atlas.size[0]}x{atlas.size[1]}, {os.path.getsize(ATLAS_OUT)//1024} KB)")


if __name__ == "__main__":
    main()
