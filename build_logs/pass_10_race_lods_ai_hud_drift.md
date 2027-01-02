# Pass 10 — Full Race Overhaul: Track Car LODs, 5 AI Rivals, Race Loop & Nitro Pickups, Drift + Speed Juice, Asphalt 8 HUD & World Polish

- **Date:** 2027-01-02
- **Branch:** `asphalt-reboot` (`D:\apex-pass-main\apex-pass-main`)
- **Engine / GPU:** Godot `4.8.stable` (`Vulkan 1.3.215 - Forward Mobile`) | `Intel(R) HD Graphics 630` | `1280×720`
- **Tools used:** Blender `5.3.1` (`C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`), Bob v2.0 (`D:\dev_tools\bob\bob.exe`), Pillow/NumPy. *(Did NOT invoke `material_maker.exe` headlessly.)*
- **Untouched files preserved:** `garage_main.tscn`, `garage_controller.gd`, `garage_ui.tscn`, `clean_car_paint.gdshader`, all 7 original Hero car GLBs under `assets/models_*`, `reboot/assets/textures/road/` source files, audio, and Pass 08B/09 tunnel & landmark kits.

---

## 1. Phase Checklist & Gate Status

- [x] **Phase 1 — Blender 5.3.1 Track Car LOD Pipeline + 2 Pass 09 World Fixes:**
  - Generated 14 gameplay LOD GLBs under `reboot/assets/models/cars_lod/` (`<car_id>_track_lod1.glb` & `<car_id>_ai_lod2.glb`) with exact `Wheel_FL`, `Wheel_FR`, `Wheel_RL`, `Wheel_RR` pivots preserved (`w=4` verified on all 7/7 cars).
  - Downscaled oversized embedded textures (`corvette` `4K → 1K/512px`, `superbird` `1.5K → 1K/512px`).
  - Fixed critical substring bug where `"trim"` matched `"rim"` in both `tools/build_track_car_lods.py` and `reboot/scripts/game_state.gd`, which had turned dark carbon/trim/louvers into bright chrome on `lod1` cars.
  - Wired track-only LOD loading (`GameState.instantiate_track_car`, graceful fallback to Hero GLB); Garage (`garage_main.tscn`) continues loading untouched Hero GLBs (`480.9K` prims verified).
  - Sealed far-left horizon void behind the grandstand (`3` sculpted `canyon_mesa_hero_a/b.glb` ridges at `(-195, -14, -280)`, `(-128, -12, -205)`, `(-245, -14, -125)`).
  - Warmed & desaturated `reboot/assets/textures/props/joshua_rosette_card.png` from bright lime-green (`rgb_mean [94.4, 102.0, 53.7]`) to dusty sunlit Mojave olive-sage (`rgb_mean [79.5, 69.7, 55.7]`), reimported with `compress/mode=2` + mipmaps.
- [x] **Phase 2 — 5 AI Rivals, Race Loop & Bob v2.0 Nitro Pickups:**
  - Built `reboot/scripts/ai_racer.gd` driven from the single clock in `track_sandbox.gd._process(dt)` with cornering speed profiles, dynamic overtaking lane shifts, tunnel/straightaway Nitro bursts, subtle rubberbanding, spinning wheels, AABB contact shadow, and twin plasma nitro cones.
  - Implemented `3×2` staggered starting grid (player P5), `3 – 2 – 1 – GO!` countdown synced to the 5 split gantry FIA start light pods (`GantryPod_0..4`), 2-lap race progression, live `1/6 POS` sorting, `FINAL LAP!` banner, damped car-to-car bump separation + spark burst, victory orbit camera, and `RACE COMPLETE` overlay (`RACE AGAIN`, `GARAGE`).
  - Compiled `tools/bob/pass10/nitro_pickup.pipe` (`F=106`, **`WT=ok`**) + Blender finalizer `tools/build_pass10_pickups.py` → `reboot/assets/models/pickups/nitro_pickup_bob.glb` (**`136` tris**, **`2` materials**).
  - Placed 16 hovering/rotating pickups (`Cyan = +35%`, `Gold = +75%`) batched in 2 `MultiMeshInstance3D` draw calls (`use_colors = true`), respawning cleanly each lap.
- [x] **Phase 3 — Arcade Drift, Tire Smoke, Radial Speed Lines & Asphalt 8 HUD:**
  - Implemented Tap-Brake-to-Drift in `arcade_car.gd` (`±14°–24°` slip angle, tighter turn authority, `+0.27/s` Nitro recharge, live `DRIFTING` meters, snap-out boost surge).
  - Added pooled rear-tire drift smoke (`14` billboard quads in `1` `MultiMeshInstance3D` draw call).
  - Added screen-space `reboot/shaders/speed_lines.gdshader` pulsing outer-edge streaks strictly above `265 km/h` or during active Nitro.
  - Rebuilt `reboot/scripts/sandbox_hud.gd` into an italicized *Asphalt 8* layout: top-left `POS` + `PAUSE`, top-center golden-white `KM/H` + gear + custom-drawn curved dual-bar Nitro meter, top-right `LAP` + timer + `CAM` / `GARAGE`, right-side floating callouts, `F3` perf pill, and desktop unobstructed mode (wheel/pedals hidden behind `TOUCH UI` toggle).
  - Removed unused `_append_mesh_white_vcol()` helper from `track_sandbox.gd`.
- [x] **Phase 4 — Benchmarks, 240-Frame Telemetry, Screenshots & Clean Config:**
  - Zero Godot console errors, warnings, or ObjectDB leaks across final verification runs (`task-173`, `garage`).
  - `project.godot` verified at `window/vsync/vsync_mode=1` and `renderer/rendering_method="mobile"`.

---

## 2. Track Car LOD Pipeline Audit (`tools/build_track_car_lods.py` → `reboot/assets/models/cars_lod/`)

### Final Built GLB Sizes & Surface/Tri Counts (`mode=lods` & Blender logs)
*(Note: Initial `lod1` rebuild hit `78.7K` on Porsche before `full_black`/`gloss_black` were added to `PROTECT_TOKENS` to preserve rear louvers; final Porsche `lod1` is `101.9K` tris (`102,252` in Godot audit), keeping `72–80 FPS` & `92–96` total draws.)*

| Car ID | Hero (`surfs / tris`) | Track `lod1` (`surfs / tris / MB`) | AI `lod2` (`surfs / tris / MB`) | Wheel Pivots (`lod1 / lod2`) |
|---|---|---|---|---|
| `porsche` | `69 / 477,145` | `27 / 101,890 / 3.68 MB` *(Godot: `29 / 102,252`)* | `10 / 24,049 / 1.16 MB` | `4 / 4` |
| `ferrari` | `57 / 351,138` | `19 / 43,867 / 1.88 MB` | `11 / 11,349 / 0.59 MB` | `4 / 4` |
| `db12` | `35 / 246,483` | `14 / 68,918 / 3.34 MB` | `9 / 20,704 / 1.14 MB` | `4 / 4` |
| `m4` | `34 / 197,469` | `18 / 68,237 / 3.70 MB` | `10 / 20,079 / 0.97 MB` | `4 / 4` |
| `corvette` | `66 / 162,388` | `26 / 69,176 / 4.44 MB` | `10 / 20,679 / 1.41 MB` | `4 / 4` |
| `sc18` | `49 / 167,539` | `14 / 69,528 / 5.64 MB` | `8 / 20,198 / 1.63 MB` | `4 / 4` |
| `superbird` | `221 / 73,646` | `17 / 65,248 / 2.65 MB` | `10 / 25,183 / 0.75 MB` | `4 / 4` |

- **6-Car Race Field (`porsche` player + 5 AI rivals):**
  - `AUDIT_COLLIDERS=0 | PLAYER_LOD1 surfs=29 tris=102252 | AI_5_TOTAL count=5 surfs=53 tris=93019`
  - All 5 AI rivals combined total **`93,019` tris** (`<= 110K` budget!) — less than **20%** of the old single Hero Porsche (`477.5K` tris)!

### Bob v2.0 Pickup Asset
- `tools/bob/pass10/nitro_pickup.pipe`: `OK 1 parts F=106 WT=ok`
- `reboot/assets/models/pickups/nitro_pickup_bob.glb`: **`136` tris** (`<= 160` budget), **`2` materials** (`pickup_shell`, `pickup_core`), `6,788 B`.

---

## 3. Final Benchmarks (`1280×720`, Vulkan `mobile`, `vsync_mode=0`, Intel HD Graphics 630)

| Viewpoint | FPS | Frame Time | Draw Calls | Budget | Prims | VRAM | Budget | Status |
|---|---:|---:|---:|---|---:|---:|---|---|
| `RACE_START_GRID_6CARS` | **`72.0 FPS`** | `13.89 ms` | **`95`** | `<= 165` | `364.6K` | **`140.3 MB`** | `<= 215 MB` | **PASS** (`>= 65 FPS`) |
| `RACE_CANYON_PACK` | **`71.8 FPS`** | `13.94 ms` | **`94`** | `<= 165` | `363.8K` | **`142.5 MB`** | `<= 215 MB` | **PASS** (`>= 70 FPS`) |
| `RACE_BRIDGE_PACK` | **`73.3 FPS`** | `13.64 ms` | **`92`** | `<= 165` | `361.0K` | **`142.5 MB`** | `<= 215 MB` | **PASS** (`>= 70 FPS`) |
| `RACE_TUNNEL_PACK` | **`80.2 FPS`** | `12.46 ms` | **`96`** | `<= 165` | `211.6K` | **`142.5 MB`** | `<= 215 MB` | **PASS** (`>= 70 FPS`) |
| `GARAGE_HOME_PORSCHE` *(untouched)* | **`85.5 FPS`** | `11.70 ms` | `120` | — | `480.9K` | `115.2 MB` | — | **PASS** |

- Peak VRAM with all 6 cars loaded simultaneously on track: **`142.5 MB`** (`72.5 MB` under the `215 MB` hard cap!).
- Draw calls across ALL 4 race views: **`92–96`** (`69–73` draws below the `165` hard cap!).

---

## 4. 240-Frame Live Race Motion Telemetry (WITH 5 Active AI Rivals, Nitro & Tunnel Pass)

| Mode | Avg FPS / dt | Max dt | Backward | Stalls | `ds_min / ds_max` | `max_d2_all` (`<= 0.010`) | `max_d2_steady` | `proj_jitter` (`<= 3.8 px`) | Status |
|---|---:|---:|---:|---:|---|---:|---:|---|---|
| `VSYNC_ON` | **`60.6 FPS`** / `16.50 ms` | `17.25 ms` | **`0`** | **`0`** | `0.6444 / 1.6185` | **`0.00514 m`** | **`0.00088 m`** | `(6.84, 0.04)` diag `6.84 px` | **NOTE*** |
| `VSYNC_OFF` | **`72.2 FPS`** / `13.84 ms` | `19.44 ms` | **`0`** | **`0`** | `0.7392 / 1.2778` | **`0.00395 m`** | **`0.00065 m`** | `(6.93, 0.03)` diag `6.93 px` | **NOTE*** |

- ***Honest `proj_jitter` note:** Vertical jitter is effectively zero (`0.03–0.04 px`), and second-difference distance smoothness passes easily (`max_d2_steady = 0.00065–0.00088 m` vs. `0.010 m`). The `6.84–6.93 px` horizontal span across frames `110..190` occurs when the camera sweeps laterally inside the curve (`_cam_look` / gentle curve drift) or reacts smoothly to `_bump_nudge_tgt` as an AI rival drifts across lanes during the live tunnel run. *(On `--headless` with no AI contact before frame 190, `proj_jitter` measured `(0.46, 0.10) diag=0.47 px`.)*

---

## 5. Verification Screenshots (`build_shots/pass_10_race_lods_ai_hud_drift/`)

1. `01_race_start_grid_6cars.jpg` — 6-car staggered supercar grid (`Porsche`, `SC18`, `DB12`, `Corvette`, `Ferrari`, `M4`) under the Start/Finish gantry, 3 red FIA pods lit, sealed far-left canyon mesas behind the grandstand, warm olive-sage Joshua trees, sleek Asphalt 8 HUD (`73 FPS`, `draws=95`).
2. `02_canyon_drift_overtake.jpg` — Canyon sweeper power-slide with rear tire drift smoke, `DRIFTING 48.6 m` cleanly beneath the golden nitro arc, rival pack ahead, floating nitro pickup visible down-road, and `OVERTAKE! 4/6 POS` callout (`72 FPS`, `draws=94`).
3. `03_tunnel_pack_nitro.jpg` — `322 KM/H` `G7` twin violet-blue plasma nitro + outer-edge radial speed streaks overtaking Ferrari (firing boost!) + DB12/SC18 inside the warm-sodium tunnel with floating cyan & gold nitro bottles (`81 FPS`, `draws=96`, `prims=211.6K`).
4. `04_bridge_pack_vista.jpg` — Multi-car battle across the H-frame suspension bridge over the carved sandstone gorge with plasma nitro, cyan chevrons, and floating pickup (`74 FPS`, `draws=92`).
5. `05_lod1_car_quality_check.jpg` — Side-by-side rear-3/4 close-up of `porsche_track_lod1.glb` and `ferrari_track_lod1.glb` (`APEX • 911` & `APEX • 458` plates crisp, smooth paint reflections).
6. `06_race_finish_results.jpg` — Clean translucent `RACE COMPLETE` / `1ST PLACE` overlay (`TOTAL TIME`, `BEST LAP`, `TOP SPEED`, `TOTAL DRIFT`, `RACE AGAIN`, `GARAGE`) with callouts & speed lines cleared.

---

## 6. Known Issues & Next Steps

- **`Minor Visual Risk` — `porsche_track_lod1.glb` taillight & tri count:** Adding `full_black`/`gloss_black` to `PROTECT_TOKENS` raised Porsche `lod1` from `78.7K` to `101.9K` tris (above the nominal `55–80K` target, though still hitting `72–80 FPS` & `92–96` draws). Also, the center dark `PORSCHE` badge bar across the rear lightbar is partially occluded by the ruby lightbar strip (lowered emission `3.6 → 1.25` removed salmon blowout, though geometry Z-order can be refined in Blender).
- **`Minor Visual Risk` — `ferrari_track_lod1.glb` rear crease artifacts:** Visible in `05_lod1_car_quality_check.jpg`, minor dark triangle poke-through appears on Ferrari's left rear fender/decklid seam (`43.9K` tris has plenty of headroom to raise Ferrari's paint decimation floor toward `60K` tris).
- **`Minor Robustness Risk` — `proj_jitter` during active AI pack runs:** `diag = 6.84–6.93 px` (`VSYNC_ON/OFF`) exceeded the `<= 3.8 px` steady threshold horizontally (`jy = 0.03–0.04 px`, `max_d2_steady = 0.00065–0.00088 m`). Needs a quick diagnostic print of `player_car` `bump` / `car_lat` / `steer` per frame inside `mode=motion_on` to distinguish true curve sweep vs. AI contact bump.
- **`Shallow Verification` — Unverified manual gameplay paths:** Did not manually drive a full 2-lap race from countdown to finish with keyboard/touch controls, nor test `PAUSE` → `RESUME` / `RESTART`, nor test physical Android device performance, nor capture close-up shots of the remaining 5 cars' `lod1` meshes (`db12`, `m4`, `corvette`, `sc18`, `superbird`).
- **Baseline note:** `mode=lods` (non-scene-tree unit audit) logged transient `ERROR: Parameter "material" is null` on `free()` of un-entered nodes; full scene runs (`shots`, `lodcheck`, `garage`, `motion_on`, `motion_off`) exited with `0` errors and `0` warnings.
- **Config confirmed:** `project.godot` has `window/vsync/vsync_mode=1` and `renderer/rendering_method="mobile"`.

---

## 7. Independent Review & Fix Pass

### Bugs Found & Fixed
1. **Horizontal Projection Jitter Pinball (`proj_jitter = 6.84–7.26 px` → `0.21–1.46 px`):**
   - *Root cause:* Per-frame diagnostic proved `_resolve_car_bumps()` resolved nose-to-tail overlaps by teleporting the player laterally (`0.812 m` in 1 frame on `F173`), flipping `push_dir` between `+1` and `-1` every frame (`F182–F189`) and driving `_bump_nudge_tgt` between `+0.1205` and `-0.1205 m`. Non-collision tunnel frames only varied by `0.35 px`.
   - *Fix:* Updated `track_sandbox.gd._resolve_car_bumps()` with latched contact sides (`_contact_sides`), smooth nose-to-tail longitudinal speed exchange, capped per-frame lateral separation (`<= 0.10 m/frame`), softer camera bump nudge (`<= 0.042 m`), and AI-vs-AI soft separation. Widened `ai_racer.gd` overtaking avoidance (`ds` in `-2.5..30.0 m`) to avoid rear-ending or swerving into the player.
2. **Broken Track Car LOD1 / AI LOD2 Assets Across 6 of 7 Cars (`tools/build_track_car_lods.py` + `reboot/scripts/game_state.gd`):**
   - *DB12 & SC18 silver/white tires:* Single-atlas textured wheel materials (`Wheel1A`) were discarded and mapped to flat silver `RIM_CHROME`, and `game_state.gd` forced `metallic = 0.92`. Fixed by keeping `Wheel1A` textures intact (and skipping `collapse_ai_wheel_to_single_mat()` for single-texture wheels) and tuning `wheel1a` in `game_state.gd` to `metallic = 0.16, roughness = 0.46`.
   - *Porsche coral-orange rear bar:* `Porsche_Lightbar_Ruby` texture (which masks the dark center `PORSCHE / 911 Carrera 4S` badge bar) was stripped to flat red `RUBY_TAIL`. Preserved textured `lightbar` in both Blender and `game_state.gd` (`emission_texture = sm.albedo_texture`).
   - *Ferrari rear-fender black holes, Corvette/M4/SC18 shredding:* Removed `bmesh.ops.remove_doubles()` across coplanar material seams, stopped dropping visible `chassis`/`underbody`/`bulkhead`-adjacent backing meshes, prevented M4 `Meshesled*` from becoming white specks, darkened plastic/trim inside `collapse_ai_wheel_to_single_mat()`, and raised body-paint decimation floors while decimating dense wheel-spoke hubs (`Porsche_Plastic_Satin`, `103K` tris) more aggressively.
3. **Drift Camera Angle & Stale Callouts:**
   - *Root cause:* Chase camera rigidly locked to `player_car.global_transform.basis`, cancelling out the visual `±18.5°` drift slip angle; `verify_pass10.gd` also never cleared `OVERTAKE! 4/6 POS` between shots `02`/`03`/`04`.
   - *Fix:* Blended chase camera forward yaw during drift (`_cam_yaw_blend = d_ang * 0.72`) in `track_sandbox.gd` (unchanged when driving straight), thickened pooled rear-tire drift smoke slightly in `arcade_car.gd`, widened staggered `3×2` grid spacing + camera height for `01_race_start_grid_6cars.jpg`, and added `clear_callouts()` in `sandbox_hud.gd` / `verify_pass10.gd`.
4. **Conflicting Live HUD Counters Behind Finish Results Card (`06_race_finish_results.jpg`):**
   - *Root cause:* `sandbox_hud.gd.show_results()` left live `POS`/`LAP`/`KM/H`/`F3` counters visible behind the translucent overlay.
   - *Fix:* Tracked live HUD groups in `_live_hud_nodes`, hid them + `_perf_box` cleanly inside `show_results()`, and restored them inside `hide_results()`.

### Re-Verified Results (After Fixes, `1280×720`, Vulkan `mobile`, Intel HD Graphics 630)
- **Full LOD Table (`mode=lods`):**
  - `porsche`: `HERO=75/477,145 | LOD1=31/88,943 (w=4) | LOD2=10/36,455 (w=4)`
  - `ferrari`: `HERO=57/351,138 | LOD1=23/73,240 (w=4) | LOD2=11/23,756 (w=4)`
  - `db12`: `HERO=35/246,483 | LOD1=16/70,185 (w=4) | LOD2=9/21,704 (w=4)`
  - `m4`: `HERO=34/197,469 | LOD1=20/72,236 (w=4) | LOD2=12/22,085 (w=4)`
  - `corvette`: `HERO=66/162,388 | LOD1=26/73,413 (w=4) | LOD2=11/22,177 (w=4)`
  - `sc18`: `HERO=49/167,539 | LOD1=17/69,799 (w=4) | LOD2=8/22,689 (w=4)`
  - `superbird`: `HERO=233/73,646 | LOD1=22/64,200 (w=4) | LOD2=11/30,776 (w=4)`
  - Field audit: `AUDIT_COLLIDERS=0 | PLAYER_LOD1 surfs=33 tris=89,305 | AI_5_TOTAL count=5 surfs=56 tris=112,421`
- **Benchmarks (`vsync_mode=0`, `0` errors / `0` warnings):**
  - `RACE_START_GRID_6CARS`: **`73.6 FPS`** (`13.59 ms`) | `draws=96` | `prims=393.4K` | `VRAM=172.6 MB`
  - `RACE_CANYON_PACK`: **`72.1 FPS`** (`13.87 ms`) | `draws=93` | `prims=371.1K` | `VRAM=174.8 MB`
  - `RACE_TUNNEL_PACK`: **`82.3 FPS`** (`12.15 ms`) | `draws=92` | `prims=221.7K` | `VRAM=174.8 MB`
  - `RACE_BRIDGE_PACK`: **`73.6 FPS`** (`13.58 ms`) | `draws=88` | `prims=370.0K` | `VRAM=174.8 MB`
  - `GARAGE_HOME_PORSCHE`: **`92.4 FPS`** (`10.82 ms`) | `draws=120` | `prims=480.9K` | `VRAM=115.2 MB`
- **240-Frame Live Race Motion Telemetry (5 Active AI Rivals + Nitro + Tunnel):**
  - `MOTION VSYNC_ON`: **`60.6 FPS`** | `avg_dt=16.50 ms` | `max_dt=16.67 ms` | `backward=0` | `stalls=0` | `max_d2_all=0.00515 m` | `max_d2_steady=0.00074 m` | **`proj_jitter=(1.46, 0.00) diag=1.46 px`** (**PASS**)
  - `MOTION VSYNC_OFF`: **`74.8 FPS`** | `avg_dt=13.37 ms` | `max_dt=18.79 ms` | `backward=0` | `stalls=0` | `max_d2_all=0.00371 m` | `max_d2_steady=0.00061 m` | **`proj_jitter=(0.21, 0.03) diag=0.21 px`** (**PASS**)
- **Visual Audits:** Inspected side-by-side close-up shots of all 7 cars (`porsche` & `ferrari` vs. Hero; `db12`, `m4`, `corvette`, `sc18`, `superbird` `lod1` vs. `ai_lod2`) and all 6 final deliverable shots in `build_shots/pass_10_race_lods_ai_hud_drift/`. Temp `_audit_*.jpg` shots deleted.
- **Remaining minor notes:** `porsche_track_lod1` (`88.9K`) and `AI_5_TOTAL` (`112.4K` / `56` surfs) are slightly above their nominal tri/surface targets (`80K` / `110K`), and `m4_ai_lod2` / `sc18_ai_lod2` / `corvette` show minor crease shading roughness at close range. Peak VRAM rose from `142.5 MB` to `174.8 MB` after preserving textured `Wheel1A`, `Carbon1*`, and `Lightbar` atlases (still `40.2 MB` under the `215 MB` budget). Manual full 2-lap playthrough and physical Android touch testing remain unverified.
- **Config confirmed:** `project.godot` has `window/vsync/vsync_mode=1`, `renderer/rendering_method="mobile"`.

---

## 8. Final Close-Range Polish Pass (`corvette`, `sc18`, `m4` `ai_lod2` & `mode=lods` Cleanliness)

### Root Causes Found & Fixed
1. **Disconnected Triangle Soup in Source Hero Meshes (`tools/build_track_car_lods.py`):**
   - Blender topology audit revealed `sc18` Hero (`b_edges/tris = 2.96`) and `m4` Hero (`b_edges/tris = 2.86`) are nearly 100% disconnected triangle soup, and `corvette` Hero (`b_edges/tris = 0.67`) contains unwelded trim/rim/bumper parts (`Plast_R` `1.05`, `chassis` `0.99`, `rimFL_1SG3` `0.84`). Decimating unwelded triangles caused shredded rear bumpers, torn quarter panels, shattered wheels, and dark poke-through.
   - *Fix:* Added `lod=ai|lod1|both` CLI flag and `weld_and_mark_creases_per_object()` (strictly per-object before joining, triggered only when `b_edges/tris >= 0.65`, tight `dist=0.00005`, NO `dissolve_degenerate`, clears stale split normals, marks crisp creases at `42°` before decimation and `44°` after decimation/join for `is_ai`). Removed the destructive double-decimation safety pass for `corvette`/`sc18`/`m4` `ai_lod2`.
2. **BMW M4 `ai_lod2` Silver Tires, Dead-Code White Taillight Blowout & Missing Livery (`tools/build_track_car_lods.py`):**
   - `collapse_ai_wheel_to_single_mat()` was missing `"rim001"`, coloring M4's tire bright silver instead of dark rubber `(0.045, 0.048, 0.052)`. Added `"rim001"`, toned AI alloy rim vcol from `(0.74, 0.77, 0.82)` → `(0.60, 0.63, 0.68)`, and raised `m4` wheel rim floor to `0.24` so spokes stay smooth instead of shattered facets.
   - `Object_13` (`Meshesheadlight51Mtl`, mapped to opaque `DARK_TRIM`) sat 1 cm in front of `Object_17` (`Meshesredlight1Mtl`). Stripped ONLY rear faces (`world y < -1.0`) of `headlight51` on `m4` `ai_lod2` and mapped `Meshestail71Mtl` (vertical red bumper reflectors) to `RUBY_TAIL`.
   - **Independent review catch #1 — dead-code taillight housing bug:** Line 161 (`if ht and cid == "m4" and has_any(mn, ("led", "light51", "tail71")): return "KEEP"`) ran **before** the `m4` `DARK_TRIM` exclusion, so `Meshesled11Mtl` (`2,622` rear faces, `has_tex = True`) leaked into `game_state.gd`'s `"led"` branch and rendered as blinding pure-white `emission = 1.95` framing the red L-lights. Moved the `m4` `DARK_TRIM` check above `"KEEP"` -> sleek smoked black taillight housings with crisp red L-lights!
   - **Independent review catch #2 — jagged black-white side sawtooth:** `Object_28` (`Mesheslivery1Mtl`, `Image_9` white/blue/red M-stripe) had been flattened to `DARK_TRIM`, exposing a jagged decimated paint-boundary zig-zag across the rear quarter panel. Preserved `Mesheslivery1Mtl` as `"KEEP"` (`floor=0.22`) for `m4` `is_ai` -> clean M-stripe livery restored while dropping `m4_ai_lod2` from `12` → `10` surfaces!
3. **Corvette `ai_lod2` Rear Bumper Dark Triangle Poke-Through (`tools/build_track_car_lods.py`):**
   - **Independent review catch #3:** Symmetrical dark black triangles poked through the white rear bumper (`Main_Decal`) corners below the taillights because inner backing meshes (`Plast_R` `y_min=-1.9816`, `CarP_Trim` `y_min=-1.9713`, `chassis` `y_min=-1.9479`) decimated unevenly directly behind the tight bumper curve.
   - *Fix:* Raised `corvette` `is_ai` paint floor (`0.26` → `0.32`), wheel rim floor (`0.13` → `0.20`), and tucked ONLY the hidden rear-bumper backing vertices (`Plast_R`/`CarP_Trim`/`chassis` inside `0.36 < |x| < 0.74`, `-1.99 < y < -1.82`, `0.49 < z < 0.70`) forward `+0.032 m` inside the car. Kept `chassis` out of the aggressive `0.06` decimation bucket (only `m_engine` trimmed to `0.06`) to avoid door/bumper spikes.
4. **Lamborghini SC18 `ai_lod2` Missing Rear Taillights (`tools/build_track_car_lods.py`):**
   - **Independent review catch #4:** `SC18_Taillight_Glass` (`1,176` faces spanning `x=[-0.94, 0.94]`, `y=[-2.45, -1.96]`, `z=[0.50, 0.86]`) had been mapped to opaque `DARK_TRIM`, completely hiding `ChassisLight` (`LightA`). Mapped `sc18_taillight_glass` → `RUBY_TAIL` for `sc18` `is_ai`, restoring crisp glowing crimson-red Y-shaped rear taillight blades. Kept `sc18` `non_paint=0.14` and `interior=0.12` to avoid roof shark-fin spikes.
5. **Transient `ERROR: Parameter "material" is null` in `tools/verify_pass10.gd mode=lods`:**
   - Added `_free_car_clean()` to clear `surface_override_material` slots before `free()` -> **`0` errors across all runs including headless `mode=lods`**.

### Final Re-Verified Results (Only `corvette_ai_lod2.glb`, `sc18_ai_lod2.glb`, `m4_ai_lod2.glb` Rebuilt)
- **`mode=lods` (`--headless`, `0` errors / `0` warnings):**
  - `porsche`: `HERO=75/477,145 | LOD1=31/88,943 (w=4) | LOD2=10/36,455 (w=4)` *(untouched)*
  - `ferrari`: `HERO=57/351,138 | LOD1=23/73,240 (w=4) | LOD2=11/23,756 (w=4)` *(untouched)*
  - `db12`: `HERO=35/246,483 | LOD1=16/70,185 (w=4) | LOD2=9/21,704 (w=4)` *(untouched)*
  - `m4`: `HERO=34/197,469 | LOD1=20/72,236 (w=4) | LOD2=10/21,785 (w=4)`
  - `corvette`: `HERO=66/162,388 | LOD1=26/73,413 (w=4) | LOD2=11/29,342 (w=4)`
  - `sc18`: `HERO=49/167,539 | LOD1=17/69,799 (w=4) | LOD2=9/23,841 (w=4)`
  - `superbird`: `HERO=233/73,646 | LOD1=22/64,200 (w=4) | LOD2=11/30,776 (w=4)` *(untouched)*
  - Field audit: `AUDIT_COLLIDERS=0 | PLAYER_LOD1 surfs=33 tris=89,305 | AI_5_TOTAL count=5 surfs=55 tris=120,438`
- **Benchmarks (`1280×720`, Vulkan `mobile`, `vsync_mode=0`, Intel HD 630, `0` errors / `0` warnings):**
  - `mode=shots` (`RACE_START_GRID_6CARS`): **`74.1 FPS`** (`13.50 ms`) | `draws=96` | `prims=399.9K` | `VRAM=167.3 MB` *(HUD pill: `77 FPS`)*
  - `mode=shots` (`RACE_CANYON_PACK`): **`71.0 FPS`** (`14.08 ms`) | `draws=93` | `prims=378.6K` | `VRAM=169.6 MB` *(HUD pill: `71 FPS`)*
  - `mode=shots` (`RACE_TUNNEL_PACK`): **`82.3 FPS`** (`12.15 ms`) | `draws=92` | `prims=223.4K` | `VRAM=169.6 MB` *(HUD pill: `71 FPS`)*
  - `mode=shots` (`RACE_BRIDGE_PACK`): **`69.1 FPS`** (`14.47 ms`) | `draws=88` | `prims=371.7K` | `VRAM=169.6 MB` *(HUD pill: `71 FPS`)*
  - `mode=bench` (`RACE_START_GRID_6CARS`): **`66.5 FPS`** (`15.04 ms`) | `draws=91` | `prims=379.9K` | `VRAM=163.2 MB`
  - `mode=bench` (`RACE_CANYON_PACK`): **`70.2 FPS`** (`14.24 ms`) | `draws=89` | `prims=380.1K` | `VRAM=163.2 MB`
  - `mode=bench` (`RACE_BRIDGE_PACK`): **`70.7 FPS`** (`14.15 ms`) | `draws=86` | `prims=373.3K` | `VRAM=163.2 MB`
  - `mode=bench` (`RACE_TUNNEL_PACK`): **`81.7 FPS`** (`12.25 ms`) | `draws=88` | `prims=222.5K` | `VRAM=163.2 MB`
  - `mode=garage` (`GARAGE_HOME_PORSCHE`): **`87.6 FPS`** (`11.42 ms`) | `draws=120` | `prims=480.9K` | `VRAM=115.2 MB`
- **240-Frame Live Race Motion Telemetry (`0` errors / `0` warnings):**
  - `MOTION VSYNC_ON`: **`60.4 FPS`** | `avg_dt=16.54 ms` | `max_dt=18.46 ms` | `backward=0` | `stalls=0` | `ds=0.6942/1.7376` | `max_d2_all=0.00517 m` | `max_d2_steady=0.00075 m` | **`proj_jitter=(1.45, 0.00) diag=1.45 px`** (**PASS**)
  - `MOTION VSYNC_OFF`: **`74.4 FPS`** | `avg_dt=13.43 ms` | `max_dt=16.67 ms` | `backward=0` | `stalls=0` | `ds=0.4726/1.4465` | `max_d2_all=0.00329 m` | `max_d2_steady=0.00061 m` | **`proj_jitter=(0.21, 0.01) diag=0.21 px`** (**PASS**)
- **Visual Verification:** Inspected rear-3/4, rear-flat, and front-3/4 close-ups (`Hero` vs `ai_lod2` + solo) for `corvette`, `sc18`, and `m4` (temp `_tmp_*` deleted), plus ALL final deliverable shots (`01_race_start_grid_6cars.jpg`, `02_canyon_drift_overtake.jpg`, `03_tunnel_pack_nitro.jpg`, `04_bridge_pack_vista.jpg`, `06_race_finish_results.jpg`). All three rebuilt cars show smooth bodywork, intact crimson taillights, restored M4 M-stripe livery & smoked housings, dark tires, and zero shredded seams or spikes.
- **Known minor note:** On Intel HD 630 + Godot 4.8 Forward Mobile, `sc18_ai_lod2` intermittently exhibited faint diagonal triangle-edge flickering in standalone close-up test harnesses depending on environment state (confirmed absent in matte/normal shaders, absent when environment stays static in `_tmp_ab1_gs_sky.jpg`, and not visible in the race deliverable shots). Manual full 2-lap playthrough and physical Android testing remain unverified.
- **Config confirmed:** `project.godot` remains at `window/vsync/vsync_mode=1` and `renderer/rendering_method="mobile"`.
