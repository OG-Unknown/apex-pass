#!/usr/bin/env python3
"""Generate crisp, physically-consistent PBR textures and seamless sky panorama for Apex Pass."""
import math
import os
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = "/home/antigravity/apex_pass/assets/textures"
SKY_SRC = "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/41093a16-c738-4bba-be88-29d895ecfffb/sky_golden_alpine_1798567855381.jpg"
os.makedirs(OUT_DIR, exist_ok=True)


def tileable_fbm(size, octaves=6, base_freq=4, seed=42, persistence=0.52):
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 1.0
    total = 0.0
    y = np.linspace(0, 1, size, endpoint=False, dtype=np.float32)
    x = np.linspace(0, 1, size, endpoint=False, dtype=np.float32)
    yy, xx = np.meshgrid(y, x, indexing="ij")
    for o in range(octaves):
        freq = base_freq * (2 ** o)
        if freq >= size:
            break
        grid = rng.random((freq, freq), dtype=np.float32)
        gy = yy * freq
        gx = xx * freq
        iy = np.floor(gy).astype(np.int32)
        ix = np.floor(gx).astype(np.int32)
        fy = gy - iy
        fx = gx - ix
        sy = fy * fy * (3.0 - 2.0 * fy)
        sx = fx * fx * (3.0 - 2.0 * fx)
        iy1 = (iy + 1) % freq
        ix1 = (ix + 1) % freq
        n00 = grid[iy, ix]
        n10 = grid[iy, ix1]
        n01 = grid[iy1, ix]
        n11 = grid[iy1, ix1]
        nx0 = n00 * (1.0 - sx) + n10 * sx
        nx1 = n01 * (1.0 - sx) + n11 * sx
        acc += (nx0 * (1.0 - sy) + nx1 * sy) * amp
        total += amp
        amp *= persistence
    acc /= max(total, 1e-6)
    acc = (acc - acc.min()) / max(acc.max() - acc.min(), 1e-6)
    return acc


def height_to_normal(height, strength=3.0):
    # Periodic central differences (tileable!)
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dx
    ny = dy
    nz = np.ones_like(height)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    rgb = np.stack([(nx / norm) * 0.5 + 0.5, (ny / norm) * 0.5 + 0.5, (nz / norm) * 0.5 + 0.5], axis=-1)
    return np.clip(rgb * 255.0, 0, 255).astype(np.uint8)


def save_rgb(arr, name):
    Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGB").save(os.path.join(OUT_DIR, name))


def save_gray(arr, name):
    Image.fromarray(np.clip(arr * 255.0, 0, 255).astype(np.uint8), mode="L").save(os.path.join(OUT_DIR, name))


def make_sky_panorama():
    """Convert generated alpine golden-hour image to seamless 2:1 equirectangular panorama."""
    if not os.path.exists(SKY_SRC):
        print("Sky source missing, skipping:", SKY_SRC)
        return
    src = Image.open(SKY_SRC).convert("RGB")
    w, h = 2048, 1024
    # Top half (sky + horizon ridge) from generated image
    top = src.resize((w, 560), Image.Resampling.LANCZOS)
    top_np = np.asarray(top, dtype=np.float32)

    # Make left/right edges seamlessly wrap using mirrored cross-blend
    blend_w = 180
    shifted = np.roll(top_np, w // 2, axis=1)
    mask = np.ones((1, w, 1), dtype=np.float32)
    t = np.linspace(0, 1, blend_w, dtype=np.float32)
    smooth = t * t * (3.0 - 2.0 * t)
    # Only blend seam area smoothly around center of shifted image (which is original edge)
    ramp = np.ones((w,), dtype=np.float32)
    # In original top_np, edges are at 0 and w-1. Blend right edge toward left edge via cosine feather.
    edge_blend = np.copy(top_np)
    for i in range(blend_w):
        alpha = 0.5 * (1.0 - math.cos(math.pi * i / blend_w))  # 0 at 0 -> 1 at blend_w
        # Smoothly mix left border with flipped tail
        w_left = 0.5 * (1.0 - alpha)
        c_l = top_np[:, i, :]
        c_r = top_np[:, w - 1 - i, :]
        avg = 0.5 * (c_l + c_r)
        edge_blend[:, i, :] = c_l * (0.5 + 0.5 * alpha) + c_r * w_left
        edge_blend[:, w - 1 - i, :] = c_r * (0.5 + 0.5 * alpha) + c_l * w_left

    # Build full 1024 tall panorama: horizon sits around row 545
    full = np.zeros((h, w, 3), dtype=np.float32)
    full[:560, :, :] = edge_blend
    # Ground hemisphere fades smoothly from misty dark evergreen horizon into cool slate earth
    horizon_row = edge_blend[548:560, :, :].mean(axis=0)
    dark_ground = np.array([22.0, 29.0, 27.0], dtype=np.float32)
    for r in range(560, h):
        f = (r - 560) / float(h - 560)
        f_smooth = min(1.0, f * 2.2)
        f_smooth = f_smooth * f_smooth * (3.0 - 2.0 * f_smooth)
        full[r, :, :] = horizon_row * (1.0 - f_smooth) + dark_ground * f_smooth

    save_rgb(full, "sky_panorama.jpg")
    # Also save as PNG-free jpg quality 95 for crisp reflection
    Image.fromarray(np.clip(full, 0, 255).astype(np.uint8)).save(
        os.path.join(OUT_DIR, "sky_panorama.jpg"), quality=94, optimize=True
    )
    print("Generated sky_panorama.jpg")


def make_asphalt():
    S = 1024
    # Multi-scale stone aggregate
    macro = tileable_fbm(S, octaves=5, base_freq=4, seed=11)
    med = tileable_fbm(S, octaves=4, base_freq=24, seed=23)
    fine = tileable_fbm(S, octaves=3, base_freq=96, seed=37)
    rng = np.random.default_rng(77)
    speck = rng.random((S, S), dtype=np.float32)
    # Sharp stone chips
    stones = np.clip((med * 0.55 + fine * 0.45) + (speck - 0.5) * 0.28, 0, 1)

    # Subtle cracks (using ridge noise)
    cn = tileable_fbm(S, octaves=5, base_freq=6, seed=91)
    cracks = 1.0 - np.abs(cn * 2.0 - 1.0)
    cracks = np.clip((cracks - 0.962) / 0.038, 0, 1) ** 1.6
    # Modulate cracks so they appear in patches rather than everywhere
    crack_mask = np.clip((tileable_fbm(S, octaves=3, base_freq=3, seed=99) - 0.42) * 3.0, 0, 1)
    cracks = cracks * crack_mask

    height = stones * 0.65 + macro * 0.25 - cracks * 0.55
    normal = height_to_normal(height, strength=4.2)

    # Dark wet charcoal asphalt with subtle cool-grey basalt stone chips
    base_val = 26.0 + stones * 36.0 + macro * 14.0 - cracks * 18.0
    r = base_val * 0.96 + (speck > 0.92) * 14.0
    g = base_val * 0.98 + (speck > 0.92) * 13.0
    b = base_val * 1.03 + (speck > 0.92) * 12.0
    # Slight damp warmth in cracks
    r = r * (1.0 - cracks * 0.35) + 12.0 * cracks * 0.35
    g = g * (1.0 - cracks * 0.35) + 12.0 * cracks * 0.35
    b = b * (1.0 - cracks * 0.35) + 13.0 * cracks * 0.35
    albedo = np.stack([r, g, b], axis=-1)

    # Roughness: wet road varies from 0.22 (damp wheel tracks) to 0.78 (dry-ish patches)
    rough = np.clip(0.32 + (1.0 - macro) * 0.35 + (stones - 0.5) * 0.18 + cracks * 0.25, 0.10, 0.92)
    # Puddle mask: smooth depressions
    puddle = np.clip((macro - 0.52) * 3.8, 0, 1)
    puddle = puddle * puddle * (3.0 - 2.0 * puddle)

    save_rgb(albedo, "asphalt_albedo.png")
    save_rgb(normal, "asphalt_normal.png")
    save_gray(rough, "asphalt_rough.png")
    save_gray(puddle, "asphalt_puddle.png")
    print("Generated asphalt PBR maps")


def make_gravel():
    S = 512
    macro = tileable_fbm(S, octaves=4, base_freq=4, seed=101)
    med = tileable_fbm(S, octaves=4, base_freq=28, seed=102)
    rng = np.random.default_rng(103)
    pebbles = rng.random((S, S), dtype=np.float32)
    pebbles_img = Image.fromarray((pebbles * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8))
    peb = np.asarray(pebbles_img, dtype=np.float32) / 255.0

    # Pine needles scattered in gravel shoulder
    needle_canvas = Image.new("L", (S, S), 0)
    nd = ImageDraw.Draw(needle_canvas)
    py_rng = random.Random(104)
    for _ in range(950):
        x0 = py_rng.uniform(0, S)
        y0 = py_rng.uniform(0, S)
        ang = py_rng.uniform(0, math.tau)
        ln = py_rng.uniform(6, 16)
        x1 = x0 + math.cos(ang) * ln
        y1 = y0 + math.sin(ang) * ln
        for ox in (-S, 0, S):
            for oy in (-S, 0, S):
                nd.line([(x0 + ox, y0 + oy), (x1 + ox, y1 + oy)], fill=py_rng.randint(140, 240), width=1)
    needles = np.asarray(needle_canvas, dtype=np.float32) / 255.0

    height = peb * 0.55 + med * 0.35 + needles * 0.18
    normal = height_to_normal(height, strength=5.0)
    base = 28.0 + peb * 52.0 + macro * 18.0
    r = base * 1.04 * (1.0 - needles * 0.65) + 86.0 * needles * 0.65
    g = base * 0.96 * (1.0 - needles * 0.65) + 54.0 * needles * 0.65
    b = base * 0.90 * (1.0 - needles * 0.65) + 28.0 * needles * 0.65
    save_rgb(np.stack([r, g, b], axis=-1), "gravel_albedo.png")
    save_rgb(normal, "gravel_normal.png")
    print("Generated gravel PBR maps")


def make_rock_and_moss():
    S = 512
    macro = tileable_fbm(S, octaves=5, base_freq=4, seed=201)
    strata = tileable_fbm(S, octaves=4, base_freq=6, seed=202)
    yy = np.linspace(0, 1, S, endpoint=False, dtype=np.float32)[:, None]
    layers = 0.5 + 0.5 * np.sin((yy * 10.0 + strata * 1.4) * math.tau)
    fine = tileable_fbm(S, octaves=3, base_freq=32, seed=203)
    rock_h = macro * 0.50 + layers * 0.28 + fine * 0.22
    # Deep volcanic basalt crevices
    crev = np.clip((1.0 - np.abs(macro * 2.0 - 1.0) - 0.86) * 7.0, 0, 1)
    rock_h -= crev * 0.35
    rock_n = height_to_normal(rock_h, strength=6.5)

    bv = 38.0 + rock_h * 58.0 - crev * 20.0
    moss_patch = np.clip((tileable_fbm(S, octaves=4, base_freq=5, seed=204) - 0.56) * 4.5, 0, 1)
    r = bv * 0.92 * (1.0 - moss_patch * 0.65) + 56.0 * moss_patch * 0.65
    g = bv * 0.94 * (1.0 - moss_patch * 0.65) + 74.0 * moss_patch * 0.65
    b = bv * 0.98 * (1.0 - moss_patch * 0.65) + 32.0 * moss_patch * 0.65
    save_rgb(np.stack([r, g, b], axis=-1), "moss_rock_albedo.png")
    save_rgb(rock_n, "moss_rock_normal.png")

    # Forest floor moss/loam
    m1 = tileable_fbm(S, octaves=5, base_freq=6, seed=301)
    m2 = tileable_fbm(S, octaves=4, base_freq=24, seed=302)
    m_h = m1 * 0.6 + m2 * 0.4
    save_rgb(height_to_normal(m_h, strength=4.5), "moss_normal.png")
    mr = 38.0 + m1 * 34.0 + (1.0 - m2) * 14.0
    mg = 56.0 + m1 * 52.0 + m2 * 16.0
    mb = 22.0 + m1 * 18.0
    save_rgb(np.stack([mr, mg, mb], axis=-1), "moss_albedo.png")
    print("Generated rock & moss PBR maps")


def make_bark():
    S = 512
    # Vertical stretched bark furrows
    n_wide = tileable_fbm(S, octaves=5, base_freq=8, seed=401)
    yy, xx = np.meshgrid(
        np.linspace(0, 1, S, endpoint=False),
        np.linspace(0, 1, S, endpoint=False),
        indexing="ij",
    )
    furrow = 0.5 + 0.5 * np.sin((xx * 18.0 + n_wide * 1.15) * math.tau)
    fine = tileable_fbm(S, octaves=4, base_freq=32, seed=402)
    h = furrow * 0.65 + n_wide * 0.20 + fine * 0.15
    save_rgb(height_to_normal(h, strength=7.0), "bark_normal.png")
    r = 34.0 + h * 54.0
    g = 24.0 + h * 36.0
    b = 18.0 + h * 26.0
    save_rgb(np.stack([r, g, b], axis=-1), "bark_albedo.png")
    print("Generated bark PBR maps")


def make_pine_branch_rgba():
    """High-res lush, dense alpha-cutout Douglas fir bough spray."""
    W, H = 512, 512
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(505)

    def draw_twig(x0, y0, angle, length, thickness, depth):
        steps = 22
        pts = [(x0, y0)]
        cx, cy = x0, y0
        cur_ang = angle
        for s in range(1, steps + 1):
            t = s / steps
            cur_ang += rng.uniform(-0.035, 0.035)
            step_len = length / steps
            nx = cx + math.cos(cur_ang) * step_len
            ny = cy + math.sin(cur_ang) * step_len
            pts.append((nx, ny))
            # Soft dark evergreen inner mass behind needles so bough reads full & rich
            if depth <= 1:
                pad = (38 - t * 18) * (1.2 if depth == 0 else 0.9)
                draw.ellipse([nx - pad, ny - pad * 0.72, nx + pad, ny + pad * 0.72],
                             fill=(18 + int(t * 14), 34 + int(t * 20), 16 + int(t * 8), 255))
            # Ultra-dense layered needle fans
            needle_count = int(32 * (1.0 - t * 0.30)) if depth == 0 else int(24 * (1.0 - t * 0.25))
            for _ in range(needle_count):
                side = -1 if rng.random() < 0.5 else 1
                n_ang = cur_ang + side * rng.uniform(0.32, 1.38)
                n_len = rng.uniform(26, 56) * (1.0 - t * 0.28) * (0.9 if depth > 0 else 1.0)
                bx = cx + (nx - cx) * rng.random()
                by = cy + (ny - cy) * rng.random()
                ex = bx + math.cos(n_ang) * n_len
                ey = by + math.sin(n_ang) * n_len
                sun = 0.28 + 0.72 * t + rng.uniform(-0.14, 0.16)
                r = int(np.clip(16 + sun * 38 + rng.uniform(-5, 7), 8, 86))
                g = int(np.clip(32 + sun * 64 + rng.uniform(-6, 10), 14, 126))
                b = int(np.clip(14 + sun * 22 + rng.uniform(-4, 6), 6, 56))
                draw.line([(bx, by), (ex, ey)], fill=(r, g, b, 255), width=rng.choice([3, 3, 4]))
            # Dense lateral sub-shoots
            if depth == 0 and 0.08 < t < 0.92:
                for side in (-1, 1):
                    sub_ang = cur_ang + side * rng.uniform(0.55, 0.96)
                    sub_len = length * (0.56 - 0.36 * t) * rng.uniform(0.88, 1.15)
                    draw_twig(nx, ny, sub_ang, sub_len, max(1, int(thickness * 0.55)), depth + 1)
            cx, cy = nx, ny

        for i in range(len(pts) - 1):
            w_t = max(1, int(thickness * (1.0 - i / len(pts) * 0.7)))
            draw.line([pts[i], pts[i + 1]], fill=(44, 30, 18, 255), width=w_t)

    draw_twig(W * 0.5, H * 0.96, -math.pi * 0.5, H * 0.88, 9, 0)
    draw_twig(W * 0.5, H * 0.86, -math.pi * 0.5 - 0.78, H * 0.48, 6, 1)
    draw_twig(W * 0.5, H * 0.86, -math.pi * 0.5 + 0.78, H * 0.48, 6, 1)
    draw_twig(W * 0.5, H * 0.68, -math.pi * 0.5 - 0.92, H * 0.44, 5, 1)
    draw_twig(W * 0.5, H * 0.68, -math.pi * 0.5 + 0.92, H * 0.44, 5, 1)
    img.save(os.path.join(OUT_DIR, "pine_branch.png"))
    print("Generated pine_branch.png (lush v2)")


def make_fern_rgba():
    """High-res alpha-cutout Pacific Northwest sword fern frond."""
    W, H = 256, 512
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(601)

    cx = W * 0.5
    pts = []
    for i in range(44):
        t = i / 43.0
        y = H * 0.96 - t * H * 0.90
        x = cx + math.sin(t * 2.1) * 5.0
        pts.append((x, y))
        if t > 0.08:
            # Envelope widest near lower-middle, tapering cleanly to tip
            env = math.sin(min(1.0, (t - 0.05) / 0.95) * math.pi) ** 0.72
            pinna_len = (W * 0.43) * env * rng.uniform(0.92, 1.05)
            pw = max(4, int(11 * (0.5 + 0.5 * env)))
            for side in (-1, 1):
                ang = -math.pi * 0.5 + side * (1.28 - 0.28 * t)
                ex = x + math.cos(ang) * pinna_len
                ey = y + math.sin(ang) * pinna_len
                mx = x + math.cos(ang) * pinna_len * 0.45
                my = y + math.sin(ang) * pinna_len * 0.45
                nx = -math.sin(ang) * pw * 0.5
                ny = math.cos(ang) * pw * 0.5
                poly = [
                    (x, y),
                    (mx + nx * 0.9, my + ny * 0.9),
                    (ex, ey),
                    (mx - nx * 0.7, my - ny * 0.7),
                ]
                sun = 0.35 + 0.65 * t + rng.uniform(-0.08, 0.08)
                r = int(np.clip(32 + sun * 50, 18, 115))
                g = int(np.clip(58 + sun * 82, 34, 168))
                b = int(np.clip(20 + sun * 24, 12, 65))
                draw.polygon(poly, fill=(r, g, b, 255))
                draw.line([(x, y), (ex, ey)], fill=(min(255, r + 18), min(255, g + 22), min(255, b + 8), 255), width=1)
    for i in range(len(pts) - 1):
        draw.line([pts[i], pts[i + 1]], fill=(54, 72, 30, 255), width=max(1, int(4 * (1 - i / len(pts)))))
    img.save(os.path.join(OUT_DIR, "fern_frond.png"))
    print("Generated fern_frond.png")


def make_grass_rgba():
    """High-res alpha-cutout damp mountain grass tuft with a few tiny lupine wildflowers."""
    W, H = 256, 256
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    rng = random.Random(701)
    for _ in range(58):
        bx = rng.uniform(W * 0.12, W * 0.88)
        by = H * 0.98
        h = rng.uniform(H * 0.38, H * 0.86)
        lean = rng.uniform(-42, 42)
        bw = rng.uniform(3.5, 7.0)
        pts = [
            (bx - bw * 0.5, by),
            (bx + lean * 0.45 - bw * 0.25, by - h * 0.55),
            (bx + lean, by - h),
            (bx + lean * 0.45 + bw * 0.25, by - h * 0.55),
            (bx + bw * 0.5, by),
        ]
        t = rng.uniform(0.25, 1.0)
        r = int(34 + t * 56)
        g = int(52 + t * 78)
        b = int(18 + t * 24)
        draw.polygon(pts, fill=(r, g, b, 255))
    # Tiny wild mountain lupines / white blossoms
    for _ in range(4):
        fx = rng.uniform(W * 0.22, W * 0.78)
        fy = rng.uniform(H * 0.22, H * 0.52)
        draw.line([(fx + rng.uniform(-8, 8), H * 0.98), (fx, fy)], fill=(48, 72, 30, 255), width=2)
        col = rng.choice([(138, 128, 212, 255), (235, 232, 218, 255), (218, 188, 92, 255)])
        for k in range(5):
            oy = k * 5.0
            rad = 4.5 - k * 0.45
            draw.ellipse([fx - rad, fy + oy - rad, fx + rad, fy + oy + rad], fill=col)
    img.save(os.path.join(OUT_DIR, "grass_blade.png"))
    print("Generated grass_blade.png")


def make_carbon_and_tire():
    S = 256
    yy, xx = np.meshgrid(np.arange(S), np.arange(S), indexing="ij")
    cell = 8
    cy = (yy // cell) % 4
    cx = (xx // cell) % 4
    # 2x2 twill weave
    warp = ((cx + cy) % 4) < 2
    fy = (yy % cell) / float(cell) - 0.5
    fx = (xx % cell) / float(cell) - 0.5
    h = np.where(warp, 0.5 - fy * fy * 1.8, 0.5 - fx * fx * 1.8)
    albedo_val = np.where(warp, 34.0 + h * 18.0, 22.0 + h * 16.0)
    save_rgb(np.stack([albedo_val, albedo_val * 1.02, albedo_val * 1.06], axis=-1), "carbon_albedo.png")
    save_rgb(height_to_normal(h, strength=4.0), "carbon_normal.png")

    # Tire tread normal (sport rain grooves)
    ty, tx = np.meshgrid(np.linspace(0, 1, 256), np.linspace(0, 1, 256), indexing="ij")
    grooves = (
        (np.abs(tx - 0.25) < 0.032)
        | (np.abs(tx - 0.50) < 0.025)
        | (np.abs(tx - 0.75) < 0.032)
    ).astype(np.float32)
    diag = (np.sin((ty * 18.0 + np.abs(tx - 0.5) * 4.0) * math.tau) > 0.72).astype(np.float32)
    th = 1.0 - np.clip(grooves * 0.9 + diag * 0.55, 0, 1)
    save_rgb(height_to_normal(th, strength=5.0), "tire_tread_normal.png")
    print("Generated carbon & tire maps")


if __name__ == "__main__":
    make_sky_panorama()
    make_asphalt()
    make_gravel()
    make_rock_and_moss()
    make_bark()
    make_pine_branch_rgba()
    make_fern_rgba()
    make_grass_rgba()
    make_carbon_and_tire()
    print("ALL TEXTURES GENERATED SUCCESSFULLY")
