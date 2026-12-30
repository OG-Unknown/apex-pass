#!/usr/bin/env python3
"""Download curated CC0 photogrammetry models, PBR textures, and HDRIs from Poly Haven + car GLBs."""
import json
import os
import urllib.request

BASE = "/home/antigravity/apex_pass/assets/cc0"
HEADERS = {"User-Agent": "Mozilla/5.0 (ApexPassBuilder/1.0)"}


def fetch_json(url):
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=20) as r:
        return json.loads(r.read().decode("utf-8"))


def download_file(url, dest):
    if os.path.exists(dest) and os.path.getsize(dest) > 100:
        return os.path.getsize(dest)
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=60) as r:
        data = r.read()
    with open(dest, "wb") as f:
        f.write(data)
    return len(data)


def download_ph_hdri(name, res="2k"):
    info = fetch_json(f"https://api.polyhaven.com/files/{name}")
    url = info["hdri"][res]["hdr"]["url"]
    dest = os.path.join(BASE, "hdri", f"{name}_{res}.hdr")
    sz = download_file(url, dest)
    print(f"[HDRI] {name}_{res}.hdr -> {sz/1e6:.2f} MB")


def download_ph_texture(name, res="1k"):
    info = fetch_json(f"https://api.polyhaven.com/files/{name}")
    out = os.path.join(BASE, "textures", name)
    os.makedirs(out, exist_ok=True)
    for ch in ("Diffuse", "nor_gl", "Rough", "AO"):
        if ch in info and res in info[ch]:
            fmt = "jpg" if "jpg" in info[ch][res] else ("png" if "png" in info[ch][res] else None)
            if fmt:
                url = info[ch][res][fmt]["url"]
                dest = os.path.join(out, f"{ch.lower()}.{fmt}")
                sz = download_file(url, dest)
                print(f"[TEX] {name}/{ch.lower()}.{fmt} -> {sz/1024:.0f} KB")


def download_ph_model(name, res="1k"):
    info = fetch_json(f"https://api.polyhaven.com/files/{name}")
    gnode = info["gltf"][res]["gltf"]
    out = os.path.join(BASE, "models", name)
    os.makedirs(out, exist_ok=True)
    main_dest = os.path.join(out, os.path.basename(gnode["url"]))
    sz = download_file(gnode["url"], main_dest)
    total = sz
    for rel_path, meta in gnode.get("include", {}).items():
        d = os.path.join(out, rel_path)
        total += download_file(meta["url"], d)
    print(f"[MODEL] {name} ({res}) -> {total/1e6:.2f} MB ({len(gnode.get('include', {}))+1} files)")


def main():
    # 1. Real unclipped HDRIs
    for h in ("misty_pines", "cloudy_cliffside_road", "evening_road_01"):
        try:
            download_ph_hdri(h, "2k")
        except Exception as e:
            print(f"[HDRI ERR] {h}: {e}")

    # 2. Real scanned PBR textures (1K = crisp + tiny RAM footprint!)
    for t in ("asphalt_02", "asphalt_track", "forest_floor", "cliff_side", "aerial_grass_rock", "bicolour_gravel", "dark_rock"):
        try:
            download_ph_texture(t, "1k")
        except Exception as e:
            print(f"[TEX ERR] {t}: {e}")

    # 3. Real photogrammetry nature 3D models
    for m in ("fir_tree_01", "pine_tree_01", "fir_sapling_medium", "fern_02", "grass_medium_01", "rock_moss_set_01", "rock_moss_set_02", "rock_face_01", "shrub_02"):
        try:
            download_ph_model(m, "1k")
        except Exception as e:
            print(f"[MODEL ERR] {m}: {e}")

    # 4. Candidate high-poly artist-made cars
    cars = [
        ("CarConcept.glb", "https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Assets/main/Models/CarConcept/glTF-Binary/CarConcept.glb"),
        ("ferrari.glb", "https://raw.githubusercontent.com/mrdoob/three.js/dev/examples/models/gltf/ferrari.glb"),
    ]
    for fname, url in cars:
        try:
            dest = os.path.join(BASE, "cars", fname)
            sz = download_file(url, dest)
            print(f"[CAR] {fname} -> {sz/1e6:.2f} MB")
        except Exception as e:
            print(f"[CAR ERR] {fname}: {e}")


if __name__ == "__main__":
    main()
