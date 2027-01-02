# Asset Toolchain Audit, Portable Install & CLI Smoke Test

**Date:** 2027-01-02  
**Game Edits Made:** **NONE** (zero game scenes, scripts, shaders, `project.godot`, or active game assets modified).  
**Install Root (Outside `res://` & Git):** `D:\dev_tools\` (temp ZIPs cleaned from `%TEMP%` after extraction).

---

## 1. Verified Toolchain Manifest

| Tool Name | Status | Exact Version | Exact Absolute Executable Path | CLI Automation Ready | Smoke Test Result |
|---|---|---|---|---|---|
| **Blender** | `ALREADY INSTALLED` | `5.3.1` (`2026-12-08`) | `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` | **`YES`** | Passed (`--background --python-expr` printed `BLENDER_OK 5.3.1`, exit `0`). |
| **Bob** (`Bndrwe/bob`) | `DOWNLOADED` | `v2.0` (`bob-windows-x86_64.exe`, `1.49 MB`) | `D:\dev_tools\bob\bob.exe` | **`YES`** | Passed (`bob spec` exit `0`, 30 lines; `bob eval` exported `3,456`-byte watertight GLB, `F=26 WT=ok`, exit `0`). Skipped `bob-gpu` and `bob-fbx`. |
| **Material Maker** (`RodZill4/material-maker`) | `DOWNLOADED` | `1.8` (bundled Godot `4.7.2`) | `D:\dev_tools\MaterialMaker\material_maker_1_8_windows\material_maker.exe` | **`NEEDS FALLBACK`** | Portable ZIP extracted cleanly (`104.54 MB` ZIP → `157 MB` EXE). **CLI `--export-material` exited `-1073741819` (`0xC0000005`)** after printing `Cannot open user://export_targets` across all 3 tests: default Vulkan Forward+ (`--target Godot` on `3d_shapes.ptex`), Vulkan Forward+ (`--target "Godot 4"` on `beehive.ptex`), and `--rendering-driver opengl3` (auto-switched to ANGLE). Open GUI once to initialize `user://export_targets` or use Blender/Pillow/Poly Haven for automated headless PBR generation. |
| **TreeIt** (Evolved Software) | `DOWNLOADED` | `20-12-2026` | `D:\dev_tools\TreeIt\Tree It\Tree It.exe` | **`GUI ONLY`** | Portable ZIP (`350.91 MB`) downloaded via `curl.exe -C -` and extracted cleanly. Helper EXEs also present: `Texture Atlas.exe` (`7.80 MB`), `Sys\Tree It\ObjectConvert.exe` (`9.57 MB`). Desktop GUI tool; not run headlessly. |

---

## 2. Notes & Caveats
- **Zero Git / Godot pollution:** Nothing installed inside `D:\apex-pass-main\apex-pass-main\`.
- **Bob PATH note:** Bob lives at `D:\dev_tools\bob\bob.exe` (call by absolute path or add `D:\dev_tools\bob` to user `PATH` if you want bare `bob` commands in future terminals).
- **Material Maker CLI fallback:** Because Material Maker 1.8 uses Godot 4.7.2 and crashed (`0xC0000005`) before writing output files in headless/automated CLI export on Intel HD Graphics 630 (both Vulkan Forward+ and ANGLE GLES3), keep **GUI export** for custom `.ptex` graphs and use **Poly Haven CC0 / Pillow / Blender procedural baking** for reliable headless CLI PBR pipelines.
- **Disk usage check:** `D:\dev_tools\` total = **`631.13 MB`** | Free space remaining: **`D:\` `30.23 GB`**, **`C:\` `13.09 GB`**.
