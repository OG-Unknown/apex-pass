# Pass 05 — Asphalt 8 Track World, Architecture, Tunnel & Tight Chase Cam

**Date:** 2027-01-01  
**Branch:** `asphalt-reboot`  
**Hardware Tested:** Intel(R) HD Graphics 630 (`Vulkan 1.3.215 - Forward Mobile`, `1280×720`, `vsync_mode=0` for uncapped benchmark; `vsync_mode=1` kept in `project.godot` for tear-free 60 FPS gameplay)  
**Scope:** Track world, architecture, tunnel, tight chase cam, nitro plasma plumes, and VRAM/FPS optimization only. **Zero** changes to Garage scene/UI/floor/paint colors. **Zero** AI racers, trees, ferns, grass, shrubs, or boulders.

---

## 1. Benchmark Results (Uncapped `vsync_mode=0`)

| Scene / View | Budget | Pass 05 Final FPS | Frame Time (ms) | Draw Calls | Primitives | VRAM (MB) | Status |
|---|---|---:|---:|---:|---:|---:|---|
| `GARAGE_HOME_PORSCHE` (untouched) | `>= 75 FPS` | **88.4 FPS** | 11.31 ms | 114 | 480.9K | 115.2 MB | PASS |
| `TRACK_START_STRAIGHT` (Porsche 911) | `>= 75 FPS` (`<= 13.3 ms`) | **85.8 FPS** | 11.65 ms | 114 | 501.0K | 135.2 MB | PASS |
| `TRACK_TUNNEL_NITRO` (Porsche 911, 314 km/h) | `>= 75 FPS` (`<= 13.3 ms`) | **90.0 FPS** | 11.11 ms | 112 | 501.0K | 135.2 MB | PASS |
| `TRACK_SWEEPER_FERRARI` (Ferrari 458) | `>= 75 FPS` (`<= 13.3 ms`) | **81.3 FPS** | 12.30 ms | 103 | 372.7K | 161.1 MB | PASS |

### Draw-Call & Primitive Audit (`TRACK`)
- **World Track + Architecture + Terrain + Dolomites:** **`23` draw calls** (budget `<= 45`) | **`21,018` triangles**
- **Player Car (Porsche 911 4S untouched Hero GLB):** **`71` surfaces** | **`477,507` triangles** (rendered once in main pass; shadow pass uses ~192-tri smooth capsule proxy — cut track primitives from `~952K → 501.0K`!)
- **Godot Console Errors / Warnings:** **0**

### Before vs. After Pass 05 Optimization Jump
- First Pass 05 capture (`fog_enabled=true`, uncompressed `road_*_1k.jpg` without mipmaps):
  - `TRACK_START_STRAIGHT`: `61.0 FPS` (`16.39 ms`) | `140.6 MB VRAM`
  - `TRACK_TUNNEL_NITRO`: `72.4 FPS` (`13.81 ms`) | `140.6 MB VRAM`
  - `TRACK_SWEEPER_FERRARI`: `69.2 FPS` (`14.46 ms`) | `166.5 MB VRAM`
- After VRAM compression + mipmaps (`compress/mode=2`, `mipmaps/generate=true`, `compress/normal_map=1`) & replacing full-screen 3D fog with per-vertex distance haze in `alpine_world.gdshader`:
  - `TRACK_START_STRAIGHT`: **`61.0 → 85.8 FPS` (+24.8 FPS, `-4.74 ms`)** | `-5.4 MB VRAM`
  - `TRACK_TUNNEL_NITRO`: **`72.4 → 90.0 FPS` (+17.6 FPS, `-2.70 ms`)** | `-5.4 MB VRAM`
  - `TRACK_SWEEPER_FERRARI`: **`69.2 → 81.3 FPS` (+12.1 FPS, `-2.16 ms`)** | `-5.4 MB VRAM`

---

## 2. Assets & Shaders Created / Modified

### Downloaded CC0 Assets (Poly Haven)
- `reboot/assets/textures/road/road_diff_1k.jpg` (`asphalt_02` diffuse, 1K JPG, VRAM-compressed + mipmaps)
- `reboot/assets/textures/road/road_nor_gl_1k.jpg` (`asphalt_02` GL normal map, 1K JPG, VRAM-compressed normal map + mipmaps)

### Generated Signage Textures (Pillow)
- `reboot/assets/textures/props/gantry_header.png` (`1024×192`, illuminated `APEX PASS` header board)
- `reboot/assets/textures/props/chevron_amber.png` (`512×256`, amber corner apex chevron board)
- `reboot/assets/textures/props/sponsor_board.png` (`1024×256`, trackside circuit board)

### Modified Scripts, Scenes & Shaders
- `reboot/scripts/arcade_car.gd` — Untouched Hero GLB with `cast_shadow = OFF`, smooth low-poly `CapsuleMesh` shadow-caster proxy (`SHADOWS_ONLY`), dynamic AABB-fitted `256×512` pitch-black underbody & 4-tire contact shadow quad (`y = 0.025`), fixed `_make_exhaust_cone_mesh()` continuous taper bug (`rad1` now uses `t1` instead of `t0`, `0.120 → 0.022`), scaled nitro plumes (`1.28, 1.28, 2.55`).
- `shaders/nitro_flame.gdshader` — Fixed double-pinching and chase-cam head-on vanishing (`ndv` fade killed axial plumes when viewing straight down the exhaust); tuned saturated electric-cyan plasma gradient with crisp shock diamonds and soft base fade.
- `reboot/shaders/sandbox_asphalt.gdshader` — Real PBR `asphalt_02` charcoal-slate tarmac, subtle worn rubber grooves, FIA edge lines, dashed centerline, checkered Start/Finish line, ruby taillight & cyan nitro tarmac bounce.
- `reboot/shaders/alpine_world.gdshader` — Lightweight vertex-colored terrain/mountain shader with near-zero-cost per-vertex golden-blue horizon haze (replaces full-screen 3D `fog`).
- `reboot/scripts/track_sandbox.gd` — Tight heroic chase cam (`back = 4.85m`, `up_h = 1.62m`, `FOV 54° → 68°` on Nitro + subtle micro-shake), gentle rolling `AlpineTerrain` + Start/Finish flat paddock + tunnel wall clearance + `2100×2100m` valley apron (zero sky holes / zero floating ramp), `160×5` jagged snow-capped `DolomitesPeaks` ring (`r = 760..980m`, CW inward winding fixed, flat faceted normals), `StartFinishGantry`, `MainGrandstand`, smooth 150m arched `Tunnel` (`16` radial arch segs, brushed concrete, amber overhead bars + continuous cyan safety wall LEDs + portal frames), `MultiMesh` `CornerChevrons`, `LightPoles`, `LampHeads`, and `SponsorBoards`.
- `reboot/scenes/track_sandbox.tscn` — Disabled expensive full-screen `fog_enabled = false`, kept `sky_v11.gdshader` (`radiance_size = 256`), `TONE_MAPPER_AGX`, selective `glow_enabled = true` (`hdr_threshold = 1.25`), tight `SHADOW_ORTHOGONAL` (`22.0m`).
- `reboot/assets/textures/road/road_diff_1k.jpg.import` & `road_nor_gl_1k.jpg.import` — Re-imported as `compress/mode=2`, `mipmaps/generate=true` (`compress/normal_map=1` on normal map).

---

## 3. Issues Found & Fixed During Pass 05 Verification
1. **Floating diagonal terrain ramp blocking gantry & sky hole under guardrail** — Flattened Start/Finish paddock on both sides, capped outer foothill slope height (`<= 17.5m`), narrowed skirt width (`hw + 118m`), tapered extreme edges to `-15.5m`, and added a 2-tri valley floor apron at `y = -16.5m`.
2. **Flat beige trapezoid mountain wall behind Ferrari** — Pushed `DolomitesPeaks` ring out from `r=560..740m` to `r=760..980m`, increased resolution to `160 segs × 5 vertical rings` with multi-frequency jagged spires, crisp per-triangle flat normals, high-contrast granite/snow caps, and fixed CW inward triangle winding so the 360° ring renders cleanly from inside the circuit.
3. **Hard-faceted tunnel walls & faint green grass peeking beside tunnel base** — Upgraded tunnel to `16` radial arch segments with smooth inward vertex normals, continuous cyan safety LED strips, concrete portal frames, and depressed terrain `-0.45m` alongside the tunnel bounds.
4. **Invisible / needle-thin nitro flames from chase camera** — Fixed two compounding bugs: `_make_exhaust_cone_mesh()` used `t0` for both `rad0`/`rad1` (and shader double-pinched it), AND `nitro_flame.gdshader` multiplied opacity by `abs(dot(normal, view))` which approaches `0` when chase cam looks straight down the exhaust axis.
5. **Slow `61.0 FPS` `TRACK_START_STRAIGHT`** — Re-imported uncompressed non-mipmapped `road_*_1k.jpg` to VRAM-compressed mipmapped textures and replaced full-screen 3D `fog` with per-vertex distance haze (`61.0 → 85.8 FPS`).

---

## 4. Verification Screenshots (`build_shots/pass_05_asphalt8_track_world/`)
- `01_track_start_gantry.jpg` — Start/Finish gantry, tiered grandstand, Porsche 911 4S with smooth curved shadow, snow-capped Dolomites spires (`85 FPS | 11.78 ms`).
- `02_track_tunnel_nitro.jpg` — Smooth curved 150m tunnel, amber ceiling strips + cyan lower LED strips, vivid twin electric-cyan plasma nitro jets + cyan tarmac bounce at 314 km/h (`90 FPS | 11.09 ms`).
- `03_track_sweeper_elevation.jpg` — Sweeping curve, weathered European asphalt grain, light poles, sponsor board, snow-capped Dolomites ring (`90 FPS | 11.09 ms`).
- `04_track_ferrari_sunset.jpg` — Ferrari 458 Spider sunset curve, ruby taillight bounce, outer corner chevrons ahead, snow-capped alpine peaks (`81 FPS | 12.41 ms`).

---

## 5. Honest Notes & Next-Pass Opportunities
- **Hardware caveat:** Benchmarked on Intel HD Graphics 630 PC (`Vulkan 1.3.215`, `1280×720`); real 4 GB RAM Android phone frame pacing and memory usage have not been tested yet.
- **Stylized low-poly mountains:** `DolomitesPeaks` uses crisp faceted vertex colors (1 draw call, zero textures) to protect frame rate. If desired in a future pass, distant mountains can be upgraded with textured alpine rock/snow relief or layered ridgeline detail.
