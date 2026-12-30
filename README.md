# Apex Pass (V15) — Godot 4.4 Alpine Racing Demo

A wet golden-hour Pacific Northwest / North Cascades alpine pass racing demo built in **Godot 4.4.1**, featuring a remodeled **Ferrari 458 Spider** on a complete **4.07 km closed racing circuit (*Serpent's Clover*)** with both **Ultra (`Forward+` Vulkan)** and **4 GB RAM Mobile (`GL Compatibility`)** presets.

## Highlights
- **4.07 km Closed Circuit (*Serpent's Clover*):** Non-intersecting periodic spline (`~93 m` min self-clearance, `~7.0%` max grade, `±4°` banking), 3-lap race progression with 4-sector anti-cheat checkpoints, wet checkered Start/Finish line, steel lattice truss gantry (`APEX PASS`), outside-of-corner chevron boards, solid left granite curb + sunken dark creek, and closed 3D steel W-beam right guardrail.
- **Dual Quality Presets:**
  - **Ultra (`Forward+` Vulkan):** 351K-poly Ferrari 458 Spider, 2K/4K PBR + sky textures, 6-step POM asphalt with 3-layer animated raindrops, SSR, SSAO, SSIL, volumetric fog, and far DoF (`1050 m`).
  - **4 GB RAM Mobile (`GL Compatibility`):** 152K-poly LOD keeping the **car `body`, LEDs, hex grills, and `APEX • 458` plate at 100% full detail**, `4.5 MB` of 1K/2K textures, 2-split shadows, AgX tone mapping, and single-tap equirectangular storm-sky puddle reflections.
- **Race HUD & Minimap:** Glass-styled `LAP 1/3`, live lap timer & best lap, gear/speedometer, and live drawn minimap (`scripts/race_hud.gd`).
- **Anti-Shimmering / Mipmaps Enabled:** Full mipmap chains across all 118 standalone textures (`mipmaps/generate=true`), 16× anisotropic filtering, debanding, `ALPHA_SCISSOR_THRESHOLD` foliage cutouts, and `fwidth(UV.x)` anti-aliased road lines.

## How to Run
1. Install **Godot 4.4.1** (standard build).
2. Open `project.godot` in Godot and wait ~20–30 seconds for Godot to rebuild `.godot/` on first import.
3. Run either preset:
   - **Ultra (`Forward+` Vulkan):**
     ```bash
     godot --path .
     ```
   - **4 GB RAM Mobile (`GL Compatibility`):**
     ```bash
     godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 -- --mobile
     ```
4. *(Optional screenshot capture script:)* `godot --path . --script res://scripts/capture_shots_v15.gd -- --mobile`

## Controls
- `W` / `S` or `↑` / `↓` — Throttle / Brake & Reverse
- `A` / `D` or `←` / `→` — Steer
- `1`–`6` — Chase, Rear Detail, Front 3/4, Vista, Curb & Wide cameras
- `7` — Full-circuit aerial overview
- `C` — Cycle cameras
- `H` — Toggle HUD
- `R` — Reset race to Start/Finish

## Project Layout
- `project.godot` — Godot 4.4 project config (MSAA 4×, 16× anisotropy, debanding, 4K shadows)
- `scenes/main.tscn` — Main entry scene
- `scripts/world_builder_v15.gd` — Complete closed-circuit builder, mountain massifs, gantry, race logic & dual-preset switcher
- `scripts/race_hud.gd` — Minimal glass HUD & live circuit minimap
- `scripts/capture_shots_v15.gd` — Automated Ultra/Mobile screenshot harness (`--batch=a|b`, `--only=...`)
- `shaders/` — Wet asphalt (Ultra & Mobile), mountain peaks, alpine terrain, foliage, seamless sky, car paint rain clearcoat, ruby LEDs, water & post shaders
- `assets/` — Hero & Mobile LOD Ferrari GLBs, 3 conifer species, boulders/ferns/shrubs/grass, PBR textures, custom signage & sky panoramas
- `tools/` — Blender scripts used to remodel the Ferrari rear end and generate conifers
