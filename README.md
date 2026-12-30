# Apex Pass (V15) — Godot 4.4 Alpine Racing Demo

A wet golden-hour Pacific Northwest / North Cascades alpine pass racing demo built in **Godot 4.4.1**, featuring a remodeled **Ferrari 458 Spider** on a complete **4.07 km closed racing circuit (*Serpent's Clover*)** with both **Ultra (`Forward+` Vulkan)** and **4 GB RAM Mobile (`GL Compatibility`)** presets.

## Highlights
- **4.07 km Closed Circuit (*Serpent's Clover*):** Non-intersecting periodic spline (`~93 m` min self-clearance, `~7.0%` max grade, `±4°` banking), 3-lap race progression with 4-sector anti-cheat checkpoints, wet checkered Start/Finish line, steel lattice truss gantry (`APEX PASS`), outside-of-corner chevron boards, solid left granite curb + sunken dark creek, and closed 3D steel W-beam right guardrail.
- **Dual Quality Presets:**
  - **Ultra (`Forward+` Vulkan):** 351K-poly Ferrari 458 Spider, 2K/4K PBR + sky textures, 6-step POM asphalt with 3-layer animated raindrops, SSR, SSAO, SSIL, volumetric fog, and far DoF (`1050 m`).
  - **4 GB RAM Mobile (`GL Compatibility`):** 152K-poly LOD keeping the **car `body`, LEDs, hex grills, and `APEX • 458` plate at 100% full detail**, `4.5 MB` of 1K/2K textures, 2-split shadows, AgX tone mapping, and single-tap equirectangular storm-sky puddle reflections.
- **Race HUD & Minimap:** Glass-styled `LAP 1/3`, live lap timer & best lap, gear/speedometer, and live drawn minimap (`scripts/race_hud.gd`).
- **Dual Cars (switch anytime with `V`):**
  - **Porsche 911 Carrera 4S (Racing Yellow, AWD):** Punchy acceleration, crisp continuous ruby rear lightbar, carbon wing/decklid slats, heat-blued quad exhausts, drilled rotors, and controlled tail-happy `±32°` drifts.
  - **Ferrari 458 Spider (Verde Ermes, RWD):** Slightly higher top speed, segmented 3D ruby LED halo pods, perforated hex aluminum grills, triple chrome exhausts, and looser sweeping `±38°` drift slides.
- **Mobile Touch Controls (`T` to toggle):** Compact view-preserving GT3 perforated-leather **Steering Wheel** (`±95°` drag, multi-touch safe), brushed billet-aluminum **Brake & Gas Pedals**, and machined **`DRIFT`** paddle tucked cleanly beneath the speedometer.
- **Real Drift Physics, Skid Marks & Smoke/Dust:** Separate `CarTiltPivot` handles yaw drift angle, body roll, squat/dive weight transfer, and soft curb/rail pushback. Up to `6,000` banked-road-aligned dual rear tire mark segments persist until the race ends or **`R`** resets, paired with cross-platform `CPUParticles3D` sunlit tire smoke & shoulder dust.
- **Anti-Shimmering / Mipmaps Enabled:** Full mipmap chains across all standalone textures (including all Porsche textures), 16× anisotropic filtering, debanding, `ALPHA_SCISSOR_THRESHOLD` foliage cutouts, and `fwidth(UV.x)` anti-aliased road lines.

## How to Run
1. Install **Godot 4.4.1** (standard build).
2. Open `project.godot` in Godot and wait ~20–30 seconds for Godot to rebuild `.godot/` on first import.
3. Run either preset:
   - **Ultra (`Forward+` Vulkan):**
     ```bash
     godot --path .
     ```
     *(Add `-- --show-controls` to display mobile touch controls on desktop immediately.)*
   - **4 GB RAM Mobile (`GL Compatibility`):**
     ```bash
     godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 -- --mobile
     ```
4. *(Optional screenshot capture script:)* `godot --path . --script res://scripts/capture_shots_v16.gd -- --mobile`

## Controls
- `W` / `S` or `↑` / `↓` (or Metal Gas/Brake pedals) — Throttle / Brake & Reverse
- `A` / `D` or `←` / `→` (or GT3 Steering Wheel drag) — Steer
- `Space` (or `DRIFT` paddle) — Handbrake / Drift
- `V` — Switch between **Porsche 911 Carrera 4S** and **Ferrari 458 Spider**
- `T` — Toggle Mobile Touch Controls (auto-enabled on mobile/touch)
- `1`–`6` — Chase, Rear Detail, Front 3/4, Vista, Curb & Wide cameras
- `7` — Full-circuit aerial overview
- `C` — Cycle cameras
- `H` — Toggle HUD
- `R` — Reset race & clear persistent skid marks

## Project Layout
- `project.godot` — Godot 4.4 project config (MSAA 4×, 16× anisotropy, debanding, 4K shadows)
- `scenes/main.tscn` — Main entry scene
- `scripts/world_builder_v15.gd` — Closed-circuit builder, mountain massifs, dual-car loader, AWD/RWD drift physics & race loop
- `scripts/mobile_controls.gd` — Multi-touch & mouse GT3 steering wheel + brushed metal pedals + `DRIFT` paddle
- `scripts/drift_fx.gd` — Persistent `MultiMesh` skid marks (`6,000` segments) + cross-platform `CPUParticles3D` smoke & dust
- `scripts/race_hud.gd` — Glass HUD, car/drift indicator & live circuit minimap
- `scripts/capture_shots_v16.gd` — Automated Ultra/Mobile verification harness for both cars & drift FX
- `shaders/` — Wet asphalt (Ultra & Mobile), mountain peaks, alpine terrain, foliage, seamless sky, car paint shaders, ruby LEDs, skid marks & post shaders
- `assets/` — Hero & Mobile LOD Porsche 911 & Ferrari 458 GLBs, 3 conifer species, nature scans, PBR textures, custom signage, metal pedal/wheel UI textures & sky panoramas
- `tools/` — Blender scripts used to remodel both cars and generate conifers
