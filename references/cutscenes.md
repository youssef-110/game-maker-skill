# Cutscenes

## Why people go through things
Someone slides a character along a line with a tween or an animation track. Nothing knows about the table, the other person or the ground. So: **never animate the position of a person.** Let them walk, and place them only at a cut.

## Write it on paper first
One line per shot: what we learn, who we look at, size (wide, medium, close), movement and why, seconds, sound. If a shot teaches nothing, cut it. Draw the floor plan from above with everybody's start, path and mark, 0.8 m between people and 0.5 m to furniture.

## Build
```gdscript
var cs := Cutscene.new(); add_child(cs)
cs.line.connect(subtitles.show_line)                      # (who, text); empty text = hide
cs.cast("Mia", $Mia, $Mia/Model/AnimationPlayer, {"idle": "Idle", "walk": "Walk", "talk": "Talk", "turn": "Turn"})
cs.cast("Tom", $Tom, $Tom/Model/AnimationPlayer, {"idle": "Idle", "walk": "Walk"})
await cs.play(func():
	cs.shot(Vector3(0, 1.7, 6), "Mia", 45)               # cut: camera place, who, lens
	cs.walk("Tom", $MarkTable.global_position)           # no await: both move at once
	await cs.walk("Mia", $MarkDoor.global_position, 1.3, "Tom")   # arrives, then turns to Tom
	cs.over_shoulder("Mia", "Tom")
	await cs.say("Mia", "You kept the light on.", preload("res://vo/mia_01.ogg"))
	cs.over_shoulder("Tom", "Mia")                       # stays on the same side of the two
	await cs.say("Tom", "It broke like that."))
```
- Each person is a CharacterBody3D with a capsule, origin at the feet, model facing +Z, in the group `actor`. Baked navigation in the scene, agent radius about 0.5, so that swinging legs clear the furniture.
- Skip: call `cs.skip()`. The same code runs to its end at once. Put story facts and doors into the scene function itself, never into a timer outside it.
- `cs.problems` lists people who did not reach their mark. It must be empty.
- Turn the player's input off before and on after; hide the HUD.

## Touching
A handshake, hug, chair or door is the hardest thing in a cutscene. In this order:
1. Film round it: cut on the start of the movement, show the face, come back when it is done.
2. Fix the distance: `put` both at a cut at the exact places the animation was made for.
3. Hand to a point: `TwoBoneIK3D` with a marker on the handle or the shoulder, influence eased in over 0.25 s and out again.
4. Allow exactly that touch: `check.allow("Mia/hand", "Tom/torso", 0.05)`.
Things in a hand hang on a `BoneAttachment3D` and are taken and put down at a cut or hidden by the body.

## Camera
- Eyes on the upper third, room in front of the face, no head cut at a joint of neck or ankle.
- Lens (vertical angle): wide 45-55, talk 28-35, close 20-28. Come close for what matters, not for each line.
- Stay on one side of the line between two people. Change size or angle clearly at each cut (30 degrees or more).
- Cut on a look or a movement. Hold on the **listener** when the line hurts them.
- Every movement needs a reason and an ease in and out. A still camera is fine. A little handheld (0.1-0.3 degrees, slow noise) only where there is tension.
- Depth: something in front, somebody in the middle, something behind. Light on the person, darker behind, or the reverse.

## Life
Nobody stands like a post: breathing, a shift of weight, eyes that lead the head, which leads the body (`LookAtModifier3D` on the head, up to 60 degrees, about 0.2 s late). Blinks every 2-6 s and at cuts. Never start two people on the same frame of the same clip. Listeners react before the line is over.

## Check, then look
```
godot_console --headless --path . --fixed-fps 60 -s res://addons/game_maker/clip_run.gd -- res://scenes/intro.tscn
godot_console --path . --audio-driver Dummy --fixed-fps 60 --resolution 960x540 --position 6000,6000 -s res://addons/game_maker/film.gd -- res://scenes/intro.tscn C:/out/intro.png
```
The scene's root (or its Cutscene) needs a signal `finished`. It also works for scenes made with AnimationPlayer. `clip_setup(check)` on the root is the place for `allow`, `subject` and `extra_mask`.

| Fault | Usual cause and cure |
|---|---|
| through, person in thing | mark too close, or no navigation: move the mark, bake again, larger agent radius |
| through, person in person | marks under 0.8 m apart, or both walk to one place |
| own body | clip made for a thinner body: other clip, or arms moved out by a small bone offset |
| teleport | `put` without a cut: cut first |
| floating | no floor collider, or the model's origin is not at the feet |
| skating | body and clip speed differ: let `cast` measure the clip; without `foot_plant` turning always slides |
| camera | behind a wall or in a head: move it, or a longer lens from further away |

**Limits.** One box per bone, so cloth, hair, fingers and faces are not measured. Skinned things that are not actors, MultiMesh and GridMap are listed under "not checked": read that list. A clean check says nothing about acting, timing or beauty, so open the picture sheet, then watch it once at real speed with sound measured but not played aloud.
Speech and music take real seconds: test timing of voices without `--fixed-fps`.
