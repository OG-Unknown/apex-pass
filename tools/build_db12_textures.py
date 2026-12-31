"""
Apex Pass — 2024/2025 Aston Martin DB12 Coupe High-Resolution PBR Texture Suite
Pure numpy + Blender 5.3 API -> assets/textures_db12/
"""
import os
import math
import numpy as np
import bpy

OUT_DIR = r"D:\apex-pass-main\apex-pass-main\assets\textures_db12"
os.makedirs(OUT_DIR, exist_ok=True)


def save_img(name, arr_rgb, arr_a=None, colorspace="sRGB"):
    h, w = arr_rgb.shape[:2]
    if arr_rgb.ndim == 2:
        arr_rgb = np.stack([arr_rgb, arr_rgb, arr_rgb], axis=2)
    a = np.ones((h, w, 1), dtype=np.float32) if arr_a is None else arr_a[:, :, None].astype(np.float32)
    rgba = np.flipud(np.concatenate([np.clip(arr_rgb, 0.0, 1.0), np.clip(a, 0.0, 1.0)], axis=2)).astype(np.float32)
    path = os.path.join(OUT_DIR, name)
    img = bpy.data.images.new(name, width=w, height=h, alpha=(arr_a is not None))
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print(f"SAVED {name} ({w}x{h})")


def height_to_normal(ht, strength=2.8):
    dx = (np.roll(ht, -1, axis=1) - np.roll(ht, 1, axis=1)) * strength
    dy = (np.roll(ht, 1, axis=0) - np.roll(ht, -1, axis=0)) * strength
    nx, ny, nz = -dx, dy, np.ones_like(ht)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    return np.stack([nx * inv * 0.5 + 0.5, ny * inv * 0.5 + 0.5, nz * inv * 0.5 + 0.5], axis=2)


def make_carbon():
    s = 512
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    cell = 16.0
    ix, iy = np.floor(xx / cell).astype(np.int32), np.floor(yy / cell).astype(np.int32)
    fx, fy = (xx % cell) / cell, (yy % cell) / cell
    tw = ((ix + iy) % 4) < 2
    sx, sy = np.sin(fx * math.pi), np.sin(fy * math.pi)
    ht = np.where(tw, sx * 0.72 + 0.28, sy * 0.72 + 0.28)
    lum = np.where(tw, 0.036 + 0.082 * (sx ** 1.25), 0.020 + 0.050 * (sy ** 1.25))
    seam = np.minimum(sx, sy)
    lum *= (0.45 + 0.55 * np.clip(seam * 2.0, 0.0, 1.0))
    # Faint green-tinted clearcoat sheen for Aston Q emerald carbon synergy
    alb = np.stack([lum * 0.94, lum * 1.00, lum * 0.97], axis=2)
    save_img("db12_carbon_albedo.png", alb)
    save_img("db12_carbon_normal.png", height_to_normal(ht, 3.2), colorspace="Non-Color")
    save_img("db12_carbon_rough.png", np.where(tw, 0.14, 0.26).astype(np.float32), colorspace="Non-Color")


def make_wings_badge():
    """Crisp 1024x384 enameled Aston Martin Wings badge (2022+ modern simplified wings)."""
    h, w = 384, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = (xx / (w - 1)) * 2.0 - 1.0      # -1..+1
    v = ((yy / (h - 1)) * 2.0 - 1.0)    # -1..+1 (top=-1, bot=+1)
    au = np.abs(u)

    # Outer sleek tapered wing silhouette (wide top edge sweeping inward to rounded base)
    top_edge = -0.68 + 0.16 * (au ** 1.8)
    # Tapered outer diagonal curve toward bottom center
    bot_edge = 0.72 - 0.98 * (au ** 1.18)
    side_max = 0.94 - 0.16 * np.clip((v + 0.68) / 1.4, 0.0, 1.0)
    inside = (v >= top_edge) & (v <= bot_edge) & (au <= side_max)

    # Smooth antialiased alpha edge
    d_top = v - top_edge
    d_bot = bot_edge - v
    d_side = side_max - au
    sdf = np.minimum(np.minimum(d_top * 22.0, d_bot * 20.0), d_side * 18.0)
    alpha = np.clip(sdf * 1.6, 0.0, 1.0)

    # Bright silver/chrome base metal
    img = np.full((h, w, 3), 0.88, dtype=np.float32)
    img[:, :, 2] = 0.92
    # Subtle brushed chrome gradient across wings
    sheen = 0.08 * np.cos(v * 3.2 - u * 0.8)
    img = np.clip(img + sheen[:, :, None], 0.0, 1.0)

    # Feather horizontal groove lines sweeping outward on left & right wings
    for fy in (-0.42, -0.22, -0.02, 0.18, 0.36):
        w_min = 0.28 + max(0.0, fy) * 0.25
        line_y = fy + 0.04 * (au - w_min)
        groove = (au > w_min) & (au < side_max - 0.06) & (np.abs(v - line_y) < 0.032) & inside
        img[groove] = np.array([0.08, 0.10, 0.11], dtype=np.float32)

    # Iconic British Racing Green / dark enamel central rectangle banner
    band = (au < 0.56) & (v > -0.56) & (v < -0.24) & inside
    img[band] = np.array([0.015, 0.16, 0.10], dtype=np.float32)
    # Crisp thin silver frame around green enamel band
    b_in = (au < 0.52) & (v > -0.52) & (v < -0.28)
    b_frame = band & (~b_in)
    img[b_frame] = np.array([0.92, 0.94, 0.96], dtype=np.float32)
    # Fine stylized bright chrome lettering strokes representing ASTON MARTIN wordmark
    for i in range(11):
        tx = -0.44 + i * 0.088
        stroke = (np.abs(u - tx) < 0.011) & (v > -0.45) & (v < -0.35)
        bar = (np.abs(u - tx) < 0.022) & (np.abs(v + 0.40) < 0.010) & ((i % 2) == 0)
        img[stroke | bar] = np.array([0.92, 0.94, 0.96], dtype=np.float32)

    # Central dark shield chevron grooves beneath the banner
    for vy_c in (0.04, 0.22, 0.40):
        ch = (au < 0.28) & (np.abs(v - (vy_c + 0.16 * au)) < 0.026) & inside
        img[ch] = np.array([0.10, 0.12, 0.13], dtype=np.float32)

    # Outer dark chamfer rim
    rim = inside & (sdf < 0.85)
    img[rim] = np.array([0.36, 0.39, 0.42], dtype=np.float32)
    save_img("db12_wings_badge.png", img, arr_a=alpha)


def make_ceramic_rotor():
    """1024x1024 Aston Martin 400mm cross-drilled carbon-ceramic rotor."""
    s = 1024
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    cx = cy = (s - 1) * 0.5
    dx, dy = (xx - cx) / (s * 0.5), (yy - cy) / (s * 0.5)
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    rng = np.random.default_rng(1212)
    speck = rng.normal(0.0, 0.024, size=(s, s)).astype(np.float32)
    rings = 0.022 * np.sin(r * 360.0) + 0.014 * np.cos(ang * 3.0)
    lum = np.clip(0.30 + speck + rings, 0.14, 0.48)
    alb = np.stack([lum * 0.97, lum * 0.97, lum * 1.01], axis=2)
    ht = np.full((s, s), 0.74, dtype=np.float32) + speck * 0.3

    hat = r < 0.44
    alb[hat] = np.array([0.070, 0.075, 0.082], dtype=np.float32)
    ht[hat] = 0.88
    # 10 anodized aluminum floating bobbins
    for k in range(10):
        a = k * (math.tau / 10.0)
        d2 = (dx - math.cos(a) * 0.445) ** 2 + (dy - math.sin(a) * 0.445) ** 2
        alb[d2 < 0.00034] = np.array([0.62, 0.64, 0.68], dtype=np.float32)
        ht[d2 < 0.00034] = 0.98
        alb[d2 < 0.00010] = np.array([0.08, 0.09, 0.10], dtype=np.float32)
        ht[d2 < 0.00010] = 0.68

    # 18 curved radial rows x 5 staggered cross-drilled cooling holes
    for k in range(18):
        ba = k * (math.tau / 18.0)
        for j, rr in enumerate([0.52, 0.615, 0.71, 0.805, 0.90]):
            a = ba + j * 0.064
            d2 = (dx - math.cos(a) * rr) ** 2 + (dy - math.sin(a) * rr) ** 2
            alb[d2 < 0.00025] = np.array([0.11, 0.11, 0.12], dtype=np.float32)
            ht[d2 < 0.00025] = 0.38
            alb[d2 < 0.00014] = np.array([0.010, 0.011, 0.013], dtype=np.float32)
            ht[d2 < 0.00014] = 0.04
    alb[r > 0.975] = np.array([0.035, 0.038, 0.042], dtype=np.float32)
    save_img("db12_rotor_ceramic_albedo.png", alb)
    save_img("db12_rotor_ceramic_normal.png", height_to_normal(ht, 3.6), colorspace="Non-Color")


def make_grille_mesh():
    """Deep dark anodized intercooler & diamond backing mesh behind the 6 Aston vanes."""
    s = 512
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    # Fine diamond cross-mesh over vertical cooling fins
    d1 = np.abs(np.sin((xx + yy * 0.85) * (math.pi / 14.0)))
    d2 = np.abs(np.sin((xx - yy * 0.85) * (math.pi / 14.0)))
    wire = np.clip(1.0 - np.minimum(d1, d2) * 3.8, 0.0, 1.0)
    fins = 0.4 + 0.6 * np.clip(np.cos(xx * (math.tau / 7.0)), 0.0, 1.0)
    lum = 0.016 + 0.042 * fins + 0.195 * wire
    u, v = xx / s, yy / s
    ao = 0.42 + 0.58 * np.clip(np.minimum(np.minimum(u, 1.0 - u), np.minimum(v, 1.0 - v)) * 6.0, 0.0, 1.0)
    save_img("db12_grille_mesh.png", np.stack([lum * ao * 0.96, lum * ao, lum * ao * 1.04], axis=2))


def make_tire_textures():
    """Michelin Pilot Sport S 5 bespoke AML sidewall + asymmetric tread."""
    s = 1024
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    cx = cy = (s - 1) * 0.5
    dx, dy = (xx - cx) / (s * 0.5), (yy - cy) / (s * 0.5)
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    rng = np.random.default_rng(55)
    grain = rng.normal(0.0, 0.007, size=(s, s)).astype(np.float32)
    base = 0.068 + grain
    velvet = (r > 0.78) & (r < 0.93) & (np.sin(ang * 136.0) > -0.15)
    base[velvet] *= 0.48
    # Crisp Michelin-style twin satin rim-guard & shoulder highlight bands
    base[(r > 0.930) & (r < 0.944)] = 0.105
    base[(r > 0.752) & (r < 0.768)] = 0.092
    # Subtle contrasting sidewall stamp arcs (clean crisp dark-grey molded lettering blocks)
    for a0 in (0.3, 3.44):
        in_arc = (r > 0.815) & (r < 0.875) & (np.abs(((ang - a0 + math.pi) % math.tau) - math.pi) < 0.62)
        seg = np.sin(ang * 88.0) > 0.25
        base[in_arc & seg] = 0.135
    ht = np.full((s, s), 0.50, dtype=np.float32) + grain * 1.5
    ht[(r > 0.925) & (r < 0.955)] = 0.84
    ht[(r > 0.75) & (r < 0.775)] = 0.76
    ticks = (r > 0.945) & (r < 0.992) & (np.cos(ang * 96.0) > 0.45)
    ht[ticks] = 0.88
    save_img("db12_tire_sidewall_albedo.png", np.stack([base, base, base * 1.04], axis=2))
    save_img("db12_tire_sidewall_normal.png", height_to_normal(ht, 3.0), colorspace="Non-Color")

    th, tw = 512, 512
    ty, tx = np.mgrid[0:th, 0:tw].astype(np.float32)
    alb_t = np.full((th, tw, 3), 0.042, dtype=np.float32)
    ht_t = np.full((th, tw), 0.88, dtype=np.float32)
    for gx in (98, 200, 308, 412):
        ch = np.abs(tx - gx) < 15.0
        alb_t[ch] = np.array([0.014, 0.015, 0.017], dtype=np.float32)
        ht_t[ch] = 0.14
    diag = (((ty + tx * 0.45) % 42.0) < 7.0) & ((tx < 86) | (tx > 428))
    alb_t[diag] = np.array([0.016, 0.017, 0.020], dtype=np.float32)
    ht_t[diag] = 0.28
    save_img("db12_tire_tread_albedo.png", alb_t)
    save_img("db12_tire_tread_normal.png", height_to_normal(ht_t, 3.6), colorspace="Non-Color")


def make_leather_quilted():
    """Oxford Tan semi-aniline perforated diamond-quilted Aston Martin leather normal + albedo."""
    s = 512
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    # Diamond quilt grid
    p = 64.0
    a = np.abs(((xx + yy) % p) - p * 0.5) / (p * 0.5)
    b = np.abs(((xx - yy) % p) - p * 0.5) / (p * 0.5)
    stitch = np.minimum(a, b)
    # Soft pillowed leather loft inside each diamond
    ht = np.power(np.clip(stitch * 1.4, 0.0, 1.0), 0.55) * 0.85
    seam = stitch < 0.055
    ht[seam] = 0.10
    # Fine leather grain + micro perforations inside pillow
    rng = np.random.default_rng(77)
    grain = rng.normal(0.0, 0.025, size=(s, s)).astype(np.float32)
    perf = (((xx % 16.0 - 8.0) ** 2 + (yy % 16.0 - 8.0) ** 2) < 2.2) & (stitch > 0.18)
    ht[perf] -= 0.28
    # Oxford / Saddle Tan warm cognac leather base
    lum = 0.88 + 0.12 * ht + grain * 0.8
    alb = np.stack([lum * 0.54, lum * 0.27, lum * 0.11], axis=2)
    alb[seam] *= 0.48
    alb[perf] *= 0.55
    save_img("db12_leather_albedo.png", alb)
    save_img("db12_leather_normal.png", height_to_normal(ht, 2.8), colorspace="Non-Color")


def make_cockpit_screens():
    """Aston Martin DB12 Pure Black 10.25-inch infotainment & digital driver cluster."""
    # Infotainment
    h, w = 512, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xx / w, yy / h
    img = np.full((h, w, 3), 0.012, dtype=np.float32)
    glow = np.exp(-(((u - 0.5) / 0.45) ** 2 + ((v - 0.5) / 0.45) ** 2))
    img[:, :, 1] += 0.05 * glow
    img[:, :, 2] += 0.04 * glow
    # Clean emerald top accent bar & 3 Pure Black glass UI tiles
    img[(v > 0.06) & (v < 0.075) & (u > 0.04) & (u < 0.96)] = np.array([0.08, 0.62, 0.42], dtype=np.float32)
    for x0, x1 in [(0.05, 0.44), (0.47, 0.72), (0.75, 0.95)]:
        img[(u > x0) & (u < x1) & (v > 0.14) & (v < 0.88)] = np.array([0.028, 0.036, 0.038], dtype=np.float32)
    # Navigation route arc inside left card
    nav = (u > 0.08) & (u < 0.41) & (np.abs(v - (0.56 - 0.22 * np.sin((u - 0.08) * 18.0))) < 0.012)
    img[nav] = np.array([0.18, 0.86, 0.58], dtype=np.float32)
    # Minimal white-silver UI text bars
    for bx0, bx1, by in [(0.50, 0.69, 0.26), (0.50, 0.64, 0.36), (0.50, 0.67, 0.62), (0.78, 0.91, 0.26), (0.78, 0.89, 0.38)]:
        img[(u > bx0) & (u < bx1) & (v > by) & (v < by + 0.024)] = np.array([0.62, 0.70, 0.68], dtype=np.float32)
    save_img("db12_infotainment_ui.png", img)

    # Driver cluster
    ch, cw = 384, 1024
    cy, cx = np.mgrid[0:ch, 0:cw].astype(np.float32)
    cu, cv = cx / cw, cy / ch
    cimg = np.full((ch, cw, 3), 0.010, dtype=np.float32)
    for ox, col in [(0.22, [0.85, 0.90, 0.88]), (0.78, [0.12, 0.84, 0.56])]:
        d = np.sqrt(((cu - ox) * 2.5) ** 2 + ((cv - 0.54) * 1.15) ** 2)
        ring = (d > 0.36) & (d < 0.40) & (cv < 0.78)
        cimg[ring] = np.array(col, dtype=np.float32)
        inner = (d > 0.30) & (d < 0.315) & (cv < 0.78)
        cimg[inner] = np.array([0.22, 0.30, 0.28], dtype=np.float32)
    # Central mini map / emerald accent bar
    cimg[(cu > 0.40) & (cu < 0.60) & (cv > 0.80) & (cv < 0.82)] = np.array([0.12, 0.84, 0.56], dtype=np.float32)
    save_img("db12_cluster_ui.png", cimg)


def make_plate():
    """Crisp European/Alpine plate base for APEX • DB12."""
    h, w = 256, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    img = np.full((h, w, 3), 0.90, dtype=np.float32)
    ht = np.full((h, w), 0.46, dtype=np.float32)
    bdr = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    img[(bdr >= 6) & (bdr <= 18)] = np.array([0.05, 0.06, 0.07], dtype=np.float32)
    ht[(bdr >= 6) & (bdr <= 18)] = 0.88
    # British Racing Green Aston left strip!
    img[xx < 118] = np.array([0.018, 0.20, 0.12], dtype=np.float32)
    save_img("db12_plate_apex.png", img)
    save_img("db12_plate_apex_normal.png", height_to_normal(ht, 2.6), colorspace="Non-Color")


def make_exhaust_tint():
    h, w = 128, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    r = np.interp(u, [0.0, 0.45, 0.78, 1.0], [0.08, 0.28, 0.52, 0.82])
    g = np.interp(u, [0.0, 0.45, 0.78, 1.0], [0.08, 0.28, 0.54, 0.84])
    b = np.interp(u, [0.0, 0.45, 0.78, 1.0], [0.09, 0.30, 0.58, 0.86])
    save_img("db12_exhaust_tint.png", np.stack([r, g, b], axis=2))


if __name__ == "__main__":
    make_carbon()
    make_wings_badge()
    make_ceramic_rotor()
    make_grille_mesh()
    make_tire_textures()
    make_leather_quilted()
    make_cockpit_screens()
    make_plate()
    make_exhaust_tint()
    print("ALL DB12 TEXTURES CREATED!")
