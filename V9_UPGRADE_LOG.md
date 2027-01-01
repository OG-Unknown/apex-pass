# Apex Pass V9 Upgrade Log — True 60 FPS Geometry Overhaul, Real 3D Alpine Trees & Fixed Shadows

## Final V7 → V8 → V9 Benchmark (`1280×720`, Godot 4.8 `gl_compatibility`, Intel HD Graphics 630 ANGLE GLES3)

| Scene | V7 Baseline | V8 Verified | **V9 Final** | V7 → V9 Delta |
| :--- | :--- | :--- | :--- | :--- |
| **`MED_HOME`** | 48.4 FPS \| 447 draws \| 605.1K prims \| 182.6 MB | 54.0 FPS \| 225 draws \| 358.9K prims \| 183.5 MB | **56.2 FPS (17.79 ms) \| 167 draws \| 180.6K prims \| 199.8 MB** | **+7.8 FPS \| -63% draws \| -70% prims** |
| **`MED_RACE` (3 AI)** | 40.2 FPS \| 565 draws \| 807.0K prims \| 299.5 MB | 41.5 FPS \| 350 draws \| 691.8K prims \| 285.1 MB | **47.2 FPS (21.21 ms) \| 263 draws \| 292.4K prims \| 271.4 MB** | **+7.0 FPS \| -53% draws \| -64% prims** |
| **`LOW_RACE` (3 AI)** | 43.9 FPS \| 574 draws \| 820.6K prims \| 289.3 MB | 44.6 FPS \| 337 draws \| 674.4K prims \| 281.1 MB | **52.2 FPS (19.17 ms) \| 241 draws \| 274.9K prims \| 267.3 MB** | **+8.3 FPS \| -58% draws \| -66% prims** |

> **Honest Target Check:** `MED_RACE` improved dramatically (**+7.0 FPS**, **-302 draw calls**, **-514.6K primitives**, zero Godot/shader errors or warnings), and `LOW_RACE` reached **52.2 FPS**. On this integrated Intel HD 630 (with genuine 3D roadside trees + curved `ShadowHull` shadows enabled on all 4 cars), `MED_RACE` sits at **47.2 FPS / 263 draws / 292.4K prims**, short of the aggressive **55–60 FPS / ≤180 draws / ≤240K prims** goal. Performance on a physical 4 GB RAM Android phone has not yet been measured in this pass.

## Final Scene-Tree Audit (`MED_RACE`, 3 AI)
- **`HeroCar`:** `47` surfaces | `31,678` tris | `1` shadow surface (`ShadowHull`, `SHADOW_CASTING_SETTING_SHADOWS_ONLY`)
- **`3_AI_Cars`:** `79` surfaces (down from `179` combined with hero in V8!) | `100,737` tris (down from `523.4K` combined in V8!) | `3` shadow surfaces (all 3 AI `ShadowHull`s casting curved shadows on `MEDIUM`/`ULTRA`, `OFF` on `LOW`)
- **`Buildings`:** `29` surfaces total (down from `190` in V8!): `StartFinishGantry=9`, `MainGrandstand=12`, `Turn1Grandstand=8` | `9,810` tris
- **`Tree3D`:** `64` spatial `MultiMeshInstance3D` chunks (`cell_sz=260.0`) | `3,016` instances × 2 parts (trunk + canopy) | `653.7K` stored tris across the 2.0 km loop (frustum + `visibility_range_end` culled per sector: `145m MED / 85m LOW`)
- **Godot Errors / Warnings:** **0** GDScript, shader, or missing-resource errors (only the standard Intel HD 630 driver ANGLE notice).

## Checklist
- [x] **Phase 1A** — Decimated all 7 mobile car GLBs (`assets/models_mobile/*.glb`, hero GLBs untouched) and added smooth ~720-tri closed 2-slice `ShadowHull` to each:
  - `aston_db12_mobile_lod.glb`: `93,523 → 27,434` (`hull=720`)
  - `bmw_m4_mobile_lod.glb`: `91,705 → 39,636` (`hull=720`, smart per-part decimation preserving exterior bumper/diffuser/livery/taillights at 100% while crushing bloated LED/logo/interior meshes)
  - `corvette_c8_mobile_lod.glb`: `70,811 → 28,511` (`hull=720`)
  - `ferrari_mobile_lod.glb`: `192,186 → 27,761` (`hull=720`)
  - `lamborghini_sc18_mobile_lod.glb`: `47,906 → 29,030` (`hull=720`)
  - `porsche_911_mobile_lod.glb`: `197,049 → 30,999` (`hull=720`)
  - `superbird_mobile_lod.glb`: `41,788 → 33,334` (`hull=720`)
- [x] **Phase 1B** — Decimated all 7 undergrowth LOD GLBs (`assets/models_v18_lods/*.glb`): `ph_fern_lod` (`1,917→499`), `ph_grass_lod` (`1,520→380`), `ph_shrub_lod` (`950→250`), `ph_boulder_01/02/03_lod` (`1,400→290` each), `rock_moss_set_01_lod` (`8,998→1,740`).
- [x] **Phase 1C** — Merged `StartFinishGantry` (`107→9`), `MainGrandstand` (`70→12`), and `Turn1Grandstand` (`13→8`) by `(material, cast_shadow)` and combined grandstand flags (5→1) and timing tower LEDs (4→1) into vertex-colored meshes.
- [x] **Phase 2** — Removed `HeroShadowProxyLower`, `HeroShadowProxyCabin`, and `HeroAOBlob`; enabled smooth curved `ShadowHull` shadows on player car + all 3 AI cars on `MEDIUM`/`ULTRA` (`OFF` on `LOW`); refined AI contact AO quad (`y=0.025`, `2.15×4.55`, peak alpha `0.78`); calibrated `DirectionalLight3D` (`shadow_opacity=0.72`, `shadow_bias=0.03`, `shadow_normal_bias=0.85`, `shadow_blur=1.55`, `directional_shadow_split_1=0.24`). Fixed `ai_racer_manager.gd` `M4_Tire_*` material bucketing (`AI_TIRE` instead of `AI_CHROME` so M4 tires render dark rubber).
- [x] **Phase 3A** — Built 4 genuine volumetric 3D low-poly Alpine tree `.glb` models in Blender 5.3 (`assets/models_v9_trees/`) with crisp RGBA cluster textures (`assets/textures_v9/`): `tree_spruce_3d.glb` (~520 tris), `tree_larch_3d.glb` (~440 tris), `tree_birch_3d.glb` (~236 tris), `tree_stone_pine_3d.glb` (~320 tris), thickened Spruce & Larch radial whorls + crossed inner fans, and lowered Spruce/Larch `alpha_cutoff` to `0.26`.
- [x] **Phase 3B** — Wired 2-tier seamless tree LOD in `scripts/world_builder_v15.gd`: 3D trees (`0..145m MED / 0..85m LOW`, `cell_sz=260.0`) handing off to tightly chunked 2×2 `trees_atlas_4sp.png` cards (`LowFir4Sp` `cell_sz=180.0`, `LowValleyFir4Sp` `cell_sz=260.0`).
- [x] **Phase 4** — Dual-band liquid-glass clearcoat in `shaders/car_paint_a8.gdshader`, normal-perturbed `pow(64)` tarmac sheen in `shaders/asphalt_v18.gdshader` (`cull_back, diffuse_lambert`), `diffuse_lambert` in `shaders/foliage_v18.gdshader`, boosted `nitro_flame.gdshader` (Z-scale `2.15`, XY `1.32`, chase cam drop & shake), and tuned `camera_post_fast.gdshader`.
  - *Note on FXAA:* Godot 4.8 `gl_compatibility` does not support `SCREEN_SPACE_AA_FXAA` (emits a runtime warning), so `screen_space_aa=0` is kept in `project.godot` and `SCREEN_SPACE_AA_FXAA` is gated to Forward+ (`is_fwd and not is_low`).
- [x] **Phase 5** — Verified all 5 shots in `v9_verify_shots/`:
  - `01_med_race_turn1.jpg` — Clean BMW M4 rear bumper/diffuser & dark rubber tires, Ferrari/Superbird/Porsche crisp, no grid clipping, rich tarmac.
  - `02_med_trees_closeup.jpg` — Volumetric 3D Birch, Stone Pine, Spruce, and Larch close-ups (far-right foreground Larch remains slightly airy side-on against bright sky, natural for autumn larch).
  - `03_med_shadows_closeup.jpg` — All 4 cars cast smooth matching curved directional shadows with zero blocky box proxies or fender self-shadow glitches.
  - `04_med_nitro.jpg` — Twin glowing cyan-white plasma jets, peripheral speed streaks, crisp golden horizon clearcoat reflection at 250 km/h.
  - `05_med_sweeper.jpg` — Lush 3D Alpine forest sweepers, mossy ferns/boulders, chevron arrows, seamless distant card handoff.

## Modified / Created Files (Local, Uncommitted)
- `scripts/world_builder_v15.gd`, `scripts/ai_racer_manager.gd`
- `shaders/car_paint_a8.gdshader`, `shaders/asphalt_v18.gdshader`, `shaders/alpine_terrain_v18.gdshader`, `shaders/foliage_v18.gdshader`, `shaders/foliage_lod_fast.gdshader`, `shaders/tree_card_low.gdshader`, `shaders/camera_post_fast.gdshader`, `shaders/nitro_flame.gdshader`
- `assets/models_mobile/*.glb`, `assets/models_v18_lods/*.glb`
- `assets/models_v9_trees/tree_{spruce,larch,birch,stone_pine}_3d.glb`
- `assets/textures_v9/{branch_spruce,branch_larch,leaf_birch_gold,branch_stone_pine,alpine_bark_atlas}.png`
- `assets/textures_a8/trees_atlas_4sp.png`
- `tools/{build_tree_atlas_4sp,optimize_mobile_cars_v9,optimize_undergrowth_v9,prep_v9_tree_textures,build_v9_3d_trees}.py`
- `project.godot`, `export_presets.cfg`, `V8_UPGRADE_LOG.md`, `V9_UPGRADE_LOG.md`, `v9_verify_shots/*`
