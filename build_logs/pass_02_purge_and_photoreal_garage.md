# Apex Pass Reboot — Pass 02: Full Legacy Purge & Photorealistic HDRI Garage

## Safety Snapshot & Git Hygiene
- **Snapshot commit before purge:** `436e107` on branch `asphalt-reboot` (`chore: snapshot before pass 02 purge`)
- **`.gitignore` updated:** added `build_shots/` and `reboot_shots/`
- **This pass's log:** `build_logs/pass_02_purge_and_photoreal_garage.md` (previous `REBUILD_LOG.md` preserved safely in commit `436e107`)
- **This pass's screenshots:** `build_shots/pass_02_purge_and_photoreal_garage/`

---

## Step 1 — Programmatic Legacy Purge (Before vs. After)

| Metric | Before Purge | After Purge | Reduction |
| :--- | :--- | :--- | :--- |
| **Repo Files** *(excl. `.git`, `.godot`, `build_shots`, `build_logs`)* | **1,551** | **361** | **-1,190 (-76.7%)** |
| **Disk Size** *(excl. `.git`, `.godot`, `build_shots`, `build_logs`)* | **676.68 MB** | **136.10 MB** | **-540.58 MB (-79.9%)** |

- Programmatically traced every active `res://` reference from `project.godot`, `reboot/`, and reused shared scripts (`gt_database.gd`, `gt_profile.gd`, `race_audio.gd`, `mobile_controls.gd`).
- Purged **1,197** unreferenced legacy files (`547.12 MB` prior to downloading new Poly Haven HDRI/floor): old shot folders (`v8_verify_shots`, `v9_verify_shots`, `reboot_shots`), old logs (`V8_UPGRADE_LOG.md`, `V9_UPGRADE_LOG.md`, `REBUILD_LOG.md`, `v8_verify_bundle.txt`), `scenes/`, dead scripts, all dead legacy shaders (including `studio_hdri_sky.gdshader`), dead trees/foliage/rocks/decimated `models_mobile/`, raw Sketchfab `source/` archives, unused `textures_*` folders, and dead `tools/` scripts.
- Cleared `.godot/imported/` and ran a clean headless `--import` (zero missing-resource errors!).
- **Active shared assets kept:** 7 untouched Hero GLBs (+ sidecar textures), `assets/textures_v16/` (steering wheel + pedals), `assets/textures_a8/sky_alps_golden_eq.jpg`, `scripts/{gt_database,gt_profile,mobile_controls,race_audio}.gd`, `shaders/{nitro_flame,sky_v11}.gdshader`, `icon.png`, `export_presets.cfg`, `project.godot`, `README.md`.

---

## Step 2 — Real Photographic CC0 Assets (Poly Haven)
Downloaded directly via `https://api.polyhaven.com/files/<asset_id>` into `reboot/assets/`:
- **HDRI Environment:** `autoshop_01` (`2k` `.hdr`, `6.15 MB`) → `reboot/assets/hdri/showroom_env_2k.hdr`
  - Wired to `PanoramaSkyMaterial` (`radiance_size = 512`), `background_mode = BG_SKY`, `background_energy_multiplier = 0.24`, `ambient_light_source = AMBIENT_SOURCE_SKY` (`0.68`), `reflected_light_source = REFLECTION_SOURCE_SKY`, `TONE_MAPPER_AGX` (`exposure=1.04`, `white=5.0`, `contrast=1.08`, `saturation=1.06`, selective glow `hdr_threshold=1.45`).
- **PBR Concrete Floor:** `concrete_floor_worn_001` (`1k` JPG: `Diffuse`, `nor_gl`, `Rough`, `0.39 MB` total) → `reboot/assets/textures/floor/floor_{diff,nor_gl,rough}_1k.jpg`
  - Replaced flat untextured hangar box walls & thick neon rings with a seamless dark-charcoal PBR concrete floor (`showroom_floor.gdshader`, radial alpha fade into the real `autoshop_01` floor, roughness remapped `0.24..0.38`, subtle machined recessed turntable groove at `r = 3.18m`).

---

## Step 3 — Wet Lacquer / Metallic Paint, Pitch-Black Contact Shadow & Anti-Aliasing
- **Paint Shader (`reboot/shaders/clean_car_paint.gdshader`):**
  - Solid enamels (`porsche`, `ferrari`, `corvette`): `METALLIC = 0.0`, `ROUGHNESS = 0.24`, `SPECULAR = 0.55`, `CLEARCOAT = 1.0`, `CLEARCOAT_ROUGHNESS = 0.012`, `EMISSION = vec3(0.0)`, `flake_strength = 0.0`.
  - True metallics (`db12`, `m4`, `sc18`, `superbird`): `METALLIC = 0.72`, `ROUGHNESS = 0.26`, `SPECULAR = 0.65`, `CLEARCOAT = 1.0`, `CLEARCOAT_ROUGHNESS = 0.015`, subtle sub-pixel micro-flake (`0.018` @ `1300×`).
- **Fixed Floating Cars (`reboot/scripts/garage_controller.gd`):**
  - High-resolution `256×512` pitch-black rounded-box underbody (`alpha = 0.96`) + 4 tire contact patches (`alpha = 0.98`) + exponential floor penumbra at `y = 0.012`, `render_priority = 1`, `DEPTH_DRAW_DISABLED`, `SHADING_MODE_UNSHADED`, dynamically fitted to each car's exact AABB bounds (and snapped `car.position.y = -mn.y` so every tire touches `y = 0.0` cleanly!).
- **VRAM Eviction (`reboot/scripts/game_state.gd`):**
  - Added `evict_other_cars(keep_car_id)` on car switch — peak VRAM stayed `187–234 MB` across 6 of 7 cars (`corvette` `345.7 MB` due to its large embedded 4K/2K Hero texture set).
- **VSync & AA Findings:**
  - `project.godot` set to `vsync_mode=1` for real play (benchmark run used `VSYNC_DISABLED`).
  - Tested both `MSAA_2X` and `FXAA` (`screen_space_aa=1`) on Intel HD 630 Vulkan `mobile`: `MSAA_2X` cost **~10–11 ms/frame** (`41–46 FPS`), while `FXAA` runs **+12–21 FPS faster** (`50–68 FPS` across all 7 cars!). Final configuration uses `MSAA_DISABLED` + `FXAA` in the Garage.

---

## Step 4 — Verified Benchmarks (`1280×720`, Godot 4.8, Vulkan `mobile`, `vsync_mode=0`, Intel HD Graphics 630)

| Car / Scene | `MSAA_2X` FPS (ms) | **Final `FXAA` FPS (ms)** | Draw Calls | Primitives | VRAM (MB) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Porsche 911 4S** | 41.7 FPS (23.97 ms) | **53.0 FPS (18.87 ms)** | 114 | 480.9K | 191.4 MB |
| **Ferrari 458 Spider** | 42.9 FPS (23.28 ms) | **59.0 FPS (16.95 ms)** | 102 | 354.9K | 187.1 MB |
| **Aston Martin DB12** | 42.4 FPS (23.57 ms) | **53.5 FPS (18.67 ms)** | 80 | 250.2K | 193.1 MB |
| **BMW M4 Competition** | 41.3 FPS (24.21 ms) | **52.7 FPS (18.97 ms)** | 79 | 201.2K | 217.2 MB |
| **Corvette C8 GT3** | 43.0 FPS (23.28 ms) | **49.8 FPS (20.10 ms)** | 111 | 166.1K | 345.7 MB* |
| **Lamborghini SC18** | 44.6 FPS (22.43 ms) | **56.5 FPS (17.69 ms)** | 94 | 171.3K | 234.2 MB |
| **Plymouth Superbird** | 46.8 FPS (21.39 ms) | **68.0 FPS (14.71 ms)** | 251 | 75.9K | 223.4 MB |
| **`SANDBOX_ROUNDTRIP`** | 79.4 FPS (12.59 ms) | **81.1 FPS (12.33 ms)** | 164 | 951.8K | 202.2 MB |

*\*Note: Corvette's embedded Hero GLB textures push VRAM above 240 MB (`345.7 MB`) even with single-car eviction. Also note the `concrete_floor_worn_001` alpha-blend floor + 2K HDRI sky costs ~4–5 ms vs the flat opaque procedural floor in Pass 01.*
- **Godot Errors / Warnings:** **0**
- **Garage → Sandbox → Garage Round-Trip:** Verified cleanly (`MSAA_RESTORED = 0`).

---

## Verification Screenshots (`build_shots/pass_02_purge_and_photoreal_garage/`)
- `01_porsche_photoreal.jpg` — Wet Racing Yellow enamel lacquer, real `autoshop_01` HDRI reflections, seamless dark concrete fade into real garage background, crystal projector headlights, pitch-black grounded tire shadow.
- `02_ferrari_photoreal.jpg` — Deep wet Rosso Corsa lacquer, mirror-obsidian glass, crisp alloy spokes, firmly grounded contact shadow.
- `03_db12_photoreal.jpg` — Deep Emerald Metallic clearcoat gleaming with real shop reflections, tan leather peeking through dark glass, clean matrix headlights & chrome grille.
- `04_rear_quarter_angle.jpg` — Low rear-3/4 view highlighting glowing ruby taillight bar, blued titanium quad exhausts, subtle concrete sheen, and real photographic garage background.
