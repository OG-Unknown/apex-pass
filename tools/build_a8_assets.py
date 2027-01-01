import os
import numpy as np
from PIL import Image, ImageFilter

SRC_DIR = r"C:\Users\DELL\.gemini\antigravity\brain\3b074815-6fe2-4e8a-98cf-5e09de93789b"
OUT_DIR = r"D:\apex-pass-main\apex-pass-main\assets\textures_a8"
os.makedirs(OUT_DIR, exist_ok=True)


def find_src(prefix):
    for fn in sorted(os.listdir(SRC_DIR)):
        if fn.startswith(prefix) and (fn.endswith(".jpg") or fn.endswith(".png")):
            return os.path.join(SRC_DIR, fn)
    raise FileNotFoundError(f"No source matching {prefix}")


def make_normal_from_rgb(img_rgb: Image.Image, strength: float = 2.6, tile_wrap: bool = True) -> Image.Image:
    arr = np.asarray(img_rgb.convert("L"), dtype=np.float32) / 255.0
    if tile_wrap:
        dx = np.roll(arr, -1, axis=1) - np.roll(arr, 1, axis=1)
        dy = np.roll(arr, -1, axis=0) - np.roll(arr, 1, axis=0)
    else:
        dx = np.zeros_like(arr)
        dy = np.zeros_like(arr)
        dx[:, 1:-1] = arr[:, 2:] - arr[:, :-2]
        dy[1:-1, :] = arr[2:, :] - arr[:-2, :]
    nx = -dx * strength
    ny = dy * strength  # OpenGL nor_gl convention (+Y up)
    nz = np.ones_like(arr)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    n_rgb = np.stack([(nx / norm) * 0.5 + 0.5, (ny / norm) * 0.5 + 0.5, (nz / norm) * 0.5 + 0.5], axis=-1)
    return Image.fromarray(np.clip(n_rgb * 255.0, 0, 255).astype(np.uint8), mode="RGB")


def make_seamless_horiz(arr: np.ndarray, blend_frac: float = 0.14) -> np.ndarray:
    h, w, c = arr.shape
    half = w // 2
    # Shift by half so original seam is in the middle, then crossfade against mirrored center? Better: cosine blend edge strip
    out = arr.copy().astype(np.float32)
    b = max(8, int(w * blend_frac))
    # Use periodic mirror-shift crossfade:
    shifted = np.roll(out, w // 2, axis=1)
    mask = np.zeros((1, w, 1), dtype=np.float32)
    t = np.linspace(0.0, 1.0, b, dtype=np.float32)
    ramp = 0.5 - 0.5 * np.cos(t * np.pi)
    mask[0, :b, 0] = 1.0 - ramp
    mask[0, -b:, 0] = ramp
    # Blend shifted seam cleanly onto edges where original wraps
    res = out * (1.0 - mask) + shifted * mask
    return np.clip(res, 0, 255).astype(np.uint8)


def make_seamless_tile(img: Image.Image, blend_frac: float = 0.16) -> Image.Image:
    arr = np.asarray(img.convert("RGB"), dtype=np.float32)
    h, w, _ = arr.shape
    # Horizontal blend
    bx = max(8, int(w * blend_frac))
    sx = np.roll(arr, w // 2, axis=1)
    mx = np.zeros((1, w, 1), dtype=np.float32)
    tx = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, bx, dtype=np.float32))
    mx[0, :bx, 0] = 1.0 - tx
    mx[0, -bx:, 0] = tx
    arr = arr * (1.0 - mx) + sx * mx
    # Vertical blend
    by = max(8, int(h * blend_frac))
    sy = np.roll(arr, h // 2, axis=0)
    my = np.zeros((h, 1, 1), dtype=np.float32)
    ty = 0.5 - 0.5 * np.cos(np.linspace(0, np.pi, by, dtype=np.float32))
    my[:by, 0, 0] = 1.0 - ty
    my[-by:, 0, 0] = ty
    arr = arr * (1.0 - my) + sy * my
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB")


def process_sky():
    im = Image.open(find_src("sky_alps_golden")).convert("RGB")
    w, h = im.size
    # Crop bottom ~6% where faint distant silhouette hills start so sky horizon is 100% clean glowing mist!
    im = im.crop((0, 0, w, int(h * 0.90))).resize((2048, 568), Image.Resampling.LANCZOS)
    top_arr = np.asarray(im, dtype=np.uint8)
    top_arr = make_seamless_horiz(top_arr, blend_frac=0.14)

    # Build full 2048x1024 equirectangular sphere (sky covers down to 568px so horizon always sits behind mountains!)
    eq = np.zeros((1024, 2048, 3), dtype=np.float32)
    eq[:568, :, :] = top_arr.astype(np.float32)
    # Softly blur horizon mean haze color horizontally so lower hemisphere has zero vertical streaks
    horiz_im = Image.fromarray(top_arr[540:568, :, :], mode="RGB").resize((128, 1), Image.Resampling.BILINEAR).filter(ImageFilter.GaussianBlur(radius=4)).resize((2048, 1), Image.Resampling.BICUBIC)
    horiz_row = np.asarray(horiz_im, dtype=np.float32)
    deep_ground = np.array([[[62.0, 82.0, 108.0]]], dtype=np.float32)
    t_low = np.linspace(0.0, 1.0, 1024 - 568, dtype=np.float32)[:, None, None]
    t_smooth = np.power(t_low, 0.50)
    eq[568:, :, :] = horiz_row * (1.0 - t_smooth) + deep_ground * t_smooth
    out_im = Image.fromarray(np.clip(eq, 0, 255).astype(np.uint8), mode="RGB")
    out_im.save(os.path.join(OUT_DIR, "sky_alps_golden_eq.jpg"), quality=90, optimize=True)
    out_im.resize((1024, 512), Image.Resampling.LANCZOS).save(
        os.path.join(OUT_DIR, "sky_alps_golden_eq_m.jpg"), quality=86, optimize=True
    )
    print("OK sky_alps_golden_eq.jpg")


def process_asphalt():
    im = Image.open(find_src("asphalt_race_tarmac")).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
    im = make_seamless_tile(im, 0.12)
    im.save(os.path.join(OUT_DIR, "asphalt_race_albedo.jpg"), quality=88, optimize=True)
    nrm = make_normal_from_rgb(im, strength=3.4, tile_wrap=True)
    nrm.save(os.path.join(OUT_DIR, "asphalt_race_normal.jpg"), quality=85, optimize=True)
    # Roughness variation from inverted micro-grain brightness (crushed mineral tips smoother, crevices rougher)
    g = np.asarray(im.convert("L"), dtype=np.float32) / 255.0
    r = np.clip(0.84 - (g - g.mean()) * 0.65, 0.56, 0.94)
    Image.fromarray((r * 255).astype(np.uint8), mode="L").resize((512, 512), Image.Resampling.LANCZOS).save(
        os.path.join(OUT_DIR, "asphalt_race_rough.jpg"), quality=84, optimize=True
    )
    print("OK asphalt_race")


def process_curb():
    im = Image.open(find_src("curb_red_white")).convert("RGB").resize((1024, 512), Image.Resampling.LANCZOS)
    arr = np.asarray(im, dtype=np.uint8)
    arr = make_seamless_horiz(arr, 0.08)
    out = Image.fromarray(arr, mode="RGB")
    out.save(os.path.join(OUT_DIR, "curb_red_white_albedo.jpg"), quality=88, optimize=True)
    nrm = make_normal_from_rgb(out, strength=3.0, tile_wrap=True)
    nrm.save(os.path.join(OUT_DIR, "curb_red_white_normal.jpg"), quality=84, optimize=True)
    print("OK curb_red_white")


def process_banners():
    sp = Image.open(find_src("sponsor_banner_atlas")).convert("RGB")
    w, h = sp.size
    top = sp.crop((0, 0, w, int(h * 0.49))).resize((1024, 256), Image.Resampling.LANCZOS)
    bot = sp.crop((0, int(h * 0.51), w, h)).resize((1024, 256), Image.Resampling.LANCZOS)
    top.save(os.path.join(OUT_DIR, "sponsor_apex_alps.jpg"), quality=89, optimize=True)
    bot.save(os.path.join(OUT_DIR, "sponsor_turbo_gp.jpg"), quality=89, optimize=True)

    gn = Image.open(find_src("gantry_banner_a8")).convert("RGB")
    gw, gh = gn.size
    # Crop crisp central horizontal strip keeping full lettering + checkered edge framing
    gn_crop = gn.crop((0, int(gh * 0.16), gw, int(gh * 0.84))).resize((1024, 256), Image.Resampling.LANCZOS)
    gn_crop.save(os.path.join(OUT_DIR, "gantry_banner_a8.jpg"), quality=90, optimize=True)

    ch = Image.open(find_src("chevron_arrow_a8")).convert("RGB").resize((512, 256), Image.Resampling.LANCZOS)
    ch.save(os.path.join(OUT_DIR, "chevron_arrow_a8.jpg"), quality=89, optimize=True)

    gs = Image.open(find_src("grandstand_crowd_a8")).convert("RGB").resize((1024, 512), Image.Resampling.LANCZOS)
    gs.save(os.path.join(OUT_DIR, "grandstand_crowd_a8.jpg"), quality=87, optimize=True)

    tp = Image.open(find_src("tecpro_barrier_a8")).convert("RGB").resize((1024, 512), Image.Resampling.LANCZOS)
    tp_arr = make_seamless_horiz(np.asarray(tp, dtype=np.uint8), 0.04)
    tp_out = Image.fromarray(tp_arr, mode="RGB")
    tp_out.save(os.path.join(OUT_DIR, "tecpro_barrier_a8.jpg"), quality=88, optimize=True)
    make_normal_from_rgb(tp_out, strength=3.2, tile_wrap=True).save(
        os.path.join(OUT_DIR, "tecpro_barrier_normal.jpg"), quality=84, optimize=True
    )
    print("OK banners, grandstand, chevron, tecpro")


def process_terrain():
    im = Image.open(find_src("alpine_grass_rock")).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
    im = make_seamless_tile(im, 0.14)
    im.save(os.path.join(OUT_DIR, "alpine_grass_albedo.jpg"), quality=88, optimize=True)
    make_normal_from_rgb(im, strength=3.6, tile_wrap=True).save(
        os.path.join(OUT_DIR, "alpine_grass_normal.jpg"), quality=84, optimize=True
    )
    print("OK alpine_grass")


def cutout_white_bg_tree(src_prefix: str, out_name: str, rgb_mult=(1.0, 1.0, 1.0), size=(512, 768)):
    im = Image.open(find_src(src_prefix)).convert("RGB")
    arr = np.asarray(im, dtype=np.float32) / 255.0

    # Pure white background keying + saturation check so dark trunks & green needles stay 100% opaque
    maxc = arr.max(axis=-1)
    minc = arr.min(axis=-1)
    sat = (maxc - minc) / (maxc + 1e-5)
    luma = 0.299 * arr[..., 0] + 0.587 * arr[..., 1] + 0.114 * arr[..., 2]

    # Distance from pure white (1,1,1)
    dw = np.sqrt(np.sum((1.0 - arr) ** 2, axis=-1))
    # Smooth alpha curve: near-white low-sat pixels -> transparent, pine needles/bark -> solid
    bg_score = np.clip((dw - 0.11) / 0.24, 0.0, 1.0)
    sat_boost = np.clip((sat - 0.04) / 0.12, 0.0, 1.0)
    alpha = np.clip(np.maximum(bg_score, sat_boost * np.clip((0.97 - minc) / 0.10, 0.0, 1.0)), 0.0, 1.0)
    # Crush very faint white dust completely to 0
    alpha[luma > 0.965] = 0.0
    alpha[(luma > 0.90) & (sat < 0.07)] = 0.0

    # Color decontamination: remove white background bleed from semi-transparent edge needles!
    rgb_clean = arr.copy()
    edge_mask = (alpha > 0.04) & (alpha < 0.95)
    safe_a = np.maximum(alpha[edge_mask], 0.22)[:, None]
    rgb_clean[edge_mask] = np.clip((arr[edge_mask] - (1.0 - safe_a)) / safe_a, 0.0, 1.0)

    # Dilate opaque needle colors into transparent pixels (prevents white mipmap fringe!)
    rgb_uint8 = np.clip(rgb_clean * 255.0, 0, 255).astype(np.uint8)
    alpha_u8 = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    bg_rgb = Image.fromarray(rgb_uint8, "RGB")
    # Fill fully transparent pixels with median foliage dark green so bilinear filtering never halos white
    solid_mask = alpha > 0.45
    if solid_mask.any():
        med = np.median(arr[solid_mask], axis=0) * 0.72
        med_u8 = np.clip(med * 255.0, 0, 255).astype(np.uint8)
        rgb_uint8[~(alpha > 0.08)] = med_u8

    # Optional subtle species color grading
    rf = (rgb_uint8.astype(np.float32) / 255.0) * np.array(rgb_mult, dtype=np.float32)[None, None, :]
    rgb_uint8 = np.clip(rf * 255.0, 0, 255).astype(np.uint8)

    rgba = np.dstack([rgb_uint8, alpha_u8])
    out = Image.fromarray(rgba, mode="RGBA")
    # Trim empty side/top margins & align trunk root cleanly at bottom 99% so ZERO trees float above ground!
    bbox = out.split()[3].point(lambda p: 255 if p > 60 else 0).getbbox()
    if bbox:
        l, t, r, b = bbox
        # Keep slight padding left/right/top, tightly anchor trunk base at bottom!
        pad_x = max(8, int((r - l) * 0.04))
        pad_t = max(8, int((b - t) * 0.02))
        l = max(0, l - pad_x)
        r = min(out.width, r + pad_x)
        t = max(0, t - pad_t)
        out = out.crop((l, t, r, b))
    # Resize preserving aspect onto centered canvas with trunk touching bottom row
    tw, th = size
    scale = min((tw - 8) / out.width, (th - 6) / out.height)
    nw, nh = max(1, int(out.width * scale)), max(1, int(out.height * scale))
    resized = out.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (tw, th), (24, 40, 22, 0))
    canvas.paste(resized, ((tw - nw) // 2, th - nh))
    # Re-ensure transparent pixels carry dark foliage RGB (not zero black) to avoid dark mip borders
    ca = np.asarray(canvas, dtype=np.uint8).copy()
    if ca[..., 3].max() > 0:
        sm = ca[..., 3] > 128
        med2 = np.median(ca[sm, :3], axis=0).astype(np.uint8)
        ca[ca[..., 3] < 12, :3] = med2
    Image.fromarray(ca, "RGBA").save(os.path.join(OUT_DIR, out_name), optimize=True)
    print("OK", out_name)


if __name__ == "__main__":
    process_sky()
    process_asphalt()
    process_curb()
    process_banners()
    process_terrain()
    cutout_white_bg_tree("fir_tree_spruce_cutout", "fir_spruce_a8.png", rgb_mult=(0.94, 1.02, 0.90))
    cutout_white_bg_tree("fir_tree_larch_cutout", "fir_larch_a8.png", rgb_mult=(1.04, 1.00, 0.88))
    cutout_white_bg_tree("fir_tree_spruce_cutout", "fir_blue_spruce_a8.png", rgb_mult=(0.78, 0.96, 1.06))
    print("ALL_A8_ASSETS_READY:", sorted(os.listdir(OUT_DIR)))
