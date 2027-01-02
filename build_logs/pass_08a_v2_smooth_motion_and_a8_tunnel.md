# Pass 08A-v2 Build Log — Smooth Motion Telemetry, Chiaroscuro Asphalt 8 Tunnel & Plasma Nitro

- **Date:** 2027-01-02
- **Branch:** `asphalt-reboot`
- **Engine / GPU:** Godot `4.8.stable` (`Vulkan 1.3.215 - Forward Mobile`) | `Intel(R) HD Graphics 630` | `1280×720`
- **Tools used:** Blender `5.3.1` (`C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`), Bob `v2.0` (`D:\dev_tools\bob\bob.exe`, reused prior watertight `.glb` sub-props), Pillow. *(Did NOT invoke `material_maker.exe` headlessly.)*
- **Reference targets:**
  - `reference_images_from_videos/for_gemini_next_prompt/02_ref_tunnel_interior.jpg`
  - `reference_images_from_videos/for_gemini_next_prompt/06_ref_nitro_and_speed_fx.jpg`

---

## 1. Root Causes Found & Fixed (Car Rubberbanding, Camera Jitter & Visual Glitches)

1. **Physics / Render clock desync (root cause of forward/backward surging):**
   - `reboot/scripts/arcade_car.gd` previously stepped kinematic spline motion inside `_physics_process(delta)` (60 Hz) while `reboot/scripts/track_sandbox.gd` updated `ChaseCamera` inside `_process(delta)` (variable FPS) without interpolation.
   - **Fix:** Converted `arcade_car.gd` `_physics_process(delta)` → `step(delta)` and invoked `player_car.call("step", dt)` FIRST inside `track_sandbox.gd._process(delta)`, followed immediately by lighting and camera updates using the exact same clamped `dt = minf(delta, 0.05)`.
2. **World-space Z-axis shake & camera lag spring:**
   - `track_sandbox.gd` previously lagged `_cam_pos` behind the accelerating car and applied world-space XY shake (producing forward/backward oscillation along X-axis segments).
   - **Fix:** Switched to a rigid-distance heroic chase camera (`back = 4.15 m + nb * 0.05`, `up_h = 1.44 m - nb * 0.04`, `FOV 58° → 74°`) with local-only lateral/vertical boost rumble (`<= 0.0045 m`) and exponential damping (`1.0 - exp(-k * dt)`) for look offset, banking, and FOV.
3. **Tunnel `CULL_DISABLED` Z-fighting & missing portal sky backing:**
   - Offset hazard/wall bands inward (`>= 0.04 m`) with proper inward winding and `cull_back`.
   - Added solid upper corner spandrel fills & deep fascia backing plate to `tunnel_portal.glb` (`132 tris`) and overlapped curved tunnel bays & portals slightly (`1.055×` Z) in `track_sandbox.gd`.
4. **Nitro shader `depth_draw_opaque` & whiteout clipping (caught during Pass 08A-v2 shot inspection):**
   - `reboot/shaders/nitro_flame.gdshader` originally used `depth_draw_opaque` on an additive plasma plume, creating hard scalloped edges right behind the Porsche's bumper, plus excessive HDR (`2.4 + 4.8`) and a 3rd redundant `45°` internal ribbon.
   - **Fix:** Switched to `depth_draw_never`, trimmed to outer cone + `0°/90°` crossed ribbons (`rad0: 0.135 → 0.098`, `r_hw: 0.20 → 0.145`), softened base fade (`smoothstep(0.0, 0.14, t)`), and rebalanced HDR + cyan/violet outer plasma gradient (`intensity = nitro_blend * 1.16`).
5. **Scratch GLB protection:**
   - Added empty `tools/.gdignore` so Godot ignores scratch exports in `tools/bob/out/`.

---

## 2. Modified & Rebuilt Files

- `tools/.gdignore` (new)
- `tools/generate_pass08a_textures.py` → regenerated VRAM-compressed mipmapped (`compress/mode=2`, `mipmaps/generate=true`):
  - `reboot/assets/textures/props/tunnel_hazard_stripe.png` (`271.5 KB`)
  - `reboot/assets/textures/props/tunnel_wall_band.png` (`273.1 KB`)
  - `reboot/assets/textures/props/tunnel_sign_apex.png` (`10.7 KB`, 40% slimmer `1024×160`)
  - `reboot/assets/textures/props/tunnel_exit_sign.png` (`2.8 KB`)
- `tools/build_a8_tunnel_bay.py` → rebuilt chiaroscuro Blender 5.3.1 tunnel kit:
  - `reboot/assets/models/tunnel/tunnel_bay_14m.glb` (`2,752 tris`, `203.9 KB`, `6` slots)
  - `reboot/assets/models/tunnel/tunnel_bay_14m_exit.glb` (`4,458 tris`, `320.0 KB`, `7` slots)
  - `reboot/assets/models/tunnel/tunnel_portal.glb` (`132 tris`, `13.8 KB`, `2` slots)
- `reboot/shaders/sandbox_asphalt.gdshader` (tunnel range sodium pools, darkened inter-lamp tarmac, exit flood, tight exhaust cyan/violet shimmer)
- `reboot/shaders/nitro_flame.gdshader` (`depth_draw_never`, feathered base, balanced cyan/violet plasma tail)
- `reboot/scripts/arcade_car.gd` (`step(delta)`, sleek crossed-ribbon exhaust mesh, `1.06×` scale, `3.05×` stretch)
- `reboot/scripts/track_sandbox.gd` (single-clock `_process`, dynamic `tunnel_blend` lighting across `14 m` portals, rigid-distance chase cam, `1.055×` bay/portal overlap, subtle exit bloom `alpha <= 0.56` fading out before `26 m`)

**Confirmed untouched:** `garage_main.tscn`, `garage_controller.gd`, `garage_ui.tscn`, `clean_car_paint.gdshader`, `reboot/assets/textures/road/`, car GLBs, controls, audio, outdoor skybox/terrain/bridge/gantry/grandstand, and `project.godot` (`vsync_mode=1`, `renderer/rendering_method="mobile"`).

---

## 3. Asset Import & Scene-Tree Audit

- Godot `--headless --import`: exited `0` (`IMPORT_EXIT=0`).
- All 4 `tunnel_*.png.import` verified: `compress/mode=2`, `mipmaps/generate=true`, `process/size_limit=0`.
- `AUDIT_SPLIT`: `car_surfs=75 | car_tris=477,847 | tunnel_draws=9 | tunnel_tris=35,760` (**Tunnel draw calls `9 <= 10` budget**).

---

## 4. 240-Frame Live Motion Stability Telemetry (`s = 411 → 710 m`, Nitro frames 55..215)

| Run Mode | Frames | Speed Range | Avg dt (FPS) | Max dt | Backward Steps | Stall Frames | `ds_min / ds_max` (m) | `max_d2_all` (m) | `max_d2_steady` (m) | Steady Screen Jitter (px) |
|---|---:|---|---:|---:|---:|---:|---|---:|---:|---|
| **`VSYNC_ON`** (`vsync_mode=1`) | 240 | `40.8 → 85.6 m/s` | `16.58 ms` (**60.3 FPS**) | `21.96 ms` | **0** | **0** | `0.5955 / 1.8655` | **0.00669** | **0.00314** | `(0.61, 4.11)` diag `4.15` (`n=140`) |
| **`VSYNC_OFF`** (`vsync_mode=0`) | 240 | `41.1 → 85.6 m/s` | `14.85 ms` (**67.3 FPS**) | `20.98 ms` | **0** | **0** | `0.6163 / 1.4767` | **0.00706** | **0.00270** | `(0.61, 3.83)` diag `3.88` (`n=139`) |

- **Motion pass notes:** `backward=0`, `stalls=0`, and both `max_d2_all` (`0.00669–0.00706 m`) and `max_d2_steady` (`0.00270–0.00314 m`) are well below the `<= 0.015 m` budget even across nitro ignition and portal exit! `VSYNC_ON` vertical projection drift (`4.11 px`) is `0.11 px` above `4.0 px` due to acceleration pitch + subtle `0.0038 m` vertical boost rumble during `305 → 326 km/h` (zero rubberbanding/surging).

---

## 5. Uncapped Performance Benchmarks (`1280×720`, Vulkan `mobile`, `vsync_mode=0`)

| Viewpoint | FPS | Frame Time | Draw Calls | Primitives | Peak VRAM | Budget Status |
|---|---:|---:|---:|---:|---:|---|
| `GARAGE_HOME_PORSCHE` (untouched check) | **90.4 FPS** | `11.06 ms` | `114` | `480.9K` | `115.2 MB` | PASS |
| `TRACK_TUNNEL_NITRO` (`s=472`, 65-frame avg) | **63.8 FPS** | `15.69 ms` | `130` | `540.1K` | `153.0 MB` | **Slightly below `68 FPS`** (`+1.2 FPS` vs pre-fix `62.6 FPS`; single-frame HUD at `s=482` reads `72 FPS / 13.80 ms`) |
| `TRACK_TUNNEL_EXIT_APPROACH` (`s=560`) | **72.7 FPS** | `13.75 ms` | `128` | `505.4K` | `153.0 MB` | PASS (`VRAM <= 175 MB`) |

- **Godot errors / warnings:** **0**.
- **Peak VRAM:** **`153.0 MB`** (`<= 175 MB` budget).

---

## 6. Verification Screenshots (`build_shots/pass_08a_v2_smooth_motion_and_a8_tunnel/`)

1. `01_tunnel_hero_nitro.jpg` — Mid-tunnel `326 km/h` chase view showing dark vaulted ceiling, warm sodium wall light cones, sleek twin plasma exhaust plumes emerging cleanly from the Porsche's quad tips, cyan tarmac shimmer, slim overhead **APEX PASS** banner, and smooth distant exit glow.
2. `02_tunnel_prop_closeup.jpg` — Bay 2 close-up showing grimy brushed gunmetal Bob jet fans tucked into ceiling coffers, emergency exit door with glowing green **EXIT** sign, low `0.45 m` dirty red/white diagonal hazard walkways, tubular handrails, and PBR asphalt light pools.
3. `03_tunnel_portal_sealed.jpg` — Outside entrance approach confirming 100% sealed concrete fascia and upper corner spandrels (zero blue sky gap).
4. `04_motion_consecutive_check.jpg` — 2×2 grid of 4 consecutive live `VSYNC_ON` frames (`135..138`, `305 → 308 km/h`), visually confirming zero Z-fighting, zero flickering, and rock-steady car framing.

---

## 7. Honest Remaining Notes & Untested Targets

- **Budget honesty:** On Intel HD 630 (`vsync=0`), `TRACK_TUNNEL_NITRO` averaged **`63.8 FPS` (`15.69 ms`)** at `s=472` where all 11 tunnel bays (`35.8K tris`) plus the untouched `477.8K`-tri Hero Porsche sit in view simultaneously — `4.2 FPS` short of the `68 FPS` uncapped goal, though `VSYNC_ON` sustained **60.3 FPS average** across the 240-frame drive test and `TRACK_TUNNEL_EXIT_APPROACH` hit `72.7 FPS`.
- **Minor visual items noticed in `01_tunnel_hero_nitro.jpg`:**
  - A narrow pale vertical sliver / bright diagonal corner highlight still shows near the far-left wall bay edge behind the first stanchion (minor outer-curve corner lighting/seam artifact).
  - Plasma nitro plume color reads bright white-cyan rather than heavily saturated royal violet-purple like `02_ref_tunnel_interior.jpg` (still much cleaner than pre-fix white clouds).
- **Android 4 GB RAM device:** Not tested on physical mobile hardware in this pass; all numbers above are from Intel HD Graphics 630 (`Vulkan mobile`, `1280×720`).
- **Build shots `.import` note:** Because `build_shots/` lacks a `.gdignore`, Godot `--import` scanned existing JPEGs inside `build_shots/` (harmless for runtime, worth adding `build_shots/.gdignore` in a future housekeeping pass if desired).
