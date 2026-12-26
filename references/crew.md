# The crew: which tool does which job

One lead (you) and nine jobs. You pick the job and its tool yourself; the user is not asked which tool to use and does not have to name one. Use what the job needs, never the whole list.

## Get a tool
`python tools/toolbox.py` lists what is here, `get NAME` fetches what is missing (never twice, checked against a fixed checksum), `path NAME` prints where it is. Tools live once in `~/game-tools`, outside the games; `GAME_TOOLS` moves them. Up to 1 GB: fetch without asking. More: say the size and ask first.

## Jobs
"Sheet" is a role sheet in `<studio>/.claude/agents/NAME.md`, "recipe" one in `<studio>/.claude/skills/NAME/SKILL.md` (`path studio`). "Engine guide" and "asset recipe" are in `<godogen>/skills/` (`path godogen`).

| Job | First choice | When that is not enough | Checklist to read |
|---|---|---|---|
| **Story** | [story.md](story.md) | | sheet `narrative-director`, `writer` |
| **Rules, balance, levels** | a table of numbers in one file, a bot that plays it | | sheet `game-designer`, `level-designer`; recipe `balance-check` |
| **Pictures**: concept, sprite, texture, sign | `make.py picture` | one style: `--like first.png` | sheet `art-director` |
| **Picture to 3D**: prop, creature, statue | `make.py model`, then clean up in Blender | exact or moving parts (door, wheel, gun): Blender script | asset recipe `asset-gen/SKILL.md` |
| **3D by hand** | Blender without a window: `blender -b -P script.py` | user watches in an open Blender: `blender-mcp`. Blocky style: `blockbench` | sheet `technical-artist` |
| **Characters and animation** | [look.md](look.md), finished packs with a skeleton | own character: `make.py model`, skeleton in Blender | asset recipe `asset-gen/motion.md` (contact, held things) |
| **World** | rooms and streets: engine parts, [graphics.md](graphics.md) | hills, islands, open world: `terrain3d` | recipe `team-level` |
| **Materials** | Poly Haven (free, CC0) | special surface: `make.py picture`; by hand: `material-maker` | |
| **Movement, physics, paths** | [physics.md](physics.md): Jolt and Recast are inside Godot, switch them on | browser: Rapier and Recast in `web` | sheet `gameplay-programmer`, `ai-programmer` |
| **Effects**: hits, fire, magic | engine particles for smoke, dust, rain | layered hits, slashes, magic: `effekseer-godot`, samples in `effekseer` | recipe `team-combat` |
| **Pixel art** | `pixelorama` | | |
| **Sound** | recorded sounds (CC0) for steps, doors, hits | | sheet `sound-designer` |
| **Music** | `make.py music` | | sheet `audio-director` |
| **Voices** | real people | Chatterbox (MIT) or another local voice; let the user hear one line before all lines | |
| **Browser game** | `web`: Phaser for 2D, three.js for looks, Babylon.js for a full 3D engine | | engine guide `threejs.md`, `babylon.md`, `html.md` |
| **Testing** | [testing.md](testing.md), `clip_run.gd`, a bot | | sheet `qa-lead`, `performance-analyst` |

**The engine is chosen once.** An existing game keeps its engine. New: Godot for a game to download, `web` for one that opens from a link. Never two engines in one game. Unity only for a project that already is one: CoplayDev/unity-mcp (MIT) controls its editor, and needs the user's own Unity and licence. Not tested here.

**The studio sheets are checklists, not orders.** Read the one that fits, use its points, skip its questions, sign-offs, sprints and documents, and do not install its agents or hooks. [SKILL.md](../SKILL.md) and what the user said come first.

## Making things on the own graphics card
NVIDIA card with 8 GB. Free, no account, may be used in a game that is sold. The tool runs one job at a time and waits until 5 GB of memory are free; when it gives up, tell the user what is in the way instead of closing their programs.

```bash
python tools/make.py picture "old rusty street lamp, whole object, centred, plain light grey background" lamp.png
python tools/make.py model lamp.png lamp.glb --faces 20000
python tools/make.py music "slow sad piano, soft strings, no drums" theme.flac --seconds 60 --bpm 70
```

- For 3D: one whole object, seen slightly from the side, plain background, nothing cut off. No writing: letters come out as nonsense, put them on in the engine.
- The model has no real size: scale it (a lamp is 4 m). Look at it from four sides before it goes in; the back is guessed.
- A person comes out without a skeleton and with closed fingers: ask for an A-pose with free arms and legs, then the skeleton in Blender, then `clip_check.gd`.
- Music: look at loudness and spectrum yourself, but only the user can say whether it is good.
- Note every made or downloaded file with source and licence in `CREDITS.md` of the game.

## Alone or with helpers
Alone is the rule. Helpers only when two or more parts touch **different files** and each can be checked alone: one makes the props, one the sounds, one the level. Never two in one scene file, never two on the graphics card. The lead keeps the main scene, joins the parts and looks at the result.

A helper knows nothing. Tell it: the goal and the feeling in two sentences; which files it may write; the style picture; which tool from the table; the limits (faces, texture size, frame time); the command that proves it works; what to return. Its result is a claim until the lead has run the check and looked at the picture.

## One new thing from start to end
Example: "add a haunted lamp". 1. Picture in the style of the game. 2. Look at it, show it when it decides the look. 3. Model, checked from four sides. 4. Size, collision, light, material in the engine. 5. Effect and sound. 6. Bot walks round it; frame time. 7. Show one picture out of the running game.
