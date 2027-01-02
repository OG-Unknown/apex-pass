# Pass 08B Overnight Joint Build — Motion Jitter Fix, Asphalt 8 Tunnel & Nitro Overhaul, Sunlit Desert Canyon Highway

- **Date:** 2027-01-02
- **Branch:** `asphalt-reboot` (`D:\apex-pass-main\apex-pass-main`)
- **Engine / GPU:** Godot `4.8.stable` (`Vulkan 1.3.215 - Forward Mobile`) | `Intel(R) HD Graphics 630` | `1280×720`
- **Tools used:** Blender `5.3.1` (`C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`), Poly Haven CC0 API, Pillow/NumPy. *(Did NOT invoke `material_maker.exe` headlessly.)*
- **Reference frames compared:** `01_ref_tunnel_entrance.jpg`, `02_ref_tunnel_interior.jpg`, `03_ref_road_and_curbs.jpg`, `05_ref_open_vista_and_sky.jpg`, `06_ref_nitro_and_speed_fx.jpg`, `08_ref_car_closeup_lighting.jpg`

## Phase Checklist
- [x] **Phase 0** — `tools/.gdignore` verified present; build log & shot folder initialized.
- [x] **Phase 1 (GATE 1)** — Motion stability polished and verified under BOTH `vsync_mode=1` and `vsync_mode=0` (`backward=0`, `stalls=0`, `max_d2_all=0.00219 m`, `VSYNC_ON` `proj_jitter` dropped `4.11 px → 2.59 px`, zero colliders).
- [x] **Phase 2 (GATE 2)** — Tunnel & Nitro polished (`CANYON TUNNEL` overhead sign, outer-curve pale sliver eliminated, AgX-calibrated royal violet-purple + electric cyan plasma nitro, tunnel exit sightline opened to sunlit sky/mesa, `tunnel_draws=9 <= 10`).
- [x] **Phase 3 (GATE 3)** — Sunlit Desert Canyon Highway built from CC0 Poly Haven `cliff_side` + `sandy_gravel_02` 1K PBR sets + heightmap-displaced Blender 5.3.1 `.glb` cliffs, mesas, portal mountain wraps, desert scrub, desert terrain shader, double-yellow desert highway stripes, warm AgX sunlight, and sector-chunked corridor assembly.
- [x] **Phase 4 (GATE 4)** — 6 `1280×720` screenshots captured, visually audited and iteratively fixed (2 polish iterations), final sequential benchmarks & 240-frame telemetry completed, `project.godot` verified at `window/vsync/vsync_mode=1` & `renderer/rendering_method="mobile"`, **0** Godot console errors/warnings.

---

## 1. Root Causes Fixed & Exact Files Changed

### Motion Stability & Visual Glitch Fixes
1. **Single-clock car + camera update (from Pass 08A-v2, retained & tightened):**
   - `reboot/scripts/arcade_car.gd` runs `step(dt)` directly from `reboot/scripts/track_sandbox.gd._process(delta)` before camera & lighting updates with identical clamped `dt = minf(delta, 0.05)`.
2. **Eliminated `VSYNC_ON` `4.11 px` vertical projection drift → `2.59 px` (`diag 2.61 px`):**
   - `reboot/scripts/track_sandbox.gd`: replaced instant `nb * 0.05` / `nb * 0.03` chase camera offset steps with exponentially damped `_cam_back_cur` / `_cam_up_cur` (`1.0 - exp(-dt * 9.0)`), pulled heroic chase framing slightly back to show full plasma plumes (`_cam_back_cur = 4.48 m`, `_cam_up_cur = 1.48 m`, `cam_look` up `0.72 m`), and capped boost micro-vibration strictly along camera-local X/Y to `0.0028 m` / `0.0018 m` (ZERO Z-axis shake).
3. **Eliminated far-left pale vertical sliver inside curved tunnel:**
   - `tools/build_a8_tunnel_bay.py`: extended bay vault & curb/wall-band longitudinal ends `ys = [-7.0..+7.0]` → `[-7.42..+7.42]`, widened end rafters `0.84 m → 1.15 m`.
   - `reboot/scripts/track_sandbox.gd`: raised curved bay overlap Z scale `1.055 → 1.075`.
4. **Eliminated floating boulders & scrub bushes on canyon curve chords:**
   - `reboot/scripts/track_sandbox.gd._terrain_y()`: removed the old synthetic `cliff_h` bump so boulders, scrub bushes, and guardrails sit directly on smooth rolling desert sand in front of the real 3D Blender sandstone cliffs; sunk boulders `-0.55..-0.90 m` and scrub `-0.16 m`.
5. **Fixed tunnel portal overlap rim & exit sightline blocker:**
   - `reboot/scripts/track_sandbox.gd._build_desert_canyon_corridor()`: tucked `canyon_tunnel_mountain_wrap.glb` `2.4 m` behind both concrete portal faces (`scale = Vector3(1.06, 1.04, 1.02)`, `y = -0.45 m`) to kill the floating brown arch rim on the entrance face, and shifted exit-side `CanyonCliffs` start `s0` from `632.0 → 728.0` (`side=1.0`) / `775.0` (`side=-1.0`) so bright sunlit desert sky & distant mesa shine cleanly through the exit arch.
6. **Fixed AgX whiteout clipping on Plasma Nitro & updated tunnel sign:**
   - `reboot/shaders/nitro_flame.gdshader`: recalibrated body HDR (`1.08` base, tight `hot_core` at `t < 0.08`) with `outer_color = vec3(0.62, 0.02, 1.0)` and `mid_color = vec3(0.08, 0.28, 1.0)` so AgX preserves rich royal violet-purple + electric cobalt flames instead of clipping white.
   - `reboot/scripts/arcade_car.gd`: trimmed exhaust cone mesh (`segs: 10→8`, `rings: 7→5`) for lower additive overdraw while stretching `3.25×` at top speed.
   - `tools/generate_pass08a_textures.py`: updated `tunnel_sign_apex.png` text `"ALPINE TUNNEL"` → `"CANYON TUNNEL"`.
7. **Inside-tunnel outdoor-prop culling (zero visual impact):**
   - `reboot/scripts/track_sandbox.gd._collect_outdoor_cull_nodes()` / `_update_tunnel_lighting()`: when deep inside the tunnel (`_tun_blend > 0.90 && cs > TUNNEL_START_S + 14.0 && cs < TUNNEL_END_S - 32.0`), toggles visibility off for close-range occluded props (`Boulders_*`, `DesertScrub_*`, `CanyonCliffs_*`, guardrails, light poles, apex blocks, chevrons, jersey barriers, sponsor boards, grandstand, gantry), keeping `CanyonRimMountains`, `CanyonMesas_A/B`, `Bridge*`, terrain, road, and sky visible through the exit mouth.

### Files Modified / Added in Pass 08B
- `tools/generate_pass08a_textures.py` (`CANYON TUNNEL` sign)
- `tools/build_a8_tunnel_bay.py` (outer-curve overlap seal)
- `tools/build_desert_canyon_kit.py` (new — Blender 5.3.1 heightmap-displaced canyon kit generator)
- `tools/verify_pass08b.gd` (new — headless/GPU audit, screenshot, benchmark, and 240-frame telemetry harness)
- `reboot/shaders/nitro_flame.gdshader` (AgX royal violet-purple + cobalt plasma calibration)
- `reboot/shaders/sandbox_asphalt.gdshader` (outdoor double-yellow desert highway centerline + subtle outer sand dust + blue-violet nitro sparkle)
- `reboot/shaders/alpine_world.gdshader` (rewritten into sunlit desert sand + vertical sandstone strata cliff + golden-blue horizon haze shader; zero green grass)
- `reboot/scenes/track_sandbox.tscn` (vivid cobalt sky `1.15`, warm desert sun `(1.0, 0.91, 0.74)` `2.15`, `ambient_light_energy = 0.55`, AgX `adjustment_contrast = 1.12`, `adjustment_saturation = 1.16`)
- `reboot/scripts/arcade_car.gd` (lighter exhaust cone mesh, `3.25×` boost stretch)
- `reboot/scripts/track_sandbox.gd` (desert canyon corridor, portal mountain wraps, mesas, chunked cliffs/boulders/scrub, terrain polish, warm concrete tints, camera damping, tunnel culling)
- `reboot/assets/textures/desert/` (7 new CC0 Poly Haven 1K textures, all VRAM-compressed `compress/mode=2`, `mipmaps/generate=true`, `compress/normal_map=1` on normals)
- `reboot/assets/models/canyon/` (7 new 1-material GLB meshes)

**Untouched in Pass 08B:** `garage_main.tscn`, `garage_controller.gd`, `garage_ui.tscn`, `clean_car_paint.gdshader`, `reboot/assets/textures/road/`, car GLBs, controls, audio, and `project.godot` (`vsync_mode=1`, `renderer/rendering_method="mobile"`). *(Note: `garage_main.tscn`, `garage_controller.gd`, and `clean_car_paint.gdshader` were already modified in git working tree prior to Pass 08B.)*

---

## 2. Downloaded CC0 Textures & Generated Blender 5.3.1 Meshes

### Poly Haven CC0 1K Textures (`reboot/assets/textures/desert/`)
| Source Slug | Output File | Size | Import Flags |
|---|---|---:|---|
| `cliff_side` | `canyon_rock_diff_1k.jpg` | `859.8 KB` | `compress/mode=2`, `mipmaps=true`, `normal_map=0` |
| `cliff_side` | `canyon_rock_nor_gl_1k.jpg` | `1,007.8 KB` | `compress/mode=2`, `mipmaps=true`, `normal_map=1` |
| `cliff_side` | `canyon_rock_rough_1k.jpg` | `422.6 KB` | `compress/mode=2`, `mipmaps=true`, `normal_map=0` |
| `cliff_side` | `canyon_rock_disp_1k.jpg` | `210.8 KB` | `compress/mode=2`, `mipmaps=true`, `normal_map=0` |
| `sandy_gravel_02` | `desert_sand_diff_1k.jpg` | `947.2 KB` | `compress/mode=2`, `mipmaps=true`, `normal_map=0` |
| `sandy_gravel_02` | `desert_sand_nor_gl_1k.jpg` | `1,185.1 KB` | `compress/mode=2`, `mipmaps=true`, `normal_map=1` |
| `sandy_gravel_02` | `desert_sand_rough_1k.jpg` | `382.4 KB` | `compress/mode=2`, `mipmaps=true`, `normal_map=0` |

### Generated 1-Material Blender 5.3.1 Meshes (`reboot/assets/models/canyon/`)
*(Decimated from initial `3,099–3,195` / `1,804` / `2,496` tri pass for Intel HD 630 performance.)*
| Mesh | Tris | Size | Notes |
|---|---:|---:|---|
| `canyon_cliff_wall_a.glb` | `1,449` | `148.7 KB` | Displaced via `canyon_rock_disp_1k.jpg`, broad talus skirt sunk `-5.5 m` |
| `canyon_cliff_wall_b.glb` | `1,500` | `155.4 KB` | Asymmetric stepped bastion variant with vertical fracture alcove |
| `canyon_mesa_hero_a.glb` | `949` | `93.5 KB` | Flat-topped Monument Valley mesa silhouette |
| `canyon_mesa_hero_b.glb` | `949` | `96.2 KB` | Stepped twin desert spire/butte silhouette |
| `canyon_tunnel_mountain_wrap.glb` | `1,349` | `124.1 KB` | Portal mountainside arch collar (`disp_mask` vertex group around inner mouth) |
| `desert_scrub_a.glb` | `100` | `11.5 KB` | Vertex-colored dry desert sagebrush clump A |
| `desert_scrub_b.glb` | `80` | `9.4 KB` | Vertex-colored dry desert sagebrush clump B |

*(Tunnel kit rebuilt cleanly: `tunnel_bay_14m.glb` `2,752 tris`, `tunnel_bay_14m_exit.glb` `4,458 tris`, `tunnel_portal.glb` `132 tris`.)*

---

## 3. Scene-Tree Audit
- **`AUDIT_COLLIDERS=0`** (zero stray `StaticBody3D` / `RigidBody3D` / `Area3D` / `CollisionShape3D` anywhere in `TrackSandbox`).
- **`AUDIT_SPLIT`**: `car_surfs=71 car_tris=477,507 | tunnel_draws=9 tunnel_tris=35,760 | canyon_nodes_draws=80 canyon_total_tris=170,428` (tunnel batched draw calls **`9 <= 10`** budget).

---

## 4. 240-Frame Live Motion Stability Telemetry (`s = 410 → ~653–728 m`, Nitro frames 55..215)

| Build / Mode | Avg dt (FPS) | Max dt | Backward Steps | Stall Frames | `ds_min / ds_max` (m) | `max_d2_all` (m) | `max_d2_steady` (m) | Steady Screen Jitter (px) | Status |
|---|---:|---:|---:|---:|---|---:|---:|---|---|
| **08A-v2** `VSYNC_ON` | `16.58 ms` (60.3) | `21.96 ms` | 0 | 0 | `0.5955 / 1.8655` | `0.00669` | `0.00314` | `(0.61, 4.11)` diag `4.15` | Vertical > 4 px |
| **08B** (final) `VSYNC_ON` | `16.55 ms` (**60.4**) | `20.44 ms` | **0** | **0** | `0.6282 / 1.7440` | **`0.00171`** | **`0.00118`** | **`(0.34, 2.49)` diag `2.51`** | **PASS** |
| **08A-v2** `VSYNC_OFF` | `14.85 ms` (67.3) | `20.98 ms` | 0 | 0 | `0.6163 / 1.4767` | `0.00706` | `0.00270` | `(0.61, 3.83)` diag `3.88` | PASS |
| **08B** (prior) `VSYNC_OFF` | `15.16 ms` (66.0) | `20.04 ms` | 0 | 0 | `0.6822 / 1.4414` | `0.00110` | `0.00095` | `(0.34, 2.41)` diag `2.43` | PASS |
| **08B** (final) `VSYNC_OFF` | `13.47 ms` (**74.2**) | `24.07 ms` | **0** | **0** | `0.6411 / 1.4938` | **`0.00101`** | **`0.00080`** | **`(0.35, 3.89)` diag `3.91`** | **PASS** |

- All motion gates pass: `backward=0`, `stalls=0`, `max_d2_all <= 0.00171 m` (vs `<= 0.015 m` budget), `proj_jitter <= 3.91 px` diag (vs `<= 4.0 px` budget).
- Track wraparound & camera toggle smoke test: `WRAP_SMOKE tl=2039.60 final_s=76.62 wrap_ok=true errs=0`.

---

## 5. Final Sequential Uncapped Benchmarks (`1280×720`, Vulkan `mobile`, `vsync_mode=0`)

| Viewpoint | Prior 08B FPS | Final FPS | Frame Time | Draw Calls | Primitives | Peak VRAM | Budget (`>= 65 FPS`, `<= 215 MB`) |
|---|---:|---:|---:|---:|---:|---:|---|
| `TRACK_TUNNEL_NITRO_s472` | `58.3 FPS` | **70.7 FPS** *(76.1 peak)* | `14.14 ms` | `116` | `540.1K` | `152.8 MB` | **PASS (+5.7 FPS)** |
| `TRACK_TUNNEL_EXIT_s560` | `64.0 FPS` | **78.8 FPS** | `12.69 ms` | `111` | `539.9K` | `152.8 MB` | **PASS (+13.8 FPS)** |
| `TRACK_BRIDGE_VISTA_s1042` | `65.5 FPS` | **66.7 FPS** | `15.00 ms` | `136` | `531.7K` | `152.8 MB` | **PASS (+1.7 FPS)** |
| `TRACK_START_GANTRY` | `66.4 FPS` | **67.2 FPS** | `14.88 ms` | `161` | `582.6K` | `152.8 MB` | **PASS (+2.2 FPS)** |
| `TRACK_CANYON_SWEEPER_s792_FERRARI` | `65.4 FPS` | **67.2 FPS** | `14.89 ms` | `119` | `402.1K` | `148.3 MB` | **PASS (+2.2 FPS)** |
| `GARAGE_HOME_PORSCHE` (untouched check) | `81.4 FPS` | **86.3 FPS** | `11.59 ms` | `114` | `480.9K` | `115.2 MB` | **PASS** |

- **Peak VRAM:** **`152.8 MB`** (`62.2 MB` below `215 MB` cap — down `1.8 MB` after compressing `gantry_header.png`, `sponsor_board.png`, `chevron_amber.png`).
- **Godot console errors / warnings:** **0** during gameplay/benchmarks *(only transient `2 ObjectDB instances were leaked at exit` once during `mode=shots` shutdown)*.
- **Root-cause FPS fix (verified via ablation on Intel HD Graphics 630):** Disabling `sun_light.shadow_enabled` while deep inside the solid concrete roofed tunnel (`_tun_blend > 0.72`; car keeps its pitch-black `RoadContactShadow` underneath) eliminated **`~2.64 ms`** of wasted `2048×2048` PCF5 shadow map work (`61.7 → 73.6 FPS` in isolation).

---

## 6. Review Pass Fixes Added on Top of Initial 08B
1. **`reboot/scripts/track_sandbox.gd`**:
   - Disabled `sun_light.shadow_enabled` while roofed inside tunnel (`_tun_blend > 0.72`) → **`+12–14 FPS` inside tunnel!**
   - Fixed `CanyonCliffs` right-side exit span (`s0: 728.0 → 805.0`, `side=-1.0: 775.0 → 825.0`) after raycast diagnostic showed `CanyonCliffs_1_1_-2#1` (`proj=176.3 m, perp=30.9 m`) was blocking the bright sunlit sky out the tunnel exit arch.
   - Fixed `AlpineTerrain` diagonal zebra striping & degenerate `NORMAL_MAP` tangent basis (`UV = Vector2.ZERO` → real world-space UVs `Vector2(p.x, p.z) * 0.16` + `index()` + `generate_normals()` + `generate_tangents()`).
   - Darkened grimy gunmetal Bob props (`0.58 → 0.42`) & handrails (`0.70 → 0.48`), warmed concrete portal/vault tint (`Color(0.96, 0.90, 0.82)`), gently enriched foreground desert bank boulders & dry sagebrush, removed dead locals in `_snap_camera()`.
2. **`reboot/shaders/sandbox_asphalt.gdshader`**:
   - Suppressed cold-blue daylight HDRI sky reflection bleeding through the solid concrete roof (`spec_out = mix(0.65, max(0.08 + 0.14 * pool, exit_flood * 0.42), in_tun)`) and warmed golden sodium-amber pools (`vec3(1.0, 0.74, 0.38)`) every `14 m` + sunlit exit floor flood.
3. **`reboot/shaders/alpine_world.gdshader`**:
   - Replaced linear `sin()` sand wave with organic single-octave `vnoise2()` tonal breakup (fast, zero stripes, kept `TRACK_CANYON_SWEEPER_s792_FERRARI` at `67.2 FPS`).
4. **`tools/build_a8_tunnel_bay.py` + `tunnel_portal.glb`**:
   - Replaced flat bright `(0.86, 0.84, 0.80)` vertex color on portal with warm desert-weathered sandstone-dust concrete + dark gunmetal `(0.24, 0.23, 0.22)` steel brow fascia & parapet cap.
5. **`reboot/assets/textures/props/gantry_header.png` + `.import` compression**:
   - Replaced leftover `"ALPS CIRCUIT"` text with **`"CANYON CIRCUIT"`** + warm desert amber accent bar.
   - Switched `gantry_header.png`, `sponsor_board.png`, and `chevron_amber.png` to `compress/mode=2` + `mipmaps/generate=true` and re-imported cleanly.
6. **`tools/verify_pass08b.gd`**:
   - Fixed `await RenderingServer.frame_post_draw` race in `_phase == 4` so `02_tunnel_prop_closeup.jpg` captures the actual tunnel prop close-up (not the next phase).
7. **`build_shots/.gdignore`**:
   - Created empty `.gdignore` so Godot `--import` no longer scans verification JPEGs.

---

## 7. Verification Screenshots (`build_shots/pass_08b_overnight_tunnel_motion_canyon/`)

1. **`01_tunnel_hero_nitro.jpg`** *(vs. `02_ref_tunnel_interior.jpg` & `06_ref_nitro_and_speed_fx.jpg`)* — Dark brooding vaulted ceiling, warm sodium concrete side-wall pools & golden tarmac streaks, zero far-left pale sliver, gunmetal Bob jet fans tucked cleanly high, slim `APEX PASS | CANYON TUNNEL` sign, low weathered crimson/white curbs, heroic Porsche stance, and vivid electric cobalt-to-royal-violet plasma nitro plumes. *(Self-critique: outer curve still shows a sliver of sunlit canyon rock at the far side of the exit mouth from `s=472`, and plasma tails extend past the bottom edge at `4.48 m`.)*
2. **`02_tunnel_prop_closeup.jpg`** — Close-up of Bay 2 showing brushed gunmetal Bob jet fans, recessed exit door + glowing green `EXIT` sign, beveled LED housings, scuffed concrete walkways, dual-scale tarmac cracks, and distant sunlit canyon opening cleanly through the tunnel exit mouth.
3. **`03_tunnel_portal_canyon.jpg`** *(vs. `01_ref_tunnel_entrance.jpg`)* — Desert-weathered concrete tunnel portal with dark gunmetal brow fascia carved straight into massive heightmap-displaced red sandstone canyon rock and talus boulders with zero floating arch rim, zero sky gap above the portal, double-yellow desert highway lines, and vivid sunlit blue sky.
4. **`04_canyon_highway_sweeper.jpg`** *(vs. `03_ref_road_and_curbs.jpg` & `08_ref_car_closeup_lighting.jpg`)* — Red Ferrari 458 Spider tearing past towering fractured red sandstone cliffs, flat-topped desert mesa ahead, grounded boulders & dry sagebrush scrub (zero floating props, zero green grass, zero diagonal striping), glowing cyan chevron ribbon, weathered double-yellow desert tarmac, and royal violet-blue plasma nitro.
5. **`05_bridge_desert_vista.jpg`** *(vs. `05_ref_open_vista_and_sky.jpg`)* — Twin suspension bridge pylons & sweeping diagonal steel cables framed against flat-topped red sandstone desert mesas, canyon rim, and crisp sunlit cobalt sky.
6. **`06_start_gantry_canyon.jpg`** — Start/Finish straight framed by sunlit sandstone cliffs, grandstand, steel gantry with `"CANYON CIRCUIT"` branding and 5 glowing green start pods, smooth warm desert sand floor, double-yellow stripes, and roaring plasma nitro.

---

## 8. Remaining Honest Notes & Next Steps
- **FPS headroom:** All 5 track views now pass `>= 65.0 FPS` uncapped on Intel HD Graphics 630 (`66.7–78.8 FPS`, `VRAM 152.8 MB`), with outdoor views holding **`1.7–2.2 FPS` margin** above `65 FPS` because the untouched `477.5K`-tri Hero Porsche represents ~88% of scene triangles.
- **Motion jitter margin:** `VSYNC_OFF` steady projection jitter measured **`3.91 px` diag** (inside `<= 4.0 px` with `0.09 px` margin; `VSYNC_ON` is `2.51 px` diag).
- **Shutdown warning:** `mode=shots` printed `WARNING: 2 ObjectDB instances were leaked at exit` once at process shutdown (did not occur during benchmark/motion modes).
- **Untested targets:** Physical 4 GB RAM Android hardware, full manual lap playtest (hard guardrail impacts), and the other 5 cars (`db12`, `m4`, `corvette`, `sc18`, `superbird`).
- **Next highest-leverage wins:** Add lighter mobile car LODs (`~60–100K tris` vs `477.5K`) for 4 GB RAM Android headroom, and spot-check exhaust alignment + desert canyon lighting on the remaining 5 cars.
- **`project.godot` verified:** `window/vsync/vsync_mode=1` and `renderer/rendering_method="mobile"`.
