# Apex Pass Clean Reboot — Stage 1 Log (`asphalt-reboot` branch)

## Overview
Clean modular `.tscn` reboot built under `reboot/` (leaving all legacy scripts/assets untouched, restoring untouched `assets/models_mobile/` from `HEAD`). Uses **untouched high-detail Hero GLBs**, existing `scripts/race_audio.gd`, `scripts/mobile_controls.gd` (`assets/textures_v16/`), and `scripts/gt_database.gd` / `scripts/gt_profile.gd` metadata.

## Step 1 — Renderer Probe (`1280×720`, `vsync_mode=0`, Intel HD Graphics 630)
| Renderer | Driver | Empty Probe FPS | Frame Time | Notes |
| :--- | :--- | :--- | :--- | :--- |
| **`mobile` (Vulkan 1.3.215)** *(selected)* | `vulkan` | **146.7 FPS** | 6.82 ms | Clean init, zero driver crashes/warnings; enables real `ReflectionProbe`, `TONE_MAPPER_AGX`, HDR selective glow & `SCREEN_SPACE_AA_FXAA`. |
| `gl_compatibility` (ANGLE D3D11) | `opengl3_angle` | 270.6 FPS | 3.70 ms | Faster on empty scene, but lacks native Vulkan `ReflectionProbe` fidelity & `SCREEN_SPACE_AA_FXAA` (and adds ANGLE GL-to-D3D11 translation). |

`project.godot` updated to:
- `renderer/rendering_method="mobile"` & `renderer/rendering_method.mobile="mobile"`
- `display/window/vsync/vsync_mode=0` (VSync toggle exposed in Garage Settings)
- `textures/vram_compression/import_etc2_astc=true`
- `lights_and_shadows/directional_shadow/size=2048`, `soft_shadow_filter_quality=1`, `positional_shadow/atlas_size=0`
- `run/main_scene="res://reboot/scenes/garage_main.tscn"`
- Autoload: `GameState="*res://reboot/scripts/game_state.gd"`

## Stage 1 Benchmarks (Godot 4.8, Vulkan `mobile`, `1280×720`, `vsync_mode=0`, Intel HD Graphics 630)
| Scene | FPS | Frame Time (ms) | `process_ms` / `physics_ms` | Draw Calls | Primitives | VRAM (MB) |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`GARAGE_HOME` (Porsche 911 4S Hero)** | **49.0 FPS** | **20.42 ms** | `22.21` / `0.63` | **150** | **946.0K** | **410.5 MB** |
| **`SANDBOX_DRIVE_NITRO` (Porsche 911 4S Hero)** | **89.0 FPS** | **11.23 ms** | `154.10`* / `5.03` | **130** | **952.1K** | **819.2 MB** |

*\*Note: Godot's `TIME_PROCESS` monitor reports peak spike/init cost after scene transition in this test script; steady per-frame wall-clock time averaged `11.23 ms` (`89.0 FPS`) across 70 frames (`87 FPS | 11.45 ms` shown live on the HUD).*

### Car vs. World Breakdown (`track_sandbox.tscn`)
- **Track Only:** **`5` surfaces** (`RoadRibbon`, `Curbs`, `Guardrails`, `GuardrailPosts`, `GroundApron`) | **`9,360` tris** (way under the `<= 65` draw-call target!).
- **Player Car (Untouched Hero Porsche):** `52` batched surfaces | `477,147` tris (rendered twice with `SHADOW_ORTHOGONAL` = `952.1K` prims).
- **Round-trip verified:** Garage → 7-car switcher cycle → Sandbox Drive → Garage with **0** script, shader, or runtime errors.

## Honest Notes
- **Why `GARAGE_HOME` is `49.0 FPS` instead of `60+`:** The untouched Hero Porsche alone is `477,145` tris × 2 (main + shadow pass = `946.0K` prims), whereas the hangar bay itself is only ~8 draw calls. All other Hero models in the roster are significantly lighter (`73K–351K` tris). Adding a lightweight shadow-only proxy (or using the untouched lighter Hero cars / `gl_compatibility` option) will push `GARAGE_HOME` easily above 60–90+ FPS in a future stage without touching exterior bodywork.
- **Physical Android phone:** Stage 1 metrics above are measured on Intel HD 630 PC (Vulkan 1.3.215). Testing on a physical 4 GB RAM Android phone is still pending.
- **VRAM note:** `819.2 MB` peak in the verification run reflects all 7 untouched high-res Hero GLBs cached inside `GameState._scene_cache` after cycling the entire garage before entering the track. Evicting unmounted showroom GLBs on scene switch will keep mobile RAM/VRAM very lean.

## Untouched Hero Car Roster Audit (`assets/`)
| Car ID | Path | Tris | Raw Surfs | Batched Surfs | Wheels |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `porsche` | `assets/models_porsche/porsche_911_hero.glb` | 477,145 | 81 | 52 | `Wheel_FL/FR/RL/RR` |
| `ferrari` | `assets/models_v11/ferrari_hero_v11.glb` | 351,138 | 70 | — | `Wheel_FL/FR/RL/RR` |
| `db12` | `assets/models_db12/aston_db12_hero.glb` | 246,483 | 39 | 33 | `Wheel_FL/FR/RL/RR` |
| `m4` | `assets/models_m4/bmw_m4_hero.glb` | 197,469 | 36 | 35 | `Wheel_FL/FR/RL/RR` |
| `sc18` | `assets/models_sc18/lamborghini_sc18_hero.glb` | 167,539 | 86 | 34 | `Wheel_FL/FR/RL/RR` |
| `corvette` | `assets/models_corvette/corvette_c8_hero.glb` | 162,388 | 71 | 56 | `Wheel_FL/FR/RL/RR` |
| `superbird` | `assets/models_superbird/superbird_hero.glb` | 73,646 | 318 | 51 | `Wheel_FL/FR/RL/RR` |

## Modular File Tree (`reboot/`)
- `reboot/scenes/garage_main.tscn` — Hangar bay, `ReflectionProbe`, studio lightbars, turntable, orbit cam, `TONE_MAPPER_AGX` + selective glow
- `reboot/scenes/garage_ui.tscn` — *Asphalt 8*-style skewed UI, class badge, animated stat bars, car pips, Settings popup, glowing `RACE` CTA
- `reboot/scenes/track_sandbox.tscn` — Bare 16m × ~1.9 km closed circuit, golden-hour sky (`sky_v11.gdshader`), `SHADOW_ORTHOGONAL` sun
- `reboot/scenes/player_car.tscn` — Reusable arcade vehicle wrapper (Hero car + wheels + suspension tilt + `RaceAudio` + twin nitro plumes)
- `reboot/scenes/sandbox_hud.tscn` — Skewed speedometer, gear, nitro bar, `CAM`/`GARAGE` buttons, live FPS/ms/draw/prim readout
- `reboot/scripts/{game_state,garage_controller,garage_ui,arcade_car,track_sandbox,sandbox_hud}.gd`
- `reboot/shaders/{showroom_floor,clean_car_paint,sandbox_asphalt}.gdshader`

## Verification Screenshots (`reboot_shots/`)
- `01_garage_home.jpg` — Racing Yellow Porsche 911 4S framed cleanly beside skewed car card, real studio lightbar reflections, glowing cyan turntable ring
- `02_garage_car_switch.jpg` — Rosso Corsa Ferrari 458 Spider at front-3/4 angle (`56 FPS | 17.9 ms`), glowing red ring, animated stat bars
- `03_sandbox_drive.jpg` — Clean Stage 1 circuit at `87 FPS | 11.45 ms | draws=130`, metallic guardrails & posts, red/white curbs, dark weathered asphalt, GT3 wheel + HUD

---

## Garage Look-Dev & HDR Studio Lighting Overhaul (`asphalt-reboot`)

### What Changed
- **Removed `ReflectionProbe`** from `reboot/scenes/garage_main.tscn` and replaced with procedural linear HDR studio softbox dome (`reboot/shaders/studio_hdri_sky.gdshader`, `radiance_size = 512`, `AMBIENT_SOURCE_SKY` @ `0.35`, `REFLECTION_SOURCE_SKY`, `TONE_MAPPER_AGX` exposure `1.0`, white `4.5`, selective glow `hdr_threshold=1.35`, `intensity=0.35`, `bloom=0.08`).
- **Dual-Layer Paint Shader** (`reboot/shaders/clean_car_paint.gdshader`): 3-tone metallic flop, sub-pixel micro-flake modulation (`0.0` on solid enamels, `0.014` @ `1200x` on metallics), `CLEARCOAT = 1.0`, `CLEARCOAT_ROUGHNESS = 0.015`, `SPECULAR = 0.95`, **`EMISSION = vec3(0.0)`**.
- **Full Material Contrast Pass** (`reboot/scripts/game_state.gd`, shared by Garage & Driving Sandbox):
  - Crystal-clear headlight/projector glass (`glass_clear`, `projector_glass`, `light_glass`) with `DEPTH_DRAW_DISABLED` & `CULL_BACK`
  - Translucent ruby outer taillight glass (`red_glas`, `taillight_clear`)
  - Mirror-dark obsidian cabin glass (`glass`, `window`, `windshield`) with `DEPTH_DRAW_DISABLED` & `CULL_BACK` (eliminated diagonal z-fighting hatching on Porsche/Ferrari!)
  - Solid glowing ruby taillight emitters (`3.6x`) & crisp cool-white headlight/DRL LEDs (`3.2x`); tamed DB12 `LightA` `7.8x` glTF emissive bleed (`emission_enabled=false` on DB12)
  - Bright machined alloy rims/chrome (`metallic=0.92, roughness=0.14`), brushed steel rotors, glossy painted calipers, deep matte rubber tires (`roughness=0.86`), and satin-dark carbon/grilles/trim (`roughness=0.34`)
- **Heroic 34° Telephoto Framing & 2-Light Studio Rig** (`reboot/scripts/garage_controller.gd`, `garage_main.tscn`): `fov=34.0°`, height `~1.20m`, `dist=6.35m`, front-3/4 angle (`145°`), shadowless warm key (`1.15`) + cool-cyan rim (`0.95`), tight dual-layer studio contact shadow (chassis penumbra + 4 tire contact pads), sleek obsidian-graphite satin-gloss floor (`showroom_floor.gdshader`, roughness `0.18..0.28`).

### Verified Garage Beauty Benchmarks (`1280×720`, Godot 4.8, Vulkan `mobile`, `vsync_mode=0`, Intel HD Graphics 630)
| Hero Car | FPS | Frame Time | Draw Calls | Primitives | VRAM (MB) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`beauty_01_porsche` (911 Carrera 4S)** | **75.6 FPS** | **13.23 ms** | **122** | **483.4K** | **171.4 MB** |
| **`beauty_02_ferrari` (458 Spider)** | **82.1 FPS** | **12.18 ms** | **110** | **357.4K** | **197.3 MB** |
| **`beauty_03_dark_car` (Aston DB12 Coupe)** | **78.0 FPS** | **12.82 ms** | **88** | **252.8K** | **230.6 MB** |

- **Godot Errors / Warnings:** **0**
- **Beauty Shots Verified (`reboot_shots/`):**
  - `beauty_01_porsche.jpg` — Silky liquid Racing Yellow clearcoat, zero speckles, crystal-clear projector headlights, smooth obsidian glass, bright machined alloys & yellow calipers
  - `beauty_02_ferrari.jpg` — Deep glossy Rosso Corsa clearcoat, zero blown-out hood blob, crisp studio lightbar ribbon, smooth windshield, glowing LED blades
  - `beauty_03_dark_car.jpg` — Deep British Racing Emerald Metallic clearcoat, crystal matrix headlights (pink/salmon bleed eliminated), gleaming forged rims & chrome grille, tan interior visible through dark glass
