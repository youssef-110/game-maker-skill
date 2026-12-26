# Which repo, which add-on

Rule: built in first, then own few lines, then an add-on. Each add-on is a promise to keep it working. Read its licence, its minimum Godot version and its last release; try it in a copy of the project; ask the user before running downloaded add-ons if the session does not allow it.
Facts from the repos' pages and files, 26 Dec 2026. **Only what [crew.md](crew.md) names and the rows marked "run here" were tried; the rest was compared by reading.**

## Often asked about
| Repo | Verdict |
|---|---|
| jrouwe/JoltPhysics | Very good, and **already inside Godot**. Install nothing, switch it on (see physics.md) |
| recastnavigation | Very good, and **already inside Godot**: NavigationRegion3D uses it. Install nothing |
| TokisanGames/Terrain3D (MIT, 1.1.0, Godot 4.5+) | Yes, for large outdoor worlds: sculpting, textures, distance levels, planting. Not for rooms or small arenas. **Run here** in Godot 4.8: 1 km from a height picture, height query, drawn (`toolbox.py get terrain3d`) |
| arendvw/voxeltools (MIT, last change 2022) | No: it is a plug-in for the design program Rhino. For worlds that can be dug use **Zylann/godot_voxel** (MIT, Godot 4.4.1+) |

## Worth it when the game needs it
| Need | Add-on |
|---|---|
| Branching conversations | Dialogue Manager 4 (MIT, 4.6+) |
| Gameplay camera with blends | Phantom Camera 0.12 (MIT). Cutscenes: use `cutscene.gd` |
| Enemies with many behaviours | LimboAI 1.9 (MIT, 4.8 only; 1.8 for older) |
| Scattering plants and rocks | ProtonScatter 4.2 (MIT), or Terrain3D's own planting |
| Sky with day and night | Sky3D 2.1 (licence unclear on GitHub: read it first) |
| Bodies that fight back when hit | godot-active-ragdoll 0.6 (MIT, small project): an example to learn from |
| Very natural walking | godot-motion-matching (MIT, two projects): needs hundreds of captured clips |
| Ocean | godot4-oceanfft (MIT) |
| Effects to start from | GODOT-VFX-LIBRARY, maneki-vfx (MIT) |
| Mouth movement | godot-baked-lipsync (MIT, small, Jan 2025) |
| Tests inside the editor | gdUnit4 6.2 (MIT) |
| Multiplayer with prediction | netfox (MIT) |
| Blender by script | EL4CTEO/blender-skills (MIT) |
| Layered hits, slashes, magic | Effekseer for Godot 1.80.7 (MIT). **Run here** in Godot 4.8: four sample effects played (`toolbox.py get effekseer-godot effekseer`) |

## The list "20 free repos for a game studio"
| Repo | Here |
|---|---|
| Claude-Code-Game-Studios, godogen | `studio`, `godogen`: to read. Godogen's own makers need 130 GB or paid services; `make.py` does pictures, 3D and music in about 27 GB instead |
| mcp-for-blender | `blender-mcp` (GPL-3.0). Runs any code inside Blender: only on this computer, and set `DISABLE_TELEMETRY=true` |
| unity-mcp | Not in the toolbox: needs Unity itself and its licence |
| three.js, Babylon.js, Phaser, Rapier | `web`. **Run here**: a small test of each |
| Jolt, Recast | Inside Godot; Recast for browsers is in `web`, **run here** |
| TRELLIS.2, ComfyUI, ACE-Step 1.5 | `models3d`, `comfyui`, `music` behind `make.py` |
| Material Maker | `material-maker`: window only. Its command line crashed here on Windows (1.8), with four ways of calling it |
| Pixelorama | `pixelorama`. **Run here** without a window, one picture: `Pixelorama.exe --headless --quit -- --export --spritesheet -o sheet.png a.png`. Given several loose pictures it exports only the first: join those with `ffmpeg -i frame_%d.png -vf tile=4x1 sheet.png` |
| Blockbench | `blockbench` (GPL-3.0): window only, not tried |
| Chatterbox | Not in the toolbox: voices are chosen by ear, see crew.md |

## Built in, no add-on
IK (`TwoBoneIK3D`, `FABRIK3D`, 4.6), `LookAtModifier3D`, `SpringBoneSimulator3D`, ragdolls (`PhysicalBoneSimulator3D`), `Trail3D` (4.8), area lights (4.7), `Tween.tween_await` (4.7), interface sounds in the theme (4.8).
