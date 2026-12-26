# From toy to film picture (Godot, Forward+)

"Make it realistic" gives nothing. These six steps do, in this order, and each can be seen and switched. The working example is `godot/look/street.gd` (`street.tscn`, keys 0-6): read its `set_stage()` and copy the block that is needed.

| Step | What it does | Use | Cost at 1080p* |
|---|---|---|---|
| 1 Instancing | Thousands of real parts instead of boxes: window frames, sills, pipes, lamps, stairs | `Batch` in `street.gd`: one `MultiMesh` for each part and block | 1.6 ms for 8,500 copies |
| 2 Real materials | Brick, rust, cracks, dirt running down | `surface.gdshader` (no UVs needed), `paint.gdshader` for cars and machines | 1.5 ms |
| 3 Mirror in the wet floor | Every light is seen twice | `mirror.gd` + `wet_road.gdshader` | 1.4 ms |
| 4 Glow | Signs, windows, lamps are brighter than white | `window.gdshader`, `sign.gdshader`, `Environment` glow | 0.8 ms |
| 5 Light in the air | Beams, bright haze far away, rain | volumetric fog, `rain.gdshader` | 1.0 ms |
| 6 Colour and lens | Cool shadows, warm lights, dark corners, grain, drops | `lens.gdshader`, last, under the interface | 0.6 ms |

*Together 7.8 ms on an RTX 4060 laptop card with MSAA 4x + SMAA, one street, no people. Measure the own scene with `look_run.gd`.

## What such videos do not say
- Half of the jump is **models**: between "before" and step 2 the car and the houses are replaced. No shader makes a box a car. Give the thing the camera looks at most the most work: rounded edges, gaps between panels, vents, bolts, one odd-coloured part.
- Rain, rings on the water, wet materials and night arrive together with the named steps.
- It is one street seen from one height. A game with free camera needs the same care on every side, and that is most of the work.
- Night and rain hide a lot. A bright day needs better models, baked or SDFGI light and more materials.

## Put it into a game
```gdscript
var road_mat := ShaderMaterial.new(); road_mat.shader = load("res://addons/game_maker/look/wet_road.gdshader")
# set albedo_tex, normal_tex, arm_tex, then wet = 1.0, rain = 1.0
road.material_override = road_mat; road.layers = 2          # flat floor, alone on layer 2
var mirror = load("res://addons/game_maker/look/mirror.gd").new()
mirror.material = road_mat; mirror.plane_y = road.global_position.y; add_child(mirror)
mirror.use_environment(world_environment.environment)       # again after every change of the environment
```
Small things that nobody misses in the reflection go on layer 3. A lens: a full-screen `ColorRect` with `lens.gdshader` on a `CanvasLayer` below the interface.
Other settings that matter are all in `set_stage()`: AgX tone mapping, glow threshold 1.0, fog volume 128 x 128 (`RenderingServer.environment_set_volumetric_fog_volume_size`), thin fog (0.0065) with strong lamps.

## Choices
- **Reflections:** one flat floor = `mirror.gd` (exact, also shows what is off screen). Uneven or many heights = `ssr_enabled` + `ReflectionProbe`. Never both on one surface.
- **Windows:** `window.gdshader` computes a room behind a flat square. Nothing to model, and it shifts as you pass.
- **Textures:** Poly Haven or ambientCG (CC0), 1K is enough at driving distance, 2K for what stands before the camera. `art/textures.py` fetches them.
- **Models by script:** `art/street_kit.py` (Blender, no window) builds the car and all parts in seconds: change numbers, run, look at the pictures.
- **Weak computers:** lower in this order: MSAA, `mirror.quality`, fog volume size, number of lamps. The Compatibility renderer (web, old phones) has no volumetric fog: use glowing cones and depth fog.

## Mistakes that were made and measured here
- Fog thick everywhere = orange soup. Thin fog, strong lamps, and more haze only far away.
- Lit fog right at the camera flashes the whole picture at every lamp (9 of 255 steps in one frame, tiring and unsafe for some players). Fade `light_volumetric_fog_energy` near the camera, then measure frame to frame.
- Wet asphalt that stays grey looks like plastic: darken it to a quarter and let the mirror do the rest.
- The mirror needs its own `Environment` without glow, fog volume and tone curve, or everything is applied twice. Its camera must move after the main camera (`process_priority`).
- Chips and scratches all over look like leopard skin. Only edges, and few.
- A sky darker than the haze makes a black hole at the end of the street.
- The hero gets lost between lamps: one weak light that follows, without fog.
- Textures loaded without mipmaps shimmer in the distance (`tex()` makes them).
- Never judge it by one still: record a few seconds (`--write-movie`), compare neighbouring frames, and look for things driving through each other.

## Check
```bash
godot_console --headless --path . -s res://addons/game_maker/look/look_test.gd
godot_console --path . --audio-driver Dummy --resolution 1920x1080 --position 6000,6000 -s res://addons/game_maker/look/look_run.gd -- res://addons/game_maker/look/street.tscn C:/out
```
Open the pictures next to a picture of the wanted look at the same size, name the three largest differences, fix those, repeat. Stop when the differences are models or taste, and say so.
