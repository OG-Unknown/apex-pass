# Pass 07 — Asphalt 8 Reference-Matched 3D Tunnel Kit, Suspension Bridge, Pure Sunlit Sky & 3D Corridor

**Date:** 2027-01-02  
**Branch:** `asphalt-reboot`  
**Hardware Tested:** Intel(R) HD Graphics 630 (`Vulkan 1.3.215 - Forward Mobile`, `1280×720`, `vsync_mode=0` for uncapped benchmark; `vsync_mode=1` preserved in `project.godot`)  
**Strict Scope:** Did **NOT** touch `garage_main.tscn`, `garage_controller.gd`, `garage_ui.tscn`, `clean_car_paint.gdshader`, `reboot/assets/textures/road/`, car models, controls, or audio. `sandbox_asphalt.gdshader` received only the requested light touches (60% tighter taillight glint + rhythmic 14 m tunnel ceiling lamp pools).

---

## 1. Benchmark Results (Uncapped `vsync_mode=0`)

| View | Budget | Final FPS | Frame Time (ms) | Draw Calls | Primitives | VRAM (MB) | Status |
|---|---|---:|---:|---:|---:|---:|---|
| `TRACK_START_STRAIGHT` (Porsche 911, Nitro) | `>= 65 FPS` (`<= 15.4 ms`) | **81.3 FPS** | 12.29 ms | 140 | 512.5K | 151.3 MB | PASS |
| `TRACK_TUNNEL_NITRO` (Porsche 911, 318 km/h) | `>= 65 FPS` (`<= 15.4 ms`) | **70.9 FPS** | 14.11 ms | 129 | 511.7K | 151.3 MB | PASS |
| `TRACK_BRIDGE_VISTA` (Porsche 911) | `>= 65 FPS` (`<= 15.4 ms`) | **79.9 FPS** | 12.52 ms | 120 | 503.4K | 151.3 MB | PASS |
| `TRACK_CLIFF_CORNER` (Ferrari 458) | `>= 65 FPS` (`<= 15.4 ms`) | **76.2 FPS** | 13.11 ms | 114 | 383.0K | 177.2 MB | PASS |

- **Car vs. World Audit (`PlayerCar` Porsche 911):**
  - Car: `71` surfaces | `477,507` tris
  - World (track, modular tunnel kit, suspension bridge, cliffs, smooth mountains, barriers, chevrons, boulders): `93` surfaces (frustum/visibility-culled down to `43–69` active!) | `141,238` tris
- **Peak VRAM:** **`151.3 MB`** (Porsche) / **`177.2 MB`** (Ferrari) — well under `<= 215 MB` budget (`-4.9 MB` lower than Pass 06B after replacing `alps_field_2k.hdr` with `puresky_sunlit.hdr`!).
- **Godot console errors / warnings:** **0**

---

## 2. Assets Created / Replaced

### Blender 5.3 Modular Tunnel Kit & Decimated CC0 Boulders (`tools/build_a8_tunnel_bay.py`)
- `reboot/assets/models/tunnel/tunnel_bay_14m.glb` (`644 tris`, `59.3 KB`, `5` semantic material surfaces): chamfered box-vault cross-section, transverse structural rafters, recessed ceiling bays, longitudinal conduit pipes, raised red/white striped side walkways, continuous tubular steel handrails + stanchions, recessed ceiling light fixtures, and vertex-baked warm lamp pools + exhaust grime.
- `reboot/assets/models/tunnel/tunnel_portal.glb` (`96 tris`, `8.9 KB`, `2` surfaces): heavy chamfered concrete entrance/exit portal cap with angled wing buttresses and dark brow fascia.
- Restored from commit `436e107` and decimated cleanly (shared `rock_08` PBR maps, zero duplicate embedded textures):
  - `reboot/assets/models/boulders/ph_boulder_01.glb` (`4,950 → 400 tris`, `15.6 KB`)
  - `reboot/assets/models/boulders/ph_boulder_02.glb` (`4,947 → 399 tris`, `16.2 KB`)
  - `reboot/assets/models/boulders/ph_boulder_03.glb` (`4,420 → 400 tris`, `13.9 KB`)

### Pure Sky HDRI (Replaced 2D Mountain Wallpaper)
- Deleted `reboot/assets/hdri/alps_field_2k.hdr` (+ `.import`).
- Downloaded Poly Haven CC0 **`kloofendal_48d_partly_cloudy_puresky` (`1k` HDR)** → `reboot/assets/hdri/puresky_sunlit.hdr` (`1,401.5 KB`, measured sun peak: `elev = 48.0°`, `az = 34.3°`, `dir ≈ (-0.377, 0.743, -0.553)`).

### Generated Prop Textures (`tools/generate_pass07_textures.py`, VRAM-compressed `mode=2` + mipmaps)
- `reboot/assets/textures/props/tunnel_hazard_stripe.png`
- `reboot/assets/textures/props/tunnel_sign_apex.png`
- `reboot/assets/textures/props/chevron_cyan_glow.png`
- `reboot/assets/textures/props/jersey_stripe.png`
- `reboot/assets/textures/props/block_yellow_black.png`

---

## 3. World, Shader & FX Changes
- **Pure Sky & Smooth PBR 3D Mountains ([track_sandbox.tscn](file:///D:/apex-pass-main/apex-pass-main/reboot/scenes/track_sandbox.tscn), [alpine_world.gdshader](file:///D:/apex-pass-main/apex-pass-main/reboot/shaders/alpine_world.gdshader)):** Wired `puresky_sunlit.hdr` (`radiance_size = 256`, `background_energy_multiplier = 1.05`, `ambient_light_energy = 0.62`, `SunLight` `Color(1.0, 0.95, 0.85)` @ `1.85`). Built indexed smooth-normal (`st.index()` + `st.generate_normals()`) `144×6` distant PBR mountain ring (`r = 480..1040 m`) with elevation forest/rock/snow blending and warm-blue atmospheric haze (zero origami triangles).
- **Road Light Pools & Tightened Taillights ([sandbox_asphalt.gdshader](file:///D:/apex-pass-main/apex-pass-main/reboot/shaders/sandbox_asphalt.gdshader)):** Tightened taillight red sparkle by ~60% (hugs within `~1.8 m` behind bumper) and added rhythmic 14 m tunnel ceiling lamp pools across `TUNNEL_START_S..TUNNEL_END_S` (`455..609 m`, 0 extra draw calls).
- **Modular Tunnel, Suspension Bridge, Cliffs & Corridor ([track_sandbox.gd](file:///D:/apex-pass-main/apex-pass-main/reboot/scripts/track_sandbox.gd)):**
  - Batched `11 × 14 m` curved-aligned `tunnel_bay_14m.glb` bays by material (**5 draw calls total**), capped both ends with `tunnel_portal.glb`, mounted 2 hanging illuminated `APEX PASS` signs inside, and depressed `AlpineTerrain` `-6.2 m` beneath/around the entire tunnel footprint (zero ceiling/wall clipping!).
  - Built 2 pairs of ~34 m chamfered concrete **suspension bridge pylons** (`s = 1085, 1195`) with steel cross-braces, aviation beacons, and sweeping diagonal steel cable fans (`<= 4` draws).
  - Textured FIA concrete curbs, gravel shoulder strips (`hw + CURB_W..hw + 3.1 m`), **horizontal brushed steel guardrails**, red/white Jersey barriers, yellow/black corner apex blocks, steep `12–26 m` 3D rock cliff cuts, sector-chunked CC0 3D boulders (`160 m` cells, `visibility_range_end = 280 m`), continuous pulsing glowing cyan corner chevron ribbons (`MultiMesh`), and architectural knee braces/sponsor wings on the Start/Finish gantry.
- **3-Layer Explosive Nitro & Camera Banking ([nitro_flame.gdshader](file:///D:/apex-pass-main/apex-pass-main/reboot/shaders/nitro_flame.gdshader), [arcade_car.gd](file:///D:/apex-pass-main/apex-pass-main/reboot/scripts/arcade_car.gd), [track_sandbox.gd](file:///D:/apex-pass-main/apex-pass-main/reboot/scripts/track_sandbox.gd)):** Sleek elongated electric-blue/cyan-white plasma jets (`1.10, 1.10, 3.20`), low wheel-level additive speed wisps during boost, and smooth dynamic corner camera roll (`±2.8°`, `FOV 54° → 70°` on Nitro).

---

## 4. Verification Screenshots (`build_shots/pass_07_asphalt8_3d_corridor/`)
- `01_tunnel_a8_kit.jpg` *(vs. `02_ref_tunnel_interior.jpg`)* — Chamfered concrete vault, structural rafters, conduit pipes, steel handrails, hanging `APEX PASS` signs, rhythmic lamp pools, zero terrain clipping, sleek plasma jets at 318 km/h (`72 FPS` live HUD).
- `02_bridge_vista_sky.jpg` *(vs. `05_ref_open_vista_and_sky.jpg`)* — Twin suspension bridge towers, sweeping diagonal cables, vivid sunlit blue sky & white cumulus clouds, glowing cyan chevron ribbon, Jersey barriers, horizontal brushed steel guardrails (`79 FPS` live HUD).
- `03_cliff_chevron_corridor.jpg` *(vs. `03_ref_road_and_curbs.jpg` & `08_ref_car_closeup_lighting.jpg`)* — Ferrari 458 beside steep 3D rock cliff cut, real CC0 boulders on both shoulders, apex block + cyan chevrons, tightened taillight sparkle (`75 FPS` live HUD).
- `04_start_gantry_nitro.jpg` *(vs. `06_ref_nitro_and_speed_fx.jpg`)* — Layered steel gantry with knee braces & sponsor wings, grandstand, roadside boulders, vivid pure sky, sleek twin plasma jets + tire wisps (`79 FPS` live HUD).

---

## 5. Honest Notes & Small Polish Opportunities
- **Tunnel hazard stripe visibility:** In `01_tunnel_a8_kit.jpg`, the red/white hazard stripes along the walkway base (`y = 0..0.66 m`) sit partly behind the road curb lip from the chase camera angle; bumping the walkway height/stripe band ~`0.25 m` higher in Blender would make them pop even more clearly against the dark tunnel concrete.
- **Mobile hardware caveat:** Benchmarked on Intel HD Graphics 630 PC (`Vulkan 1.3.215`, `1280×720`); real 4 GB RAM Android phone testing is still pending.
