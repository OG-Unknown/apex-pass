# Apex Pass V8 Upgrade Log — COMPLETE

## Baseline vs Final V8 (Intel HD Graphics 630, `1280×720`, `gl_compatibility`)
| Scene | V7 Baseline | V8 Final | Delta |
|---|---|---|---|
| `MED_HOME` | 48.4 FPS \| 447 draws \| 605.1K prims \| 182.6 MB | **52.1 FPS \| 227 draws \| 358.9K prims \| 183.5 MB** | **+3.7 FPS \| -220 draws (-49%) \| -246K prims (-41%)** |
| `MED_RACE` (3 AI) | 40.2 FPS \| 565 draws \| ~807.0K prims \| 299.5 MB | **40.2 FPS \| 350 draws \| 691.8K prims \| 285.1 MB** | **-215 draws (-38%) \| -115K prims (-14%) \| -14.4 MB** |
| `LOW_RACE` (3 AI) | 43.9 FPS \| 574 draws \| 820.6K prims \| 289.3 MB | **45.6 FPS \| 337 draws \| 674.3K prims \| 281.2 MB** | **+1.7 FPS \| -237 draws (-41%) \| -146K prims (-18%) \| -8.1 MB** |

*(No physical 4 GB RAM Android phone benchmark captured yet.)*

## Phases Completed
- [x] **Phase 1 — Shadow Diet & `project.godot` Cleanup**
  - `directional_shadow/size=2048`, `soft_shadow_filter_quality=1`, `positional_shadow/atlas_size=0`, `msaa_3d=0`, `screen_space_aa=0` (removed Forward+ warning).
  - Shadow casting disabled on non-hero MultiMeshes (`LeftCurb*`, `RightGuardrail*`, `CornerChevrons`, `ChevronPosts`, `*_SteelDetails`, `*_StairTreads`, `SponsorBoards*`, `Floodlight*`, `AlpineChalet*`), minor grandstand/gantry trim, and road/curb/terrain/mountain meshes.
  - Runtime tiers: `LOW` (`1024`, `SHADOW_ORTHOGONAL`, `48m`), `MEDIUM` (`2048`, `SHADOW_PARALLEL_2_SPLITS`, `64m`), `ULTRA` (`2048`, `SHADOW_PARALLEL_4_SPLITS`, `135m`).
- [x] **Phase 2 — Spatial Sector Chunking & Foliage `discard` Fix**
  - Tight `custom_aabb` per chunk, dynamic tier `visibility_range_end` (`ferns`/`grass` 95m / LOW 65m; `shrubs`/`scree` 180m / LOW 120m; `boulders` 260m / LOW 170m; `road_trees` 450m / LOW 320m; `valley_trees` 900m / LOW 600m).
  - `shaders/foliage_lod_fast.gdshader`: added `if (cam_d > fade_end) { discard; }` and changed `ALPHA` to `tex.a * dist_fade`.
- [x] **Phase 3 — Unified `car_paint_a8.gdshader`, Batching & AI Grounding**
  - Migrated all 6 player cars + AI paint (including SC18 livery & BMW M4 Alpine White) onto single pipeline `shaders/car_paint_a8.gdshader`.
  - Indexed per-material batching for `HeroCar` and AI rivals (`ARRAY_INDEX` preserved).
  - `HeroCar` 2-tri AO blob + 24-tri shadow proxy on `LOW`/`MEDIUM` (saves ~395K shadow-pass tris); AI AO peak alpha raised `0.72 -> 0.86`.
- [x] **Phase 4 — Road/Terrain `cull_back`, Sunlit Tarmac Sheen & 4-Species Alpine Trees**
  - `shaders/asphalt_v18.gdshader`: `cull_back, diffuse_lambert`, golden-hour racing-groove sheen verified with zero inverted faces.
  - `shaders/alpine_terrain_v18.gdshader`: `cull_back, diffuse_lambert`, skipped 2nd `moss_albedo` and `needle_albedo` fetches when `fast_mode > 0.5`; verified zero missing cliff/valley faces.
  - Built photorealistic 2×2 RGBA atlas `assets/textures_a8/trees_atlas_4sp.png` (1024×1024, zero dark/white halos, RGB edge dilation) via `tools/build_tree_atlas_4sp.py`:
    - `(0,0)` Norway Spruce | `(1,0)` Golden Alpine Larch | `(0,1)` Silver Birch / Autumn Beech (solid pale lenticel forked trunk) | `(1,1)` Wind-Sculpted Swiss Stone Pine (bare reddish-brown trunk + wide asymmetric umbrella canopy).
  - Updated `shaders/tree_card_low.gdshader` to compute `v_height` before `v_uv` remap and select tile/tint bias via `INSTANCE_CUSTOM`.
  - Added organic micro-biome zoning (Paddock/Grandstand = Birch/Larch/Spruce, Hairpins/Cliffs = Stone Pine/Spruce/Larch, Forest Sweepers = Spruce/Larch/Birch, Valley = clustered patches) + natural trunk lean + road clearance.
- [x] **Phase 5 — Zero-Copy Post FX & Nitro Speed Drama**
  - Created `shaders/camera_post_fast.gdshader` (`blend_premul_alpha`, zero `hint_screen_texture` reads); wired as active shader on `LOW`/`MEDIUM` (`camera_post.gdshader` kept optional for `ULTRA`).
  - Boosted Nitro FOV kick (`+10.5° -> +14.0°`) and elongated `nitro_flame` Z-scale (`1.12 -> 1.62`, ~+45%).
- [x] **Phase 6 — Export Hygiene & Final Verification**
  - Updated `export_presets.cfg` `exclude_filter` to exclude `tools/*`, `scripts/capture_shots_*.gd`, `images/screenshots/*`, and 46 confirmed-unreferenced legacy shaders (none deleted from repo).
  - Verified zero parser/shader/uniform errors in Godot 4.8 (`V8_COMPLETE_VERIFY_OK`).
  - Visually inspected `final_med_home.png`, `final_med_grid.png`, `final_med_turn1.png`, `final_med_nitro.png`, `final_med_sweeper.png` in `D:/apex-pass-main/verify_shots_v8_final/`.

## Remaining Bottleneck to Hit 55–60 FPS on `MED_RACE`
The 4 mobile car GLBs still hold **523.4K tris** combined (`porsche 197.7K`, `ferrari 192.2K`, `bmw_m4 91.7K`, `superbird 41.8K`), which keeps `MED_RACE` at `691.8K` prims / `40.2 FPS` instead of `<= 320K` prims / `55–60 FPS`. Decimating `assets/models_mobile/*.glb` in Blender 5.3 down to `~20K–30K` tris per car (leaving Hero GLBs untouched) is the single remaining step to cross the 55–60 FPS target.
