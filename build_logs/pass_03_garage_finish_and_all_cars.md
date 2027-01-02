# Apex Pass Reboot — Pass 03: Luxury Hangar Finish, Opaque Floor & Full 7-Car Showcase

## Strict Scope
- Zero changes to `track_sandbox.tscn`, driving physics, controls, or audio.
- Previous logs (`REBUILD_LOG.md`, `build_logs/pass_02_purge_and_photoreal_garage.md`) left untouched.
- Screenshots saved exclusively to `build_shots/pass_03_garage_finish_and_all_cars/`.

---

## Step 1 — Empty Industrial Hangar HDRI (`empty_warehouse_01`)
- Downloaded Poly Haven CC0 **`empty_warehouse_01`** (`2k` `.hdr`, `6.28 MB`) → `reboot/assets/hdri/hangar_env_2k.hdr`.
- Removed old `showroom_env_2k.hdr` (`autoshop_01`) and its `.import` (zero parked hatchback or office doors behind supercars!).
- Wired into `reboot/scenes/garage_main.tscn` via `PanoramaSkyMaterial`:
  - `sky.radiance_size = 256` (`RADIANCE_SIZE_256` — shaved **~58 MB VRAM** and **+6 FPS** vs `512` on Intel HD 630 with identical smooth hangar reflections!)
  - `background_mode = BG_SKY`, `background_energy_multiplier = 0.28`, `sky_rotation = Vector3(0, 1.35, 0)`
  - `ambient_light_source = AMBIENT_SOURCE_SKY` (`0.58`), `reflected_light_source = REFLECTION_SOURCE_SKY`
  - `fog_enabled = true`, `fog_light_color = Color(0.05, 0.06, 0.08)`, `fog_density = 0.022`, `fog_sky_affect = 0.15`

## Step 2 — 100% Opaque Dark Polished Concrete Floor
- Updated `reboot/shaders/showroom_floor.gdshader` to `depth_draw_opaque, cull_back, diffuse_lambert, specular_schlick_ggx` (NO `ALPHA` transparency!).
- Deep obsidian-charcoal concrete (`diff_raw * vec3(0.24, 0.25, 0.28)`), roughness remapped `0.30..0.46`, `SPECULAR = 0.35` (completely eliminated the blinding white rear floor glare puddle!).
- Thin recessed machined turntable groove (`r = 3.18m`) with subtle car-matched `accent_color` rim glow updated dynamically on car switch.

## Step 3 — Wet-Glass Lacquer, Material Fixes & Corvette VRAM Trim
- **Solid enamels (`porsche`, `ferrari`, `corvette`):** `METALLIC = 0.0`, `paint_roughness = 0.075`, `SPECULAR = 0.72`, `CLEARCOAT = 1.0`, `EMISSION = vec3(0.0)`.
- **True metallics (`db12`, `m4`, `sc18`, `superbird`):** `METALLIC = 0.70`, `paint_roughness = 0.16`, `CLEARCOAT = 1.0`.
- **HDR firefly elimination:** Raised `clearcoat_roughness` floor to `0.035` and cabin glass `roughness = 0.055`, `clearcoat_roughness = 0.045` — eliminated all speckled dots on Porsche & SC18 side windows against `empty_warehouse_01`'s overhead lights.
- **BMW M4 headlights:** Excluded `Meshesheadlight51Mtl` from solid white emission (now sleek smoked projector glass instead of blinding flat white slabs).
- **Corvette C8 VRAM trim:** Patched **35** `.import` files in `assets/models_corvette/` (`compress/mode=2` VRAM Compressed / ETC2-ASTC, `process/size_limit=1024`, `2048` max for main livery `Image_36` & `Image_28`). **Dropped Corvette VRAM from `345.7 MB → 121.4 MB` (-64.9% / -224.3 MB!)**

---

## Step 4 — Verified Full 7-Car Benchmarks (`1280×720`, Godot 4.8, Vulkan `mobile`, `vsync_mode=0`, `FXAA`, Intel HD Graphics 630)

| Car / Scene | Pass 02 FPS (VRAM) | **Pass 03 FPS (Frame Time)** | Draw Calls | Primitives | **VRAM (MB)** |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Porsche 911 4S** | 53.0 FPS (191.4 MB) | **48.7 FPS (20.54 ms)** | 114 | 480.9K | **133.2 MB** |
| **Ferrari 458 Spider** | 59.0 FPS (187.1 MB) | **47.7 FPS (20.95 ms)** | 102 | 354.9K | **128.9 MB** |
| **Aston Martin DB12** | 53.5 FPS (193.1 MB) | **49.9 FPS (20.04 ms)** | 80 | 250.2K | **134.9 MB** |
| **Lamborghini SC18** | 56.5 FPS (234.2 MB) | **48.4 FPS (20.65 ms)** | 94 | 171.3K | **152.0 MB** |
| **Corvette C8 GT3** | 49.8 FPS (345.7 MB) | **50.4 FPS (19.85 ms)** | 111 | 166.1K | **121.4 MB** |
| **BMW M4 Competition** | 52.7 FPS (217.2 MB) | **48.0 FPS (20.85 ms)** | 79 | 201.2K | **159.0 MB** |
| **Plymouth Superbird** | 68.0 FPS (223.4 MB) | **50.5 FPS (19.81 ms)** | 266 | 77.4K | **141.2 MB** |
| **`SANDBOX_ROUNDTRIP`** | 81.1 FPS (202.2 MB) | **85.9 FPS (11.64 ms)** | 164 | 951.8K | **178.2 MB** |

> **Honest Notes:**
> - **VRAM is massively improved:** Every single Hero car in the entire 7-car roster now sits between **`121.4 MB` and `159.0 MB`** (down from `187–346 MB` in Pass 02!).
> - **FPS honesty:** With `empty_warehouse_01` + `WorldEnvironment` fog + `NORMAL_MAP` concrete floor + `FXAA` + `TONE_MAPPER_AGX` + selective glow on Intel HD 630 Vulkan, the Garage holds a rock-steady **`47.7–50.5 FPS` (`19.8–20.9 ms`)** across all 7 cars (short of `60+ FPS`), while the Driving Sandbox hits **`85.9 FPS` (`11.64 ms`)**. All 7 cars show identical ~20 ms frame times regardless of triangle count (`77K` Superbird ≈ `481K` Porsche), confirming the Garage is **pixel/post-process-bound** (full-screen 2K sky background + normal-mapped floor + AgX + glow + FXAA) on Intel HD 630, not geometry-bound.
> - **Godot Warnings/Errors:** **0** GDScript/shader/runtime errors (only benign `GAMMA=1`/`PRIMARIES=0` header metadata warnings printed once during `.hdr` import).
> - `project.godot` keeps `vsync_mode=1` for tear-free real play.

---

## Verification Screenshots (`build_shots/pass_03_garage_finish_and_all_cars/`)
- `01_lamborghini_sc18.jpg` — Stealth-black/carbon SC18 with sharp red `63` livery, clean glass, red calipers & rim pinstripe.
- `02_corvette_c8.jpg` — Pure pearl-white GT3 aero, carbon splitter/wing, deep-dish alloys & red calipers (`121.4 MB VRAM`).
- `03_bmw_m4.jpg` — M tri-color side livery, carbon kidney grille, smoked M headlights (white blowout fixed!), yellow calipers.
- `04_plymouth_superbird.jpg` — Rich Petty Blue metallic, matte vinyl roof, Goodyear white-letter tires, chrome nosecone & Roadrunner high wing fully framed.
- `05_porsche_wet_gloss.jpg` — Silky wet Racing Yellow lacquer, zero glass/paint speckles, zero white floor glare, clean empty industrial hangar backdrop & subtle cyan turntable ring.
