# game-maker

A skill for **Claude Code** that helps it make better video games in **Godot**: story, cutscenes, physics, characters, look, sound and testing. It comes with Godot scripts that stop people from walking through tables, walls and each other, and a checker that proves it.

![Top: characters moved along a line go through the table and each other. Bottom: the same meeting with this skill.](docs/before-after.jpg)

*Top: the usual way, characters slid along a line. Bottom: the same meeting made with `cutscene.gd`.*

![The demo street: flat boxes, real materials, glow, and the finished picture](docs/look.jpg)

*Same street, same drive: before, step 2, step 4 and step 6 of `godot/look`. Runs live, 7.8 ms per picture at 1080p on an RTX 4060 laptop.*

## Install

```bash
git clone https://github.com/youssef-110/game-maker-skill.git ~/.claude/skills/game-maker
```

Windows (PowerShell):

```powershell
git clone https://github.com/youssef-110/game-maker-skill.git "$HOME\.claude\skills\game-maker"
```

Start a new Claude Code session. It loads by itself when you work on a game, or type `/game-maker`.

## What is inside

| Part | What it does |
|---|---|
| `SKILL.md` | The order of work, what "done" means, and where to look for each job |
| `references/` | Short guides: story, cutscenes, physics, look and sound, testing, and which Godot add-on is worth it |
| `godot/cutscene.gd` | Runs a cutscene as code. People really walk, go round things and each other, the camera stays out of walls, and skipping ends exactly like watching |
| `godot/clip_check.gd`, `clip_run.gd` | Measures a scene every tick: somebody inside a person, a thing or their own body, jumps, floating, sliding feet, camera in a wall |
| `godot/foot_plant.gd` | Feet stay where they stand, also on slopes |
| `godot/mover.gd` | Player movement: quick start and stop, late and early jumps, stairs, pushing crates |
| `godot/film.gd` | One sheet of pictures of a scene, so Claude can look at its own work |
| `godot/look/` | Realistic graphics in six steps you can switch: thousands of copies, real materials, mirror in a wet road, glow, light in fog, colour and lens. Open `street.tscn` and press 0-6 |
| `references/crew.md` | The crew: which tool does which job (picture, 3D, music, world, effects, sprites, browser game), when helpers pay off, and how to brief them. Claude picks by itself |
| `tools/toolbox.py` | Fetches the tools a job needs into `~/game-tools`: fixed versions, checked by checksum, never twice |
| `tools/make.py` | Pictures, picture to 3D model, and music on your own NVIDIA card (8 GB), free and without an account |
| `library/` | Guides from two other open-source skills, see Credits |

## The toolbox

```bash
python tools/toolbox.py                    # what is here, how big
python tools/toolbox.py get terrain3d      # fetch one
python tools/make.py picture "old rusty street lamp, plain light grey background" lamp.png
python tools/make.py model lamp.png lamp.glb
python tools/make.py music "slow sad piano, soft strings" theme.flac --seconds 60
```

Nothing is downloaded by the installation. The makers need about 31 GB (ComfyUI, FLUX.2 klein 4B, TRELLIS.2, ACE-Step 1.5) and an NVIDIA card. `toolbox.py` brings the Windows package of ComfyUI; on Linux clone ComfyUI v0.50.0 to `~/game-tools/apps/comfyui/ComfyUI` and install its requirements. The small tools need about 1 GB.

## Use the scripts without Claude

Copy `godot/` into your project as `addons/game_maker/`, import once, then:

```bash
godot --headless --path . --fixed-fps 60 -s res://addons/game_maker/clip_run.gd -- res://scenes/intro.tscn
```

People must be in the group `actor`, and the scene's root needs a signal `finished`. Exit code 0 means clean, 1 means faults, 2 means it could not measure.

Self-tests:

```bash
godot --headless --path . --fixed-fps 60 -s res://addons/game_maker/test/run_tests.gd
godot --headless --path . --fixed-fps 60 -s res://addons/game_maker/test/mover_test.gd
godot --headless --path . -s res://addons/game_maker/look/look_test.gd
```

## Honest limits

- Tested on Godot 4.8 on Windows, in small test scenes with two characters. Written for 4.6 and newer, not tried on older versions.
- `look/` needs the Forward+ renderer. It is one street at night in the rain; a free camera or a sunny day needs more models and other light.
- The checker uses one box per bone. It does not measure cloth, hair, fingers or faces.
- Handshakes, hugs and voice playback in cutscenes are described but not covered by the tests.
- Most add-ons in `references/repos.md` were compared by reading; the ones that were run are marked.
- `make.py picture` was run on an RTX 4060 laptop (82 seconds with starting up). `model` and `music` were run to the end on an NVIDIA GB10 with Linux: about a minute for a dog with 160,000 faces that is right from all sides, and 40 seconds of piano and strings. On an 8 GB card with Windows these two were only checked up to the start.
- Material Maker's command line crashed on Windows, and Blockbench and the live link to Blender were not tried.
- A clean check means nobody goes through anything. It does not mean the scene is good.

## Credits

- `tools/` only downloads other projects from their own pages, it does not contain them. Each keeps its licence, named in `tools/toolbox.json`; Blockbench, ComfyUI and mcp-for-blender are GPL-3.0.
- The crew's checklists come from [Claude-Code-Game-Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) and [godogen](https://github.com/htdt/godogen), both MIT.
- `library/godot/`: [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills), MIT. Text only, `SKILL.md` files renamed to `GUIDE.md`.
- `library/look/`: [Serion89/gamedev](https://github.com/Serion89/gamedev), MIT. Text only.
- Textures in `godot/look/tex`: [Poly Haven](https://polyhaven.com), CC0. Lettering on the signs: Dela Gothic One (OFL).
- Test characters: [Quaternius](https://quaternius.com), CC0.

Not connected to the GameMaker engine or to the Godot Foundation.

## License

MIT, see [LICENSE](LICENSE). The two folders in `library/` keep their own licence files.
