---
name: game-maker
description: Use for ANY work on a video game - a new game or idea, story, dialogue, quests, characters, levels, cutscenes, animation, physics, ragdolls, combat, enemies, navigation, graphics, sound, UI, balance, speed, testing or export, above all in Godot. Also when someone or something goes through walls or people, feet slide, a scene or the graphics look cheap or flat, a story feels flat, a picture has to become a 3D model, a game needs props, sprites, music or effects, or the user asks for AAA quality, "make my game better" or which Godot add-on to use.
---

# Game maker

One skill for the whole game: an order of work with approval steps, tested Godot tools against clipping, a crew guide with a toolbox (pictures, 3D models, music, worlds, effects, browser games), and the text of two open-source libraries for the details. Goal: every part that is shown looks finished. A small finished game beats a large rough one.

## Start
1. Read the project's own notes and anything saved about what the user likes and has rejected. That beats everything here.
2. Look at the project: engine version, what exists, how it is tested. Reuse it.
3. Name the job in the table below and open only those files.
4. Something has to be made (picture, model, music, world, effect, browser game) or the work has several parts: [references/crew.md](references/crew.md) says which tool does it and when helpers pay off. Pick and use it by yourself; the user should never have to name a tool.

| Job | Open |
|---|---|
| **Making anything**: 3D from a picture, props, sprites, textures, music, effects, landscapes, browser games; dividing work | [references/crew.md](references/crew.md) |
| Idea, story, characters, dialogue, quests | [references/story.md](references/story.md) |
| Cutscene, conversation, camera, somebody goes through something | [references/cutscenes.md](references/cutscenes.md) |
| Movement, collisions, ragdoll, vehicles, destruction | [references/physics.md](references/physics.md) |
| "Make it look realistic", graphics, night, rain, neon, reflections, fog, colour | [references/graphics.md](references/graphics.md) |
| Characters, animation, world, light, sound | [references/look.md](references/look.md) |
| Which engine feature, add-on or repo | [references/repos.md](references/repos.md) |
| Testing, speed, export, showing it | [references/testing.md](references/testing.md) |
| Any other Godot topic (UI, input, saving, shaders, networking, AI, C#) | `library/godot/<topic>/GUIDE.md` |

Godot changes fast. Check a class or method before using it: `godot_console --headless --doctool <scratch folder>` writes the class list of the installed version as XML; search it.

## Order for anything new
Stop after each step and get a yes. A whole game built on an unapproved story or look is a whole game to throw away.
1. One page of story, or the chapter script.
2. One finished character, front, back and face, inside the game's light.
3. One finished place, about one street, that can be walked through.
4. One scene with voices, camera and sound, through all checks.
5. Then the rest, to the level of 1-4.

A fix or an addition to an existing game needs no gates: do it. Improve or add; never replace characters, look or tone without asking. A new idea gets its own folder.

## Tools in `godot/` (Godot 4.6+, tested on 4.8)
Copy the folder into the project as `addons/game_maker/` and import once. Leave out `test/` and what is not used of `look/` in the released game.

| File | What it does |
|---|---|
| `mover.gd` | Player and enemy movement: quick start and stop, late and early jumps, stairs, pushing |
| `cutscene.gd` | Runs a scene as code: people really walk, round things and each other; camera stays out of walls; skipping ends exactly like watching |
| `foot_plant.gd` | Feet stay where they stand, also on slopes; the director adds it by itself |
| `clip_check.gd`, `clip_run.gd` | Measures every tick whether anybody goes through a person, a thing or themselves, jumps, floats or slides, and whether the camera is in a wall |
| `film.gd` | One picture sheet of a scene, to look at |
| `look/` | Six steps from flat boxes to a film picture: materials, windows with rooms, mirror in a wet floor, glow, light in fog, lens. With a street to try and to test |

## Tools in `tools/`
| File | What it does |
|---|---|
| `toolbox.py` | What is installed in `~/game-tools`; fetches what is missing, checked and only once |
| `make.py` | `picture`, `model` (picture to 3D), `music`, on the own graphics card |

## Done means
- [ ] Every cutscene passes `clip_run.gd` (exit code 0). An exception is allowed only for a wanted touch, with the bones named.
- [ ] The contact sheet of every changed scene was opened and looked at, not only made.
- [ ] A bot played the changed part, and script errors were counted, not only failed tests.
- [ ] Started once the way the player starts it (real exe, full screen) when a build is delivered.
- [ ] Every made or downloaded picture, model and sound was looked at (or measured) inside the game and stands in `CREDITS.md` with its licence.
- [ ] Frame time measured on the target computer when anything heavy was added.

## Say it honestly
A passing check proves the measured faults are absent, not that the scene is good. Say what was looked at, what was only computed and what nobody checked. Do not call anything AAA or perfect; the user decides. What decides that level most is not code: hand-made or captured animation, real actors and custom models. When one of these is the limit, say so and name the best affordable option.
