# Pass 06B — Real Photographic Alps Horizon & PBR World Surroundings

**Date:** 2027-01-02  
**Branch:** `asphalt-reboot`  
**Hardware Tested:** Intel(R) HD Graphics 630 (`Vulkan 1.3.215 - Forward Mobile`, `1280×720`, `vsync_mode=0` for uncapped benchmark; `vsync_mode=1` preserved in `project.godot`)  
**Strict Scope:** Did **NOT** touch `reboot/shaders/sandbox_asphalt.gdshader`, `reboot/assets/textures/road/`, `garage_main.tscn`, `garage_controller.gd`, `garage_ui.tscn`, `clean_car_paint.gdshader`, car models, controls, or audio.

---

## 1. Benchmark Results (Uncapped `vsync_mode=0`)

| View | Budget | Pass 06B Final FPS | Frame Time (ms) | Draw Calls | Primitives | VRAM (MB) | Status |
|---|---|---:|---:|---:|---:|---:|---|
| `TRACK_START_STRAIGHT` (Porsche 911) | `>= 68–70 FPS` (`<= 14.7 ms`) | **72.5 FPS** | 13.80 ms | 114 | 500.9K | 156.2 MB | PASS |
| `TRACK_TUNNEL_NITRO` (Porsche 911, 317 km/h) | `>= 68–70 FPS` (`<= 14.7 ms`) | **79.9 FPS** | 12.52 ms | 110 | 500.5K | 156.2 MB | PASS |
| `TRACK_SWEEPER_FERRARI` (Ferrari 458) | — | **84.1 FPS** | 11.90 ms | 102 | 371.6K | 182.1 MB | PASS |

- **Peak VRAM:** **`156.2 MB`** (Porsche) / **`182.1 MB`** (Ferrari) — well under `<= 200 MB` budget.
- **Optimization iteration inside Pass 06B:** First pass with `uv1_triplanar=true` on concrete/steel, `1050m` valley apron, and unconditional rock texture taps ran `61.6 FPS` (`16.23 ms`) start straight and `67.2 FPS` (`14.89 ms`) tunnel. Switching concrete/steel to single-tap UV tiling, branching rock texture fetches when `rock_w > 0.02`, shrinking the valley apron (`1050m → 420m`), and tuning distant alpine haze tone gained **`+10.9 FPS` start straight (`61.6 → 72.5 FPS`)**, **`+12.7 FPS` tunnel (`67.2 → 79.9 FPS`)**, and **`+8.0 FPS` Ferrari (`76.1 → 84.1 FPS`)**.
- **Godot console errors / warnings:** **0**

---

## 2. Downloaded CC0 Poly Haven Assets (`reboot/assets/`)

All 9 JPG textures verified `compress/mode=2` (VRAM Compressed), `mipmaps/generate=true`, and `compress/normal_map=1` on all 4 normal maps:

| File | Poly Haven Asset | Size | Import Flags |
|---|---|---:|---|
| `reboot/assets/hdri/alps_field_2k.hdr` | `alps_field` (`2k` HDRI) | 6,378 KB | Panorama sky (`radiance_size=256`) |
| `reboot/assets/textures/world/concrete_diff_1k.jpg` | `concrete_slab_wall_02` Diffuse | 582 KB | `mode=2`, mipmaps ON |
| `reboot/assets/textures/world/concrete_nor_gl_1k.jpg` | `concrete_slab_wall_02` GL Normal | 586 KB | `mode=2`, `normal_map=1`, mipmaps ON |
| `reboot/assets/textures/world/concrete_rough_1k.jpg` | `concrete_slab_wall_02` Roughness | 479 KB | `mode=2`, mipmaps ON |
| `reboot/assets/textures/world/grass_diff_1k.jpg` | `grass_ground` Diffuse | 856 KB | `mode=2`, mipmaps ON |
| `reboot/assets/textures/world/grass_nor_gl_1k.jpg` | `grass_ground` GL Normal | 1,280 KB | `mode=2`, `normal_map=1`, mipmaps ON |
| `reboot/assets/textures/world/rock_diff_1k.jpg` | `rock_08` Diffuse | 645 KB | `mode=2`, mipmaps ON |
| `reboot/assets/textures/world/rock_nor_gl_1k.jpg` | `rock_08` GL Normal | 929 KB | `mode=2`, `normal_map=1`, mipmaps ON |
| `reboot/assets/textures/world/metal_diff_1k.jpg` | `corrugated_iron` Diffuse | 703 KB | `mode=2`, mipmaps ON |
| `reboot/assets/textures/world/metal_nor_gl_1k.jpg` | `corrugated_iron` GL Normal | 738 KB | `mode=2`, `normal_map=1`, mipmaps ON |

---

## 3. Changes Made
- **Real 360° Photographic Alps Horizon ([track_sandbox.tscn](file:///D:/apex-pass-main/apex-pass-main/reboot/scenes/track_sandbox.tscn)):**
  - Deleted `DolomitesPeaks` origami pyramid mountains completely from `track_sandbox.gd`.
  - Replaced sky shader with `PanoramaSkyMaterial` driven by `alps_field_2k.hdr` (`radiance_size = 256`, `background_energy_multiplier = 0.95`, `ambient_light_energy = 0.62`, `fog_enabled = false`).
  - Measured sun peak inside `alps_field_2k.hdr` (`elev = 42.1°`, `az = 36.1°`, `dir ≈ (-0.437, 0.670, -0.599)`) and aligned `DirectionalLight3D` (`Color(1.0, 0.94, 0.84)`, `energy = 1.70`).
- **Slope-Blended PBR Alpine Terrain ([alpine_world.gdshader](file:///D:/apex-pass-main/apex-pass-main/reboot/shaders/alpine_world.gdshader)):**
  - Replaced vertex-colored plastic green terrain with real `grass_ground` (`v_world_pos.xz * 0.34`, sunlit meadow tone) blended on steeper slopes (`slope < 0.78`) with `rock_08` (non-stretching cliff UVs).
  - `textureGrad` normal fade smoothly drops to `0.0` past `88–95 m`; skips rock texture fetches on flat meadow pixels (`rock_w <= 0.02`).
  - Matched distant haze color to natural alpine meadow-olive (`vec3(0.26, 0.30, 0.20)`) instead of pale sky-blue — eliminating the blue-grey slab cutting across the green forest.
- **Precast Concrete Tunnel, Grandstand & Gantry ([track_sandbox.gd](file:///D:/apex-pass-main/apex-pass-main/reboot/scripts/track_sandbox.gd)):**
  - Tunnel shell & portal frames use `concrete_slab_wall_02` (diff + nor + rough) with world-scale UVs and interior vertex AO darkening (`1.0` at portals → `0.26` deep inside), concrete safety ledges + warm-amber/red reflectors (removed cyan neon strips), concrete arch ribs every `~14 m`, and recessed dark-steel industrial light housings holding warm-white LED diffuser tubes.
  - Grandstand concrete tiers, pit retaining wall, and gantry piers use `concrete_slab_wall_02`; cantilevered roof, rear cladding, and gantry steel truss use dark charcoal `corrugated_iron`. Removed loud Tron cyan outline tubes from the Start/Finish gantry and kept clean illuminated `APEX PASS` signage + FIA start light pods.

---

## 4. Verification Screenshots (`build_shots/pass_06b_photoreal_world_surroundings/`)
- `01_track_start_gantry.jpg` — Start/Finish straight framed by real pine-forested Alps, concrete/steel gantry & grandstand, zero blue horizon slab, Pass 06A asphalt (`72.5 FPS | 13.80 ms`).
- `02_track_tunnel_nitro.jpg` — Moody weathered precast concrete motorway tunnel with arch ribs, industrial light housings, reflectors, and pebble-broken cyan nitro shimmer at 317 km/h (`79.9 FPS | 12.52 ms`).
- `03_track_sweeper_alps.jpg` — High-speed curve with sunlit PBR grass embankment seamlessly meeting the real 360° photographic Alps mountains (`70 FPS` live HUD).
- `04_track_ferrari_alps.jpg` — Ferrari 458 Spider reflecting the real `alps_field` sky & peaks over Pass 06A weathered tarmac (`84.1 FPS | 11.90 ms`).

---

## 5. Honest Notes
- Benchmarked on Intel HD Graphics 630 PC (`Vulkan 1.3.215`, `1280×720`); real 4 GB RAM Android phone testing is still pending.
- In `01_track_start_gantry.jpg` and `03_track_sweeper_alps.jpg`, `grass_ground` tiles cleanly along the trackside embankment; adding selective rock/guardrail decals or trackside Alpine trees/barriers in a future pass can enrich close-up silhouette variety further without touching the road.
