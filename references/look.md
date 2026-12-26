# Look, movement of bodies, sound

Details: `library/look/GUIDE.md` (start with its table), `library/godot/godot-3d`, `godot-shaders-vfx`, `godot-animation`, `godot-audio`, `godot-game-feel`.

## What looks cheap, what looks serious
- Cheap: low-poly people with smoothed flat colours, hit sounds like a dropped pot, obvious AI voices, a serious scene that looks like a toy.
- Serious look: real proportions, fog, one sun, 4-5 colours and one signal colour, a small person against a big shape.
- When a look is disliked, do not recolour it. Make 3 new key pictures and compare them with 20 store pictures of real games.

For the picture itself (materials, wet floors, glow, beams, colour) with tested shaders: [graphics.md](graphics.md).

## Order that pays
1. **Light.** One clear main light, a reason for each other lamp, dark places left dark. Bake where nothing changes.
2. **Materials.** Roughness that varies, wear on edges and where hands touch, dirt at the bottom. No surface with one flat colour.
3. **Shapes.** Bevelled edges, silhouettes readable in black.
4. **Dressing.** Things in groups with a reason, not evenly scattered; ground meets wall with dirt, grass or debris.
5. **Air.** Fog by depth, dust in light, wind that moves everything the same way.
6. **Lens last.** Tone mapping, little glow, grain. Post-processing does not rescue bad light.

## Characters
Each one: own face, own silhouette, own clothes with two or three materials, one repaired or worn thing that tells their story, eyes with a highlight. Show front, back, face and hands inside the game's light before making the next. Free start: Quaternius and Poly Haven (CC0), Mixamo clips (free account; read the terms before shipping). They are a skeleton to work on, not the final look.
Faces decide a story game. If the model has no face shapes, use distance, light from behind, helmets, or turned heads instead of a stiff close-up.

## Bodies in motion
- Prepare, act, settle. The hit lands early in the clip, the recovery is long. Hips start, hands arrive last.
- Feet: `measure_walk` and `foot_plant.gd`. Start and stop with an own clip where there is one.
- Blend 0.1-0.25 s for action, 0.3-0.5 s into rest. Layer: legs walk, torso aims, head looks, breathing on top.
- `AnimationTree` with a state machine for the player; `deterministic = true` on an `AnimationPlayer`, or limbs keep the last pose of the clip before.
- Hair, coat, straps: `SpringBoneSimulator3D`.
- Idle for more than 5 s looks dead without small things: a look round, a hand, a shift of weight.

## Sound
- Three layers: place (always there, quiet), things (each movement and touch), music (leaves room for speech).
- Every sound that repeats has at least 4 versions and a small change of pitch. Never two of the same at once.
- Hit = short bright click + recorded material + punch without much bass. Repeating sounds under 0.2 s and without ringing.
- Duck music 6-9 dB under speech. Silence before the loudest moment.
- Music for a game that is sold needs a licence for that.
- When testing, do not play sound aloud on the user's computer: record the mix with `AudioEffectRecord` and measure it.
