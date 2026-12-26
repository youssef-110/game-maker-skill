# game-maker

A skill for **Claude Code** that helps it make better video games in **Godot**: story, cutscenes, physics, characters, look, sound and testing. It comes with Godot scripts that stop people from walking through tables, walls and each other, and a checker that proves it.

![Top: characters moved along a line go through the table and each other. Bottom: the same meeting with this skill.](docs/before-after.jpg)

*Top: the usual way, characters slid along a line. Bottom: the same meeting made with `cutscene.gd`.*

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
| `library/` | Guides from two other open-source skills, see Credits |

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
```

## Honest limits

- Tested on Godot 4.8 on Windows, in small test scenes with two characters. Written for 4.6 and newer, not tried on older versions.
- The checker uses one box per bone. It does not measure cloth, hair, fingers or faces.
- Handshakes, hugs and voice playback in cutscenes are described but not covered by the tests.
- The add-ons in `references/repos.md` were compared by reading, not by running them.
- A clean check means nobody goes through anything. It does not mean the scene is good.

## Credits

- `library/godot/`: [EL4CTEO/godot-skills](https://github.com/EL4CTEO/godot-skills), MIT. Text only, `SKILL.md` files renamed to `GUIDE.md`.
- `library/look/`: [Serion89/gamedev](https://github.com/Serion89/gamedev), MIT. Text only.
- Test characters: [Quaternius](https://quaternius.com), CC0.

Not connected to the GameMaker engine or to the Godot Foundation.

## License

MIT, see [LICENSE](LICENSE). The two folders in `library/` keep their own licence files.
