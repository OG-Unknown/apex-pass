"""
Apex Pass — Upgrade weak Superbird PBR textures to photorealistic quality using Blender + numpy.
Upgrades:
  - superbird_woodgrain.png         (rich multi-octave dark American walnut woodgrain)
  - superbird_nose_grille.png       (realistic dense finned radiator core w/ perimeter AO)
  - superbird_tail_plymouth.png     (brushed satin-black anodized aluminum; real 3D chrome letters sit in front)
  - superbird_taillight_albedo.png  (deep translucent ruby Fresnel-fluted lens + silver ribbed reverse bay)
  - superbird_taillight_emissive.png(soft realistic radial incandescent glow behind fluted ruby ribs)
  - superbird_dash_gauges.png       (crisp 5-gauge Rallye cluster w/ subtle redlines, ticks, orange needles)
"""
import os
import math
import numpy as np
import bpy

OUT_DIR = r"D:\apex-pass-main\apex-pass-main\assets\textures_superbird"
os.makedirs(OUT_DIR, exist_ok=True)


def save_rgba(path, arr_rgb, arr_a=None):
    """Save (H, W, 3) float32 [0..1] top-down numpy array to PNG via Blender image API."""
    h, w, _ = arr_rgb.shape
    if arr_a is None:
        arr_a = np.ones((h, w, 1), dtype=np.float32)
    else:
        arr_a = arr_a[:, :, None].astype(np.float32)
    # Flip Y because Blender image pixels start bottom-left
    rgba = np.concatenate([np.clip(arr_rgb, 0.0, 1.0), np.clip(arr_a, 0.0, 1.0)], axis=2)
    rgba = np.flipud(rgba).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=(arr_a is not None))
    img.colorspace_settings.name = "sRGB"
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print(f"SAVED {path} ({w}x{h})")


def hash2d(ix, iy, seed=0):
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    n = (n ^ (n >> 16)) & 0xFFFFFFFF
    return n.astype(np.float32) / 4294967295.0


def value_noise(x, y, seed=0):
    ix = np.floor(x).astype(np.int64)
    iy = np.floor(y).astype(np.int64)
    fx = x - ix
    fy = y - iy
    ux = fx * fx * (3.0 - 2.0 * fx)
    uy = fy * fy * (3.0 - 2.0 * fy)
    v00 = hash2d(ix, iy, seed)
    v10 = hash2d(ix + 1, iy, seed)
    v01 = hash2d(ix, iy + 1, seed)
    v11 = hash2d(ix + 1, iy + 1, seed)
    a = v00 + (v10 - v00) * ux
    b = v01 + (v11 - v01) * ux
    return a + (b - a) * uy


def fbm(x, y, octaves=4, seed=1):
    val = np.zeros_like(x, dtype=np.float32)
    amp = 0.5
    freq = 1.0
    for i in range(octaves):
        val += amp * value_noise(x * freq, y * freq, seed + i * 31)
        freq *= 2.03
        amp *= 0.5
    return val


def make_woodgrain():
    h, w = 512, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32) / 512.0
    # Domain-warped straight walnut veneer with subtle cathedral arches
    warp = fbm(xx * 3.5, yy * 2.2, octaves=4, seed=11) * 0.14
    warp2 = fbm(xx * 9.0 + 4.2, yy * 3.0, octaves=3, seed=29) * 0.035
    grain_coord = (xx + warp + warp2) * 26.0
    rings = 0.5 + 0.5 * np.sin(grain_coord * math.pi + np.sin(yy * 7.5 + warp * 12.0) * 1.4)
    rings = np.power(rings, 0.72)
    # Fine longitudinal open-pore streaks
    pores = fbm(xx * 180.0, yy * 18.0, octaves=2, seed=71)
    pore_dark = np.clip((pores - 0.62) * 3.2, 0.0, 1.0)
    # Subtle broad dark heartwood band
    band = fbm(xx * 2.2, yy * 1.6, octaves=3, seed=101)
    base_dark = np.array([0.085, 0.042, 0.020], dtype=np.float32)
    base_mid = np.array([0.245, 0.125, 0.056], dtype=np.float32)
    base_hi = np.array([0.390, 0.215, 0.098], dtype=np.float32)
    t = np.clip(rings * 0.75 + band * 0.35 - 0.12, 0.0, 1.0)[:, :, None]
    col = np.where(t < 0.5, base_dark + (base_mid - base_dark) * (t * 2.0),
                   base_mid + (base_hi - base_mid) * ((t - 0.5) * 2.0))
    col *= (1.0 - pore_dark[:, :, None] * 0.42)
    # Slight satin sheen warmth
    save_rgba(os.path.join(OUT_DIR, "superbird_woodgrain.png"), col)


def make_nose_grille():
    """Dense dark aluminum radiator core fins + horizontal coolant tubes + recessed AO."""
    h, w = 256, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = yy / h
    # Vertical zig-zag cooling fins
    fin_wave = 0.5 + 0.5 * np.cos(xx * (2.0 * math.pi / 4.2))
    # Horizontal flattened radiator tubes every 14 px
    tube_mask = np.clip(1.0 - np.abs(((yy % 14.0) - 7.0) / 2.2), 0.0, 1.0)
    # Vertical support ribs
    rib_mask = np.exp(-((np.abs((u - 0.25)) / 0.005) ** 2)) + np.exp(-((np.abs((u - 0.50)) / 0.005) ** 2)) + np.exp(-((np.abs((u - 0.75)) / 0.005) ** 2))
    rib_mask = np.clip(rib_mask, 0.0, 1.0)
    # Base metallic dark core
    lum = 0.032 + fin_wave * 0.042 + tube_mask * 0.048 + rib_mask * 0.085
    # Fine metallic oxidation variation
    n = fbm(u * 24.0, v * 8.0, octaves=3, seed=55)
    lum *= (0.82 + n * 0.36)
    # Strong top/bottom/side recess AO inside the intake tunnel
    ao_y = np.clip(np.minimum(v, 1.0 - v) * 5.2, 0.0, 1.0)
    ao_x = np.clip(np.minimum(u, 1.0 - u) * 10.0, 0.0, 1.0)
    ao = 0.28 + 0.72 * (ao_y * 0.8 + 0.2) * (ao_x * 0.6 + 0.4)
    lum *= ao
    col = np.stack([lum * 0.94, lum * 0.98, lum * 1.05], axis=2)
    save_rgba(os.path.join(OUT_DIR, "superbird_nose_grille.png"), col)


def make_tail_panel():
    """Pure brushed satin-black anodized aluminum tail panel (real 3D chrome PLYMOUTH letters mount on top)."""
    h, w = 320, 1536
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = yy / h
    rng = np.random.default_rng(1970)
    row_brush = rng.normal(0.0, 0.0045, size=(h, 1)).astype(np.float32)
    fine_grain = rng.normal(0.0, 0.003, size=(h, w)).astype(np.float32)
    lum = 0.055 + row_brush + fine_grain
    # Subtle anodized horizontal sheen band
    sheen = 0.012 * np.exp(-((v - 0.38) / 0.28) ** 2)
    lum += sheen
    # Subtle perimeter recess AO
    ao_v = np.clip(np.minimum(v, 1.0 - v) * 8.0, 0.0, 1.0)
    ao_u = np.clip(np.minimum(u, 1.0 - u) * 16.0, 0.0, 1.0)
    ao = 0.55 + 0.45 * (ao_v * ao_u)
    lum = np.clip(lum * ao, 0.018, 0.14)
    col = np.stack([lum * 0.95, lum * 0.98, lum * 1.05], axis=2)
    save_rgba(os.path.join(OUT_DIR, "superbird_tail_plymouth.png"), col)


def make_taillight():
    """Photorealistic 1970 Road Runner fluted ruby-red dual lens + crisp chrome dividers + silver ribbed reverse lens."""
    h, w = 288, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = yy / h

    alb = np.full((h, w, 3), 0.045, dtype=np.float32)
    em = np.zeros((h, w, 3), dtype=np.float32)

    # Outer recessed black gasket + bright chrome rim border
    bdr_x = np.minimum(xx, w - 1 - xx)
    bdr_y = np.minimum(yy, h - 1 - yy)
    bdr = np.minimum(bdr_x, bdr_y)
    chrome_outer = (bdr >= 4) & (bdr <= 18)
    alb[chrome_outer] = np.array([0.82, 0.85, 0.89], dtype=np.float32)

    # Left clear/silver ribbed reverse lens bay (x: 34..226, y: 34..254)
    rev_mask = (xx >= 34) & (xx <= 226) & (yy >= 34) & (yy <= 254)
    rev_rim = (xx >= 28) & (xx <= 232) & (yy >= 28) & (yy <= 260) & (~rev_mask)
    alb[rev_rim] = np.array([0.78, 0.81, 0.85], dtype=np.float32)
    # Horizontal Fresnel ribs + soft silver reflector bowl
    cx_r, cy_r = 130.0, 144.0
    dist_r = np.sqrt(((xx - cx_r) / 72.0) ** 2 + ((yy - cy_r) / 78.0) ** 2)
    ribs_r = 0.5 + 0.5 * np.cos(yy * (2.0 * math.pi / 8.0))
    rev_val = 0.52 + 0.24 * np.exp(-dist_r * dist_r * 1.4) + 0.14 * ribs_r
    rev_bulb = np.exp(-(((xx - cx_r) / 34.0) ** 2 + ((yy - cy_r) / 34.0) ** 2))
    rev_val = np.clip(rev_val + 0.22 * rev_bulb, 0.25, 0.96)
    alb[rev_mask] = np.stack([rev_val[rev_mask] * 0.95, rev_val[rev_mask] * 0.98, rev_val[rev_mask] * 1.02], axis=1)

    # Dual horizontal fluted deep ruby-red lenses (top: 34..132, bottom: 156..254, x: 252..990)
    for y0, y1 in [(34, 132), (156, 254)]:
        l_mask = (xx >= 252) & (xx <= 990) & (yy >= y0) & (yy <= y1)
        l_rim = (xx >= 246) & (xx <= 996) & (yy >= y0 - 5) & (yy <= y1 + 5) & (~l_mask)
        alb[l_rim] = np.array([0.80, 0.83, 0.87], dtype=np.float32)

        # Vertical prismatic Fresnel flutes + subtle fine horizontal micro-grooves
        flute_v = 0.5 + 0.5 * np.cos((xx - 252.0) * (2.0 * math.pi / 11.0))
        flute_h = 0.5 + 0.5 * np.cos((yy - y0) * (2.0 * math.pi / 10.0))
        flute = 0.55 + 0.35 * flute_v + 0.10 * flute_h

        # Soft realistic multi-bulb internal reflector glow (no hard ovals!)
        cy_l = 0.5 * (y0 + y1)
        edge_ao = np.clip(np.minimum(np.minimum(xx - 252.0, 990.0 - xx) / 36.0,
                                     np.minimum(yy - y0, y1 - yy) / 14.0), 0.18, 1.0)
        bulb1 = np.exp(-(((xx - 455.0) / 165.0) ** 2 + ((yy - cy_l) / 48.0) ** 2))
        bulb2 = np.exp(-(((xx - 785.0) / 165.0) ** 2 + ((yy - cy_l) / 48.0) ** 2))
        glow = np.clip(0.32 + 0.58 * (bulb1 + bulb2) * 0.78, 0.25, 1.0)

        r_alb = np.clip((0.18 + 0.50 * glow) * flute * edge_ao, 0.04, 0.88)
        g_alb = np.clip(0.015 + 0.045 * glow * flute * edge_ao, 0.005, 0.08)
        b_alb = np.clip(0.018 + 0.032 * glow * flute * edge_ao, 0.005, 0.07)
        alb[l_mask] = np.stack([r_alb[l_mask], g_alb[l_mask], b_alb[l_mask]], axis=1)

        r_em = np.clip((0.45 + 0.65 * (bulb1 + bulb2) * 0.75) * (0.48 + 0.52 * flute_v) * edge_ao, 0.0, 1.0)
        g_em = np.clip(0.03 * r_em + 0.12 * ((bulb1 + bulb2) ** 2) * flute_v, 0.0, 0.35)
        b_em = np.clip(0.02 * r_em, 0.0, 0.12)
        em[l_mask] = np.stack([r_em[l_mask], g_em[l_mask], b_em[l_mask]], axis=1)

    # Central bright chrome divider bar
    div_mask = (xx >= 242) & (xx <= 998) & (yy >= 136) & (yy <= 152)
    alb[div_mask] = np.array([0.85, 0.88, 0.92], dtype=np.float32)
    em[div_mask] = 0.0

    save_rgba(os.path.join(OUT_DIR, "superbird_taillight_albedo.png"), alb)
    save_rgba(os.path.join(OUT_DIR, "superbird_taillight_emissive.png"), em)


def make_dash_gauges():
    """Realistic 1970 Mopar Rallye 5-gauge walnut cluster with brushed chrome bezels, redlines, ticks & orange needles."""
    h, w = 256, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # Dark brushed woodgrain surround
    u = xx / w
    v = yy / h
    wg = fbm(u * 12.0, v * 5.0, octaves=3, seed=44)
    img = np.stack([0.075 + 0.11 * wg, 0.042 + 0.055 * wg, 0.022 + 0.026 * wg], axis=2)

    # Outer thin chrome bezel line
    bdr = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    img[(bdr >= 4) & (bdr <= 9)] = np.array([0.62, 0.65, 0.69], dtype=np.float32)

    gauges = [
        (195.0, 128.0, 96.0, 210.0, True),   # Speedo
        (425.0, 128.0, 96.0, 175.0, True),   # Tach w/ redline
        (630.0, 128.0, 56.0, 190.0, False),  # Fuel
        (765.0, 128.0, 56.0, 250.0, False),  # Temp
        (900.0, 128.0, 56.0, 225.0, False),  # Oil / Amps
    ]
    for cx, cy, r, nd_deg, big in gauges:
        dx = xx - cx
        dy = yy - cy
        dist = np.sqrt(dx * dx + dy * dy)
        ang = np.degrees(np.arctan2(dy, dx))
        # Chrome bezel ring
        img[(dist >= r - 2) & (dist <= r + 7)] = np.array([0.68, 0.71, 0.75], dtype=np.float32)
        img[(dist >= r + 3) & (dist <= r + 5)] = np.array([0.88, 0.90, 0.94], dtype=np.float32)
        # Deep recessed dark dial face with slight radial gradient
        face = dist < r - 2
        vign = 0.035 + 0.035 * np.exp(-((dist / r) ** 2) * 1.8)
        img[face] = np.stack([vign[face], vign[face] * 1.05, vign[face] * 1.15], axis=1)
        # Redline arc on tach
        if big and cx > 300:
            rl = (dist >= r * 0.73) & (dist <= r * 0.80) & (ang >= 5.0) & (ang <= 45.0)
            img[rl] = np.array([0.85, 0.14, 0.10], dtype=np.float32)
        # Radial tick marks (13 major)
        for k in range(25 if big else 11):
            a_deg = 135.0 + k * (270.0 / (24.0 if big else 10.0))
            a_rad = math.radians(a_deg)
            ca, sa = math.cos(a_rad), math.sin(a_rad)
            proj = dx * ca + dy * sa
            perp = np.abs(-dx * sa + dy * ca)
            is_maj = (k % 2 == 0) if big else True
            t_in = r * (0.72 if is_maj else 0.79)
            t_w = (2.2 if is_maj else 1.2)
            tm = (proj >= t_in) & (proj <= r * 0.89) & (perp <= t_w)
            img[tm] = np.array([0.92, 0.94, 0.90], dtype=np.float32)
        # Classic Mopar bright orange needle
        na = math.radians(nd_deg)
        ca, sa = math.cos(na), math.sin(na)
        proj = dx * ca + dy * sa
        perp = np.abs(-dx * sa + dy * ca)
        nm = (proj >= -r * 0.16) & (proj <= r * 0.78) & (perp <= (3.2 if big else 2.2))
        img[nm] = np.array([0.98, 0.34, 0.08], dtype=np.float32)
        # Center needle cap
        img[dist <= (10.0 if big else 7.0)] = np.array([0.72, 0.74, 0.78], dtype=np.float32)
        img[dist <= (4.5 if big else 3.0)] = np.array([0.16, 0.17, 0.19], dtype=np.float32)

    save_rgba(os.path.join(OUT_DIR, "superbird_dash_gauges.png"), img)


if __name__ == "__main__":
    make_woodgrain()
    make_nose_grille()
    make_tail_panel()
    make_taillight()
    make_dash_gauges()
    print("UPGRADED ALL SUPERBIRD V3 TEXTURES SUCCESSFULLY")
