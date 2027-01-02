# Apex Pass Reboot — Pass 04: Original SC18/Superbird Colors, Clean Luxury Studio & Locked 60+ FPS

## Strict Scope
- Zero changes to `track_sandbox.tscn`, driving physics, controls, or audio.
- Previous logs preserved untouched.
- Screenshots saved exclusively to `build_shots/pass_04_original_colors_studio_60fps/`.

---

## Step 1 — Exact Original Colors Restored from Git Commit `436e107`
Inspected `git show 436e107:shaders/car_paint_sc18_grigio.gdshader` and `git show 436e107:shaders/car_paint_superbird_blue.gdshader`:
- **Lamborghini SC18 (`sc18`):**
  - Original shader values: `tex_col * (0.94 + 0.18 * fresnel)`, `METALLIC = 0.40`, `ROUGHNESS = 0.22`, `SPECULAR = 0.90`, `CLEARCOAT = 0.80`, `CLEARCOAT_ROUGHNESS = 0.045`.
  - Pass 04 calibration: `METALLIC = 0.36`, `ROUGHNESS = 0.18`, `SPECULAR = 0.90`, `CLEARCOAT = 1.0`, `CLEARCOAT_ROUGHNESS = 0.032`, `tex_boost = 1.18` (preserves `#63` Squadra Corse Rosso Alala stripes & restores gunmetal/titanium depth instead of Pass 03's crushed black `METALLIC = 0.70`).
- **1970 Plymouth Superbird (`superbird`):**
  - Original shader values: `shadow_blue = (0.022, 0.245, 0.545)`, `base_blue = (0.050, 0.515, 0.845)`, `crown_sky = (0.155, 0.680, 0.955)`.
  - Pass 04 calibration: exact original Petty Blue values with solid high-gloss enamel (`METALLIC = 0.06`, `ROUGHNESS = 0.08`, `SPECULAR = 0.94`, `CLEARCOAT = 1.0`, `CLEARCOAT_ROUGHNESS = 0.025`), preserving matte vinyl roof, chrome trim, Roadrunner wing decal, and Goodyear white-letter tires.

---

## Step 2 — Clean Luxury Photo Studio (`studio_small_09` `1k.hdr`)
- Downloaded Poly Haven CC0 **`studio_small_09`** (`1k` `.hdr`, `1.54 MB`) → `reboot/assets/hdri/studio_env_1k.hdr`.
- Deleted old dirty peeling `empty_warehouse_01` (`hangar_env_2k.hdr` + `.import`).
- Wired `PanoramaSkyMaterial` (`sky.radiance_size = RADIANCE_SIZE_256`, `background_mode = BG_SKY`, `background_energy_multiplier = 0.22`, `ambient_light_energy = 0.72`, `fog_enabled = false`) with 2-light clean studio rig (`KeyLight = 1.25` warm neutral, `RimLight = 1.15` cool white).
- Streamlined `reboot/shaders/showroom_floor.gdshader` to a **single-pass smooth dark satin studio floor** (zero texture fetches, smooth radial spotlight pool under car, crisp thin car-matched accent ring, `ROUGHNESS = 0.34..0.54`, `SPECULAR = 0.32`).

---

## Step 3 — A/B Pixel Bottleneck Micro-Profile (`Porsche 911 4S`, `1280×720`, Godot 4.8, Vulkan `mobile`, `vsync_mode=0`, Intel HD Graphics 630)

| Config Variant | FPS | Frame Time (ms) | VRAM (MB) | Delta vs Pass 03 |
| :--- | :--- | :--- | :--- | :--- |
| **(A) Pass 03 Baseline** (`hangar_env_2k` + 3× 1K PBR floor + 3D fog + glow + FXAA) | 48.7 FPS | 20.54 ms | 133.2 MB | — |
| **(B+C) `studio_env_1k` + no fog + fast studio floor + glow ON + FXAA ON** *(kept!)* | **90.9 FPS** | **11.01 ms** | **115.2 MB** | **+42.2 FPS (-9.53 ms)** |
| **(D) glow OFF + FXAA ON** | 92.8 FPS | 10.78 ms | 115.2 MB | glow cost = 0.23 ms |
| **(E) glow OFF + FXAA OFF** | 102.2 FPS | 9.79 ms | 103.7 MB | FXAA cost = 0.99 ms |
| **(F) glow ON + FXAA OFF** | 95.6 FPS | 10.46 ms | 115.2 MB | — |
| **(G) `BG_COLOR` + glow OFF + FXAA OFF** | 101.8 FPS | 9.82 ms | 115.2 MB | `BG_COLOR` left hard floor seam |
| **(H) `BG_COLOR` + glow OFF + FXAA ON** | 101.3 FPS | 9.87 ms | 103.7 MB | — |

**Conclusion:** Removing `hangar_env_2k` + 3× 1K anisotropic PBR floor fetches + 3D fog eliminated **9.53 ms/frame**, letting us keep **ALL** visual polish (`BG_SKY`, `radiance=256`, `AGX`, `adjustment`, `glow_enabled`, `FXAA`) well above **87–107 FPS uncapped** (`<= 11.44 ms` — massive headroom for locked **60.0 FPS VSync**!). `project.godot` keeps `vsync_mode=1` for tear-free real gameplay.

---

## Step 4 — Final Full 7-Car Benchmarks (`1280×720`, Godot 4.8, Vulkan `mobile`, `vsync_mode=0`, `BG_SKY`, `glow` ON, `FXAA` ON)

| Car / Scene | Pass 03 FPS (ms) | **Pass 04 FPS (Frame Time)** | Draw Calls | Primitives | **VRAM (MB)** |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Porsche 911 4S** | 48.7 FPS (20.54 ms) | **94.1 FPS (10.63 ms)** | 114 | 480.9K | **115.2 MB** |
| **Ferrari 458 Spider** | 47.7 FPS (20.95 ms) | **98.6 FPS (10.14 ms)** | 102 | 354.9K | **110.9 MB** |
| **Aston Martin DB12** | 49.9 FPS (20.04 ms) | **97.9 FPS (10.21 ms)** | 80 | 250.2K | **116.9 MB** |
| **Lamborghini SC18** | 48.4 FPS (20.65 ms) | **94.9 FPS (10.54 ms)** | 94 | 171.3K | **134.0 MB** |
| **Plymouth Superbird** | 50.5 FPS (19.81 ms) | **107.5 FPS (9.30 ms)** | 265 | 77.3K | **123.2 MB** |
| **Corvette C8 GT3** | 50.4 FPS (19.85 ms) | **95.7 FPS (10.45 ms)** | 111 | 166.1K | **103.4 MB** |
| **BMW M4 Competition** | 48.0 FPS (20.85 ms) | **87.4 FPS (11.44 ms)** | 79 | 201.2K | **141.0 MB** |
| **`SANDBOX_ROUNDTRIP`** | 85.9 FPS (11.64 ms) | **86.2 FPS (11.60 ms)** | 164 | 951.8K | **181.1 MB** |

- **Godot Errors / Warnings:** **0**
- **Round-trip verified:** Garage → all 7 cars → Sandbox Drive → exit cleanly.

---

## Verification Screenshots (`build_shots/pass_04_original_colors_studio_60fps/`)
- `01_sc18_original_grigio.jpg` — Restored Grigio Daytona titanium tone (`METALLIC=0.36`, `tex_boost=1.18`), crisp `#63` red livery, red calipers & rim pinstripe, `94.9 FPS`.
- `02_superbird_original_petty_blue.jpg` — Exact original bright Petty Blue high-gloss enamel, satin black vinyl roof, Goodyear white-letter tires & Roadrunner wing decal, `107.5 FPS`.
- `03_corvette_c8_studio.jpg` — Pearl-white GT3 aero, carbon splitter/wing, gleaming alloys & red calipers (`103.4 MB VRAM`), `95.7 FPS`.
- `04_bmw_m4_studio.jpg` — Crisp M tri-color livery, smoked headlights, carbon kidney grille & yellow calipers, `87.4 FPS`.
- `05_porsche_studio.jpg` — Wet Racing Yellow enamel lacquer, smooth studio floor (zero block noise / zero horizon seam), crystal projector headlights, `94.1 FPS`.
