# Pass 08A — Hero *Asphalt 8* Tunnel Kit (Bob v2.0 + Blender 5.3.1) & Explosive 3-Layer Nitro

**Date:** 2027-01-02  
**Branch:** `asphalt-reboot`  
**Hardware Tested:** Intel(R) HD Graphics 630 (`Vulkan 1.3.215 - Forward Mobile`, `1280×720`, `vsync_mode=0` for uncapped benchmark; `vsync_mode=1` preserved in `project.godot`)  
**Strict Scope:** Touched **ONLY** `tools/bob/`, `tools/build_a8_tunnel_bay.py`, `tools/generate_pass08a_textures.py`, `reboot/assets/models/tunnel/`, `reboot/assets/textures/props/tunnel_*`, tunnel assembly/exit bloom in `reboot/scripts/track_sandbox.gd`, tunnel-range light pools in `reboot/shaders/sandbox_asphalt.gdshader`, and nitro FX in `reboot/scripts/arcade_car.gd` & `reboot/shaders/nitro_flame.gdshader`. **Zero** changes to Garage, cars/paint, outdoor terrain/hills, skybox, suspension bridge, gantry, grandstand, or controls. Did **NOT** invoke `material_maker.exe` headlessly.

---

## 1. Benchmark Results (Uncapped `vsync_mode=0`)

| View | Budget | Final FPS | Frame Time (ms) | Draw Calls | Primitives | VRAM (MB) | Status |
|---|---|---:|---:|---:|---:|---:|---|
| `GARAGE_HOME_PORSCHE` (untouched) | — | **89.7 FPS** | 11.15 ms | 114 | 480.9K | 115.2 MB | PASS |
| `TRACK_TUNNEL_NITRO` (Porsche 911, 317 km/h) | `>= 68 FPS` (`<= 14.7 ms`) | **71.7 FPS** | 13.94 ms | 131 | 540.2K | 153.1 MB | PASS |
| `TRACK_TUNNEL_EXIT_APPROACH` (45 m to exit) | — | **83.6 FPS** | 11.95 ms | 128 | 505.5K | 153.1 MB | PASS |

### Draw-Call & Geometry Split
- **Player Car (Porsche 911 4S untouched Hero GLB):** `75` surfaces (includes 2 tire speed-wisp quads) | `477,959` tris
- **Entire 154 m Curved Tunnel + ALL Bob Props + Portals + Signs + Exit Bloom:** **`9` draw calls** (budget **`<= 10`**!) | `35,688` tris
- **Peak VRAM:** **`153.1 MB`** (budget **`<= 175 MB`**)
- **Godot Console Errors / Warnings:** **0**

---

## 2. Bob v2.0 Mechanical Sub-Props (`D:\dev_tools\bob\bob.exe`, `tools/bob/`)

All 4 scripts exported cleanly with **`WT=ok`** (watertight, zero leaks):

| Script | Exported GLB | Faces | Watertight | Size |
|---|---|---:|---|---:|
| `tunnel_jet_fan.pipe` | `tools/bob/out/tunnel_jet_fan.glb` | `F=379` | `WT=ok` | 24,996 B |
| `tunnel_exit_door.pipe` | `tools/bob/out/tunnel_exit_door.glb` | `F=121` | `WT=ok` | 11,448 B |
| `tunnel_light_housing.pipe` | `tools/bob/out/tunnel_light_housing.glb` | `F=156` | `WT=ok` | 14,912 B |
| `tunnel_wall_bracket_pipe.pipe` | `tools/bob/out/tunnel_wall_bracket_pipe.glb` | `F=134` | `WT=ok` | 11,116 B |

---

## 3. Blender 5.3.1 Modular Tunnel Assembly (`tools/build_a8_tunnel_bay.py`)

- **`reboot/assets/models/tunnel/tunnel_bay_14m.glb`** (`2,752 tris`, `203.9 KB`, `6` material slots): chamfered box-vault, rafters, **raised `0.95 m` red/white diagonal hazard walkways**, **yellow/black horizontal wall safety stripe + lower exhaust grime band**, galvanized steel handrails + stanchions, `4` Bob wall conduit brackets + twin steel pipes, `3` Bob beveled LED light housings + warm-white diffuser tubes, and aggressive baked vertex lighting (`Col`: `0.14–0.24` moody troughs vs. `0.95–1.18` warm lamp cones).
- **`reboot/assets/models/tunnel/tunnel_bay_14m_exit.glb`** (`4,458 tris`, `319.9 KB`, `7` material slots): alternate super-bay placed at indices `2, 5, 8` (every `42 m`) adding **twin Bob jet ventilation turbines** hanging from the ceiling + **Bob recessed emergency exit door** with glowing emerald-green **`EXIT`** sign box.
- **`reboot/assets/models/tunnel/tunnel_portal.glb`** (`96 tris`, `10.8 KB`, `2` slots): heavy chamfered concrete entrance/exit portal cap merged into the shared `concrete` & `dark` tunnel SurfaceTools (`0` extra draw calls!).

### Tunnel Textures Generated (`tools/generate_pass08a_textures.py`, all `compress/mode=2` + mipmaps)
- `reboot/assets/textures/props/tunnel_hazard_stripe.png`
- `reboot/assets/textures/props/tunnel_wall_band.png`
- `reboot/assets/textures/props/tunnel_sign_apex.png`
- `reboot/assets/textures/props/tunnel_exit_sign.png`

---

## 4. Issues Caught & Fixed During Verification
1. **Back-face culled hazard walkways & wall safety bands:** Initial export wound `hazard_stripe` and `wall_band` faces outward into the concrete wall, hiding both stripes completely. Flipped quad winding in `tools/build_a8_tunnel_bay.py` and set `cull_mode = CULL_DISABLED` on both materials so the `0.95 m` red/white diagonal walkways and yellow/black wall safety stripe pop boldly from every angle.
2. **Muted tunnel exit portal glow:** `StandardMaterial3D` ignores `emission` when `shading_mode = SHADING_MODE_UNSHADED`. Switched `_exit_bloom_mat` to additive HDR `albedo_color = Color(3.6, 3.3, 2.7, 0.96)` (fading smoothly to `0.0` within `24–56 m` of exit) so the exit mouth blazes sunlit white-gold against the moody tunnel interior.
3. **`64.1 → 71.7 FPS` tunnel optimization (`+7.6 FPS`):** Removed redundant PBR normal-map texture fetches from the thin `steel_dark` and `steel_rail` props (retaining metallic/roughness + baked vertex AO) and enabled `cull_back` on the inward-facing `Tunnel_concrete` vault.

---

## 5. Verification Screenshots (`build_shots/pass_08a_hero_tunnel_and_nitro/`)
- `01_tunnel_hero_nitro.jpg` *(vs. `02_ref_tunnel_interior.jpg` & `06_ref_nitro_and_speed_fx.jpg`)* — Bold `0.95 m` red/white diagonal hazard walkways, yellow/black wall safety stripe, steel handrails, Bob twin jet fans, conduit pipes, hanging `APEX PASS // EXIT 80M >>>` signs, rhythmic tarmac lamp pools, blazing HDR exit bloom, and 3-layer plasma nitro + rear tire air streaks at 317 km/h (`70 FPS` live HUD, `tunnel_draws=9`).
- `02_tunnel_prop_closeup.jpg` — Close-up of Bob twin flanged jet ventilation turbines, recessed emergency exit door + glowing green `EXIT` sign, beveled LED housings, wall conduit brackets, striped walkway, and light pools cast onto Pass 06A asphalt pebbles.
- `03_tunnel_portal_approach.jpg` *(vs. `01_ref_tunnel_entrance.jpg`)* — Heavy chamfered concrete entrance portal framing the moody dark interior, red/white walkways disappearing inside, and blazing twin plasma exhaust jets behind the Porsche 911.

---

## 6. Honest Notes
- **Nitro view-angle nuance:** From the angled 3/4 view (`03_tunnel_portal_approach.jpg`), the `2.8–3.6 m` electric-blue/cyan-white plasma plumes look razor-sharp and dramatic; straight down the axis (`01_tunnel_hero_nitro.jpg`), foreshortening makes the HDR white nozzle flare stand out more than the colored tail. Adding a subtle camera-facing side ribbon if desired can boost straight-behind tail readability further.
- **Mobile hardware caveat:** Benchmarked on Intel HD Graphics 630 PC (`Vulkan 1.3.215`, `1280×720`); real 4 GB RAM Android phone testing is still pending.
- **Minor cleanup note:** Godot scanned the 4 small source GLBs in `tools/bob/out/` during `--import`; dropping an empty `.gdignore` in `tools/` later will prevent Godot from importing dev-tool scratch outputs.
