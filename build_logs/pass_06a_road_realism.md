# Pass 06A — Road-Only Photorealism Overhaul (*Asphalt 8* Tarmac Benchmark)

**Date:** 2027-01-01  
**Branch:** `asphalt-reboot`  
**Hardware Tested:** Intel(R) HD Graphics 630 (`Vulkan 1.3.215 - Forward Mobile`, `1280×720`, `vsync_mode=0` for benchmark)  
**Strict Scope:** Touched **ONLY** `reboot/assets/textures/road/`, `reboot/shaders/sandbox_asphalt.gdshader`, and the `_road_mat.set_shader_parameter(...)` lines in `reboot/scripts/track_sandbox.gd`. Zero changes to garage, cars, mountains, tunnel geometry, HUD, or controls.

---

## 1. Benchmark Results (Uncapped `vsync_mode=0`)

| View | Budget | Final FPS | Frame Time (ms) | Draw Calls | Primitives | VRAM (MB) | Status |
|---|---|---:|---:|---:|---:|---:|---|
| `TRACK_START_STRAIGHT` (Porsche 911) | `>= 75 FPS` | **76.2 FPS** (77 live HUD) | 13.13 ms | 114 | 501.0K | 139.2 MB | PASS |
| `TRACK_TUNNEL_NITRO` (Porsche 911, 317 km/h) | `>= 75 FPS` | **79.0 FPS** (78 live HUD) | 12.66 ms | 112 | 501.0K | 139.2 MB | PASS |

- **Pass 05 baseline:** `85.8 FPS` / `90.0 FPS` | `135.2 MB VRAM` → adding 4 new 1K PBR maps cost only **+4.0 MB VRAM** and **~1.5 ms** after optimizing noise + anisotropic taps.
- **Optimization iteration inside Pass 06A:** First draft (7× `vnoise`, 6× anisotropic, `56m` detail radius) ran at `69.8 FPS` (`14.32 ms`). Trimming to 2× `vnoise`, non-anisotropic filtering on scalar roughness/detail albedo maps (`filter_linear_mipmap`, keeping full `anisotropic` on macro albedo & both normal maps), removing procedural crack loops (letting real Poly Haven cracks shine), and setting the `textureGrad` detail cutoff to `40m` recovered **`+6.4 FPS` (`69.8 → 76.2 FPS`)** and **`+6.1 FPS` in tunnel (`72.9 → 79.0 FPS`)**.
- **Godot console errors / warnings:** **0**

---

## 2. Assets Downloaded & Imported (`reboot/assets/textures/road/`)

All 6 textures verified `compress/mode=2` (VRAM Compressed), `mipmaps/generate=true`, and `compress/normal_map=1` on both normal maps:

| File | Source (Poly Haven CC0, 1K JPG) | Size | Import Flags |
|---|---|---:|---|
| `road_diff_1k.jpg` | `asphalt_02` Diffuse (macro) | 715 KB | `mode=2`, mipmaps ON |
| `road_nor_gl_1k.jpg` | `asphalt_02` GL Normal (macro) | 1,211 KB | `mode=2`, `normal_map=1`, mipmaps ON |
| `road_rough_1k.jpg` | `asphalt_02` Roughness (macro) | 531 KB | `mode=2`, mipmaps ON |
| `road_detail_diff_1k.jpg` | `asphalt_04` Diffuse (detail) | 859 KB | `mode=2`, mipmaps ON |
| `road_detail_nor_gl_1k.jpg` | `asphalt_04` GL Normal (detail) | 963 KB | `mode=2`, `normal_map=1`, mipmaps ON |
| `road_detail_rough_1k.jpg` | `asphalt_04` Roughness (detail) | 472 KB | `mode=2`, mipmaps ON |

---

## 3. Shader Changes (`reboot/shaders/sandbox_asphalt.gdshader`)
1. **Dual-scale square world-space tiling (`s` in meters, `UV.x` spans 16 m):**
   - Macro `asphalt_02` at `vec2(UV.x * 1.8, s * 0.1125)` (~8.9 m/tile) for patchy weathered tarmac, natural cracks, and subtle repaved lane tonal shifts.
   - Detail `asphalt_04` at `vec2(UV.x * 11.0, s * 0.6875)` (~1.45 m/tile) sampled via `textureGrad` inside `cam_dist < 40.0` (fading smoothly `10–36 m`, zero mip seam, zero distant aliasing).
   - **Reoriented Normal Mapping (RNM)** blending macro + high-frequency stone-grit normals; `NORMAL_MAP_DEPTH = mix(0.42, 1.18, nor_fade)` fading cleanly past `62 m`.
2. **High-contrast *Asphalt 8* roughness & specular (`SPECULAR = 0.65`):**
   - Polished twin rubber racing grooves & subtle sheen streaks: `ROUGHNESS = 0.16–0.28`.
   - Dry coarse aggregate & dusty curb shoulders (`UV.x < 0.09 || UV.x > 0.91`): `ROUGHNESS = 0.74–0.90`.
3. **Weathered road markings & dusty curb edges:**
   - FIA edge lines, dashed centerline, and Start/Finish checkers modulated by the high-frequency stone-grit mask (`smoothstep(0.25, 0.75, detail_a)`) + subtle edge chipping so markings wear naturally into asphalt pores.
   - Dark curb-edge rubber/grit buildup along both shoulders.
4. **Normal-broken micro-glint car reflections (removed blurry airbrush cloud):**
   - Removed the soft Gaussian red/cyan fog circle behind the car.
   - Replaced with twin tight taillight red and exhaust nitro cyan reflections distorted by `n_comb.xy`, modulated by `(1.0 - rough)`, grazing Fresnel, and pebble facet alignment so light sparkles strictly across glossy micro-facets of the tarmac grain.

### Code Wiring (`reboot/scripts/track_sandbox.gd`)
- Added `rough_tex`, `detail_diff_tex`, `detail_nor_tex`, and `detail_rough_tex` shader parameter bindings on `_road_mat` only.

---

## 4. Verification Screenshots (`build_shots/pass_06a_road_realism/`)
- `01_road_closeup_angle.jpg` — Low grazing angle 15 m ahead looking back at Porsche 911: crisp sunlit stone-grit pebbles, natural hairline crack, worn edge line, polished left tire groove gleam.
- `02_road_chase_sun.jpg` — Chase cam toward sun (`77 FPS | 12.96 ms`): high-contrast specular tire grooves, worn dashed centerline, zero procedural contour loops, tight ruby taillight pebble shimmer behind both lamps.
- `03_road_tunnel_nitro.jpg` — Tunnel nitro (`78 FPS | 12.84 ms`, 317 km/h): sharp asphalt aggregate, twin glossy tunnel tire tracks, electric cyan nitro reflections breaking cleanly across the pebbles behind exhausts.

---

## 5. Honest Notes
- Benchmarked on Intel HD Graphics 630 PC (`Vulkan 1.3.215`, `1280×720`); real 4 GB RAM Android phone testing is still pending.
- In `02_road_chase_sun.jpg`, keeping `SPECULAR = 0.65` with `0.16–0.28` polished grooves gives dramatic golden sunset sheen on the right lane; on future lighting passes, tuning `sun_dir` or macro roughness can dial back or boost sheen further if desired.
