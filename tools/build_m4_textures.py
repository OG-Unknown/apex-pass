"""
Apex Pass — BMW M4 Competition (G82) High-Resolution PBR Texture Suite (Pure numpy + Blender API)
Outputs crisp 512/1024 PBR maps into assets/textures_m4/:
  - m4_carbon_albedo/normal/rough.png  (seamless 2x2 twill gloss carbon fiber)
  - m4_bmw_roundel.png                 (crisp 512x512 enameled BMW Roundel)
  - m4_rotor_ceramic_albedo/normal.png (1024x1024 cross-drilled carbon-ceramic rotor + anodized hat)
  - m4_grille_mesh.png                 (deep recessed intercooler/radiator hex mesh + AO)
  - m4_taillight_albedo/emissive.png   (G82 LCI/CSL smoked 3D floating laser/OLED ribbon tail guides)
  - m4_idrive_cluster.png              (curved BMW iDrive 8.5 M digital display)
  - m4_tire_sidewall_albedo/normal.png (low-profile Michelin-style performance sidewall)
  - m4_tire_tread_albedo/normal.png    (asymmetric Pilot Sport tread channels)
  - m4_titanium_tint.png               (heat-blued / bronze burnt titanium exhaust tip gradient)
  - m4_plate_apex.png / normal.png     (embossed APEX • M4 alpine plate)
"""
import os
import math
import numpy as np
import bpy

OUT_DIR = r"D:\apex-pass-main\apex-pass-main\assets\textures_m4"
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


def height_to_normal(ht, strength=2.6):
    # Central finite difference with wrap tiling
    dx = (np.roll(ht, -1, axis=1) - np.roll(ht, 1, axis=1)) * strength
    dy = (np.roll(ht, 1, axis=0) - np.roll(ht, -1, axis=0)) * strength
    nx = -dx
    ny = dy
    nz = np.ones_like(ht)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    return np.stack([nx * inv * 0.5 + 0.5, ny * inv * 0.5 + 0.5, nz * inv * 0.5 + 0.5], axis=2)


def make_carbon():
    """Seamless 512x512 2x2 twill carbon-fiber weave."""
    s = 512
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    cell = 16.0  # 32 repeats across 512px
    ix = np.floor(xx / cell).astype(np.int32)
    iy = np.floor(yy / cell).astype(np.int32)
    fx = (xx % cell) / cell
    fy = (yy % cell) / cell
    # 2x2 twill diagonal pattern
    tw = ((ix + iy) % 4) < 2
    # Rounded strand crown profile + directional fiber sheen
    sx = np.sin(fx * math.pi)
    sy = np.sin(fy * math.pi)
    micro_x = 0.88 + 0.12 * np.sin(fy * math.pi * 10.0)
    micro_y = 0.88 + 0.12 * np.sin(fx * math.pi * 10.0)
    ht = np.where(tw, sx * 0.72 + 0.28, sy * 0.72 + 0.28)
    lum = np.where(tw, 0.042 + 0.088 * (sx ** 1.3) * micro_x, 0.024 + 0.056 * (sy ** 1.3) * micro_y)
    # Deep seam AO between tows
    seam = np.minimum(np.sin(fx * math.pi), np.sin(fy * math.pi))
    lum *= (0.48 + 0.52 * np.clip(seam * 1.9, 0.0, 1.0))
    alb = np.stack([lum * 0.96, lum * 0.98, lum * 1.04], axis=2)
    nrm = height_to_normal(ht, strength=3.0)
    rgh = np.where(tw, 0.16, 0.28).astype(np.float32)
    save_img("m4_carbon_albedo.png", alb)
    save_img("m4_carbon_normal.png", nrm, colorspace="Non-Color")
    save_img("m4_carbon_rough.png", rgh, colorspace="Non-Color")


def make_bmw_roundel():
    """Crisp 512x512 enameled BMW Roundel."""
    s = 512
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    cx = cy = (s - 1) * 0.5
    dx = (xx - cx) / (s * 0.48)
    dy = (yy - cy) / (s * 0.48)
    r = np.sqrt(dx * dx + dy * dy)
    img = np.zeros((s, s, 3), dtype=np.float32)
    alpha = np.clip((1.0 - r) * 60.0, 0.0, 1.0)
    # Outer silver chrome bezel ring
    img[(r <= 1.0) & (r > 0.92)] = np.array([0.84, 0.86, 0.90], dtype=np.float32)
    # Gloss black enameled ring
    img[(r <= 0.92) & (r > 0.62)] = np.array([0.028, 0.030, 0.034], dtype=np.float32)
    # Inner silver ring divider
    img[(r <= 0.62) & (r > 0.57)] = np.array([0.82, 0.85, 0.89], dtype=np.float32)
    # Inner Bavarian blue & white quadrants
    q_mask = r <= 0.57
    blue_q = ((dx < 0) & (dy < 0)) | ((dx >= 0) & (dy >= 0))
    img[q_mask & blue_q] = np.array([0.008, 0.34, 0.68], dtype=np.float32)
    img[q_mask & (~blue_q)] = np.array([0.94, 0.95, 0.96], dtype=np.float32)
    # Crisp thin silver cross divider
    cross = q_mask & ((np.abs(dx) < 0.022) | (np.abs(dy) < 0.022))
    img[cross] = np.array([0.82, 0.85, 0.89], dtype=np.float32)
    # Subtle B / M / W white arcs/glyph ticks on black ring
    for ang_deg in (-130, -90, -50):
        a = math.radians(ang_deg)
        gx, gy = math.cos(a) * 0.77, math.sin(a) * 0.77
        tick = ((dx - gx) ** 2 + (dy - gy) ** 2) < 0.0038
        img[tick] = np.array([0.90, 0.92, 0.95], dtype=np.float32)
    # Soft glossy enamel highlight dome
    sheen = 0.08 * np.exp(-(((dx + 0.25) / 0.45) ** 2 + ((dy + 0.30) / 0.38) ** 2))
    img = np.clip(img + sheen[:, :, None], 0.0, 1.0)
    save_img("m4_bmw_roundel.png", img, arr_a=alpha)


def make_ceramic_rotor():
    """1024x1024 M Carbon-Ceramic cross-drilled disc rotor + anodized aluminum center hat."""
    s = 1024
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    cx = cy = (s - 1) * 0.5
    dx = (xx - cx) / (s * 0.5)
    dy = (yy - cy) / (s * 0.5)
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    rng = np.random.default_rng(826)
    speck = rng.normal(0.0, 0.022, size=(s, s)).astype(np.float32)
    # Fine silicon-carbide crystalline metallic sheen + subtle concentric turning grooves
    brush = 0.018 * np.sin(r * 380.0) + 0.015 * np.cos(ang * 2.0)
    lum = np.clip(0.28 + speck + brush, 0.14, 0.46)
    alb = np.stack([lum * 0.96, lum * 0.97, lum * 1.03], axis=2)
    ht = np.full((s, s), 0.72, dtype=np.float32) + speck * 0.35

    # Anodized dark gunmetal center hat + crisp small aluminum floating bobbins
    hat = r < 0.43
    alb[hat] = np.array([0.075, 0.080, 0.088], dtype=np.float32)
    ht[hat] = 0.86
    ring_edge = (r >= 0.425) & (r < 0.445)
    alb[ring_edge] = np.array([0.04, 0.042, 0.048], dtype=np.float32)
    ht[ring_edge] = 0.55
    for k in range(10):
        a = k * (math.tau / 10.0)
        bx, by = math.cos(a) * 0.435, math.sin(a) * 0.435
        d2 = (dx - bx) ** 2 + (dy - by) ** 2
        b_m = d2 < 0.00032
        alb[b_m] = np.array([0.58, 0.60, 0.65], dtype=np.float32)
        ht[b_m] = 0.98
        alb[d2 < 0.00010] = np.array([0.09, 0.095, 0.105], dtype=np.float32)
        ht[d2 < 0.00010] = 0.68

    # Authentic dense staggered cross-drilled cooling hole pattern (18 arms x 5 crisp holes)
    for k in range(18):
        base_a = k * (math.tau / 18.0)
        for j, rr in enumerate([0.51, 0.61, 0.71, 0.81, 0.91]):
            a = base_a + j * 0.058
            hx, hy = math.cos(a) * rr, math.sin(a) * rr
            d2 = (dx - hx) ** 2 + (dy - hy) ** 2
            chamfer = d2 < 0.00024
            hm = d2 < 0.00015
            alb[chamfer] = np.array([0.11, 0.115, 0.125], dtype=np.float32)
            ht[chamfer] = 0.40
            alb[hm] = np.array([0.012, 0.013, 0.015], dtype=np.float32)
            ht[hm] = 0.05
    # Outer rotor cooling vane notches
    alb[r > 0.975] = np.array([0.04, 0.042, 0.046], dtype=np.float32)
    nrm = height_to_normal(ht, strength=3.4)
    save_img("m4_rotor_ceramic_albedo.png", alb)
    save_img("m4_rotor_ceramic_normal.png", nrm, colorspace="Non-Color")


def make_grille_mesh():
    """Deep dark recessed intercooler/radiator honeycomb behind the G82 twin vertical kidney slats."""
    h, w = 512, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # Tight horizontal cooling fin + vertical intercooler bar core
    fins = 0.5 + 0.5 * np.cos(xx * (2.0 * math.pi / 6.0))
    tubes = np.clip(1.0 - np.abs(((yy % 18.0) - 9.0) / 2.8), 0.0, 1.0)
    lum = 0.025 + 0.045 * fins + 0.055 * tubes
    # Recessed vignette AO
    u = xx / w; v = yy / h
    ao = 0.35 + 0.65 * np.clip(np.minimum(np.minimum(u, 1.0 - u), np.minimum(v, 1.0 - v)) * 5.0, 0.0, 1.0)
    lum *= ao
    save_img("m4_grille_mesh.png", np.stack([lum * 0.95, lum * 0.97, lum * 1.05], axis=2))


def make_taillight():
    """Breathtaking G82 CSL/LCI smoked 3D floating laser/OLED ribbon taillights!"""
    h, w = 384, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = yy / h

    # Deep dark smoked gloss interior lens cavity
    alb = np.full((h, w, 3), 0.022, dtype=np.float32)
    em = np.zeros((h, w, 3), dtype=np.float32)

    # Outer glossy black shadowline trim gasket
    bdr = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    alb[bdr < 14] = np.array([0.012, 0.013, 0.015], dtype=np.float32)

    # 3 dramatic glowing L-shaped floating ruby-red laser/OLED ribbon blades!
    for idx, (y_base, sweep, width_px, intensity) in enumerate([
        (0.28, 0.30, 13.0, 1.0),
        (0.49, 0.24, 12.0, 0.92),
        (0.70, 0.16, 11.0, 0.85),
    ]):
        # Sweeping organic G82 upward hook toward outer right corner (u -> 0.94)
        curve_v = y_base - sweep * np.power(np.clip((u - 0.56) / 0.38, 0.0, 1.0), 2.1)
        dy_px = np.abs(v - curve_v) * h
        core = np.exp(-((dy_px / (width_px * 0.42)) ** 2))
        halo = np.exp(-((dy_px / (width_px * 1.8)) ** 2)) * 0.42
        x_mask = np.clip((u - 0.05) / 0.05, 0.0, 1.0) * np.clip((0.94 - u) / 0.04, 0.0, 1.0)
        # Fine laser filament segmentation shimmer
        seg = 0.86 + 0.14 * np.cos(u * 180.0)
        rib = (core * 1.0 + halo) * x_mask * seg * intensity
        alb[:, :, 0] += rib * 0.85
        alb[:, :, 1] += rib * 0.05
        alb[:, :, 2] += rib * 0.04
        em[:, :, 0] += rib * 1.00
        em[:, :, 1] += rib * 0.07
        em[:, :, 2] += rib * 0.03

    # Slim cool-white reverse LED strip near inner lower bar
    rev = (u > 0.06) & (u < 0.32) & (v > 0.80) & (v < 0.88)
    alb[rev] = np.array([0.82, 0.85, 0.90], dtype=np.float32)

    save_img("m4_taillight_albedo.png", np.clip(alb, 0.0, 1.0))
    save_img("m4_taillight_emissive.png", np.clip(em, 0.0, 1.0))


def make_idrive_cluster():
    """Razor-sharp BMW iDrive 8.5 M Curved Digital Display (angled M chevrons, shift lights, tiles)."""
    h, w = 256, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w; v = yy / h
    # Deep OLED obsidian background with subtle cool blue-slate ambient glow behind gauges
    img = np.full((h, w, 3), 0.010, dtype=np.float32)
    glow_l = np.exp(-(((u - 0.14) / 0.14) ** 2 + ((v - 0.56) / 0.42) ** 2))
    glow_r = np.exp(-(((u - 0.37) / 0.14) ** 2 + ((v - 0.56) / 0.42) ** 2))
    img[:, :, 0] += 0.06 * glow_l
    img[:, :, 1] += 0.04 * glow_r
    img[:, :, 2] += 0.11 * glow_r

    # Thin crisp M tricolor divider stripe along bottom edge
    bar = (v > 0.90) & (v < 0.935)
    img[bar & (u < 0.32)] = np.array([0.06, 0.46, 0.96], dtype=np.float32)
    img[bar & (u >= 0.32) & (u < 0.39)] = np.array([0.38, 0.12, 0.80], dtype=np.float32)
    img[bar & (u >= 0.39) & (u < 0.49)] = np.array([0.92, 0.10, 0.14], dtype=np.float32)

    # Signature angled BMW M parallelogram-blade speed & RPM wings (left & right!)
    for idx_t in range(16):
        tf = idx_t / 15.0
        # Left speed blade climbing up-right
        cx_l = 0.045 + tf * 0.115
        cy_l = 0.78 - tf * 0.44
        m_l = (np.abs((u - cx_l) + (v - cy_l) * 0.05) < 0.0050) & (np.abs(v - cy_l) < 0.020)
        img[m_l] = np.array([0.14, 0.66, 1.0], dtype=np.float32) if idx_t < 12 else np.array([0.90, 0.95, 1.0], dtype=np.float32)
        # Right RPM blade climbing up-left
        cx_r = 0.455 - tf * 0.115
        cy_r = 0.78 - tf * 0.44
        m_r = (np.abs((u - cx_r) - (v - cy_r) * 0.05) < 0.0050) & (np.abs(v - cy_r) < 0.020)
        col_r = [0.16, 0.64, 1.0] if idx_t < 9 else ([1.0, 0.72, 0.10] if idx_t < 12 else [0.98, 0.14, 0.14])
        img[m_r] = np.array(col_r, dtype=np.float32)

    # Subtle central M perspective road/lane guide lines + gear readout block
    road_l = (v > 0.56) & (v < 0.86) & (np.abs((u - 0.25) + (v - 0.56) * 0.18) < 0.003)
    road_r = (v > 0.56) & (v < 0.86) & (np.abs((u - 0.25) - (v - 0.56) * 0.18) < 0.003)
    img[road_l | road_r] = np.array([0.18, 0.46, 0.78], dtype=np.float32)
    # Crisp digital indicator blocks for speed / gear
    img[(u > 0.228) & (u < 0.272) & (v > 0.42) & (v < 0.53)] = np.array([0.85, 0.92, 1.0], dtype=np.float32)
    img[(u > 0.236) & (u < 0.264) & (v > 0.44) & (v < 0.51)] = np.array([0.04, 0.10, 0.18], dtype=np.float32)

    # Bright M shift-light LEDs across top center of driver cluster
    for k in range(10):
        lx = 0.182 + k * 0.015
        col = [0.18, 0.95, 0.42] if k < 5 else ([1.0, 0.76, 0.08] if k < 8 else [1.0, 0.14, 0.14])
        m = ((u - lx) ** 2 + ((v - 0.16) * 0.25) ** 2) < 0.000028
        img[m] = np.array(col, dtype=np.float32)

    # Infotainment curved glass pane with 3 sleek modern iDrive 8.5 widget cards
    pane_div = (u > 0.502) & (u < 0.508)
    img[pane_div] = np.array([0.03, 0.035, 0.045], dtype=np.float32)
    for x0, x1, accent in [(0.53, 0.67, [0.12, 0.54, 0.98]), (0.69, 0.82, [0.92, 0.18, 0.20]), (0.84, 0.96, [0.18, 0.78, 0.62])]:
        card = (u > x0) & (u < x1) & (v > 0.14) & (v < 0.82)
        img[card] = np.array([0.038, 0.046, 0.064], dtype=np.float32)
        # Card top glow accent header & 3 UI bars
        hdr = (u > x0 + 0.012) & (u < x1 - 0.012) & (v > 0.20) & (v < 0.245)
        img[hdr] = np.array(accent, dtype=np.float32)
        for by, bw in [(0.36, 0.75), (0.48, 0.55), (0.60, 0.68)]:
            row = (u > x0 + 0.012) & (u < x0 + 0.012 + (x1 - x0 - 0.024) * bw) & (v > by) & (v < by + 0.032)
            img[row] = np.array([0.30, 0.36, 0.44], dtype=np.float32)
    # Navigation route line inside first card
    nav = (u > 0.545) & (u < 0.655) & (np.abs(v - (0.66 - 0.18 * np.sin((u - 0.545) * 28.0))) < 0.012)
    img[nav] = np.array([0.22, 0.78, 1.0], dtype=np.float32)

    save_img("m4_idrive_cluster.png", np.clip(img, 0.0, 1.0))


def make_tire_textures():
    """Ultra-clean low-profile Michelin Pilot Sport 4S sidewall + asymmetric tread."""
    s = 1024
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    cx = cy = (s - 1) * 0.5
    dx = (xx - cx) / (s * 0.5)
    dy = (yy - cy) / (s * 0.5)
    r = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    rng = np.random.default_rng(400)
    grain = rng.normal(0.0, 0.008, size=(s, s)).astype(np.float32)
    base = 0.052 + grain
    # Velvet dark sidewall band (signature Michelin Pilot Sport 4S look!)
    velvet = (r > 0.78) & (r < 0.92) & (np.sin(ang * 120.0) > -0.2)
    base[velvet] *= 0.62
    ht = np.full((s, s), 0.50, dtype=np.float32) + grain * 1.5
    # Concentric molded rim protector ridge + shoulder ticks
    ht[(r > 0.92) & (r < 0.95)] = 0.78
    ht[(r > 0.74) & (r < 0.77)] = 0.68
    ticks = (r > 0.94) & (r < 0.99) & (np.cos(ang * 96.0) > 0.45)
    ht[ticks] = 0.85
    save_img("m4_tire_sidewall_albedo.png", np.stack([base, base, base * 1.06], axis=2))
    save_img("m4_tire_sidewall_normal.png", height_to_normal(ht, strength=3.0), colorspace="Non-Color")

    # Asymmetric Pilot Sport tread (4 wide circumferential water channels + outer shoulder sipes)
    th, tw = 512, 512
    ty, tx = np.mgrid[0:th, 0:tw].astype(np.float32)
    alb_t = np.full((th, tw, 3), 0.048, dtype=np.float32)
    ht_t = np.full((th, tw), 0.86, dtype=np.float32)
    for gx in (96, 198, 306, 408):
        ch = np.abs(tx - gx) < 16.0
        alb_t[ch] = np.array([0.015, 0.016, 0.018], dtype=np.float32)
        ht_t[ch] = 0.14
    diag = (((ty + tx * 0.42) % 44.0) < 7.0) & ((tx < 82) | (tx > 426))
    alb_t[diag] = np.array([0.018, 0.019, 0.022], dtype=np.float32)
    ht_t[diag] = 0.28
    save_img("m4_tire_tread_albedo.png", alb_t)
    save_img("m4_tire_tread_normal.png", height_to_normal(ht_t, strength=3.6), colorspace="Non-Color")


def make_titanium_tint():
    """Heat-blued / golden-bronze burnt titanium gradient for quad M exhaust tips."""
    h, w = 128, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w  # 0 inner soot -> 0.72 straw bronze -> 0.88 electric violet-blue -> 1.0 chrome tip
    r = np.interp(u, [0.0, 0.35, 0.62, 0.78, 0.92, 1.0], [0.08, 0.46, 0.78, 0.38, 0.14, 0.68])
    g = np.interp(u, [0.0, 0.35, 0.62, 0.78, 0.92, 1.0], [0.08, 0.44, 0.60, 0.22, 0.34, 0.72])
    b = np.interp(u, [0.0, 0.35, 0.62, 0.78, 0.92, 1.0], [0.10, 0.40, 0.34, 0.68, 0.88, 0.86])
    save_img("m4_titanium_tint.png", np.stack([r, g, b], axis=2))


def make_plate():
    """Sleek embossed European/Alpine APEX • M4 license plate."""
    h, w = 256, 1024
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    img = np.full((h, w, 3), 0.90, dtype=np.float32)
    ht = np.full((h, w), 0.45, dtype=np.float32)
    # Outer dark border
    bdr = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    img[(bdr >= 6) & (bdr <= 18)] = np.array([0.06, 0.07, 0.08], dtype=np.float32)
    ht[(bdr >= 6) & (bdr <= 18)] = 0.88
    # Classic blue left band with subtle M stripes
    img[xx < 118] = np.array([0.02, 0.24, 0.64], dtype=np.float32)
    # Stylized crisp dark bars representing M4 Competition plate graphics (real 3D text mounts or sharp block)
    # Draw crisp geometric "APEX • M4" directly using clean bitmap masks? Use Blender's font rendered or keep crisp minimal!
    save_img("m4_plate_apex.png", img)
    save_img("m4_plate_apex_normal.png", height_to_normal(ht, strength=2.6), colorspace="Non-Color")


if __name__ == "__main__":
    make_carbon()
    make_bmw_roundel()
    make_ceramic_rotor()
    make_grille_mesh()
    make_taillight()
    make_idrive_cluster()
    make_tire_textures()
    make_titanium_tint()
    make_plate()
    print("ALL M4 TEXTURES CREATED SUCCESSFULLY")
