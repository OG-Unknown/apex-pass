"""Generate photorealistic fluted clear/amber 1970 Superbird front parking/turn lamp textures."""
import os
import math
import numpy as np
import bpy

OUT_DIR = r"D:\apex-pass-main\apex-pass-main\assets\textures_superbird"
os.makedirs(OUT_DIR, exist_ok=True)


def save_rgba(path, arr_rgb):
    h, w, _ = arr_rgb.shape
    a = np.ones((h, w, 1), dtype=np.float32)
    rgba = np.flipud(np.concatenate([np.clip(arr_rgb, 0.0, 1.0), a], axis=2)).astype(np.float32)
    img = bpy.data.images.new(os.path.basename(path), width=w, height=h, alpha=False)
    img.colorspace_settings.name = "sRGB"
    img.pixels.foreach_set(rgba.ravel())
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print(f"SAVED {path} ({w}x{h})")


def make_turn_lamp():
    h, w = 256, 512
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    u = xx / w
    v = yy / h

    # Crisp glass vertical/horizontal prism flutes
    fv = 0.5 + 0.5 * np.cos(xx * (2.0 * math.pi / 12.0))
    fh = 0.5 + 0.5 * np.cos(yy * (2.0 * math.pi / 18.0))
    flute = 0.50 + 0.34 * fv + 0.16 * fh

    # Recessed dark chrome inner reflector perimeter + bright amber bulb core
    dx = (u - 0.48) / 0.34
    dy = (v - 0.50) / 0.38
    dist = np.sqrt(dx * dx + dy * dy)
    bulb = np.exp(-dist * dist * 2.2)
    edge_ao = np.clip(np.minimum(np.minimum(u, 1.0 - u) * 9.0, np.minimum(v, 1.0 - v) * 7.0), 0.18, 1.0)

    # Outer frosted silver-amber fluted glass with subtle warm bulb tint
    r = (0.34 + 0.56 * bulb) * flute * edge_ao
    g = (0.28 + 0.36 * bulb) * flute * edge_ao
    b = (0.22 + 0.12 * bulb) * flute * edge_ao
    alb = np.stack([r, g, b], axis=2)

    # Subtle outer chrome bezel gasket
    bdr = np.minimum(np.minimum(xx, w - 1 - xx), np.minimum(yy, h - 1 - yy))
    alb[bdr < 14] = np.array([0.08, 0.085, 0.095], dtype=np.float32)
    alb[(bdr >= 4) & (bdr < 10)] = np.array([0.74, 0.77, 0.82], dtype=np.float32)

    em_r = np.clip((0.18 + 0.78 * bulb) * (0.45 + 0.55 * fv) * edge_ao, 0.0, 1.0)
    em_g = np.clip((0.10 + 0.52 * bulb) * (0.45 + 0.55 * fv) * edge_ao, 0.0, 1.0)
    em_b = np.clip((0.03 + 0.18 * bulb) * (0.45 + 0.55 * fv) * edge_ao, 0.0, 1.0)
    em = np.stack([em_r, em_g, em_b], axis=2)
    em[bdr < 14] = 0.0

    save_rgba(os.path.join(OUT_DIR, "superbird_turnlamp_albedo.png"), alb)
    save_rgba(os.path.join(OUT_DIR, "superbird_turnlamp_emissive.png"), em)


if __name__ == "__main__":
    make_turn_lamp()
