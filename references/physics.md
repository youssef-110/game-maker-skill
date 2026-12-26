# Physics

Godot 4.6+ uses **Jolt** for new 3D projects. For an older project set `physics/3d/physics_engine` to `Jolt Physics` and test again. Details: `library/godot/godot-physics/GUIDE.md`.

## Rules that prevent most bugs
- One unit is one metre, one mass unit a kilogram. Person 70, crate 20, car 1400. Gravity stays 9.8; a jump that feels floaty is cured with fall speed (`mover.gd`), not with the world.
- Never scale a collision shape or a body. Change the shape's size.
- Move a RigidBody with forces and impulses, a CharacterBody with `move_and_slide`, a lift or door with AnimatableBody. Setting a position walks through walls.
- Simple shapes: capsule, box, convex. A trimesh only for the still world. Walls at least 20 cm thick.
- Fast things (over about 30 m/s): `continuous_cd`, or a ray from the last place to this one. Bullets are rays.
- Name the layers in the project settings on day one: world, player, enemy, props, triggers, ragdoll, camera.
- Change bodies in physics callbacks with `call_deferred`. `body_entered` comes after the bounce: keep the speed of the last tick.
- Physics interpolation on; after a teleport call `reset_physics_interpolation()`.

## Movement
Use `mover.gd` for player, enemies and bots. It is set by jump height in metres and time to the top. Change numbers, not code. Smooth the camera's height for about 0.1 s so stairs do not shake. Camera arm: `SpringArm3D` with a ball shape, layer world only, shortens at once and lengthens slowly.

## Hits that feel heavy
At the moment of the hit, all in the same tick: sound, 40-90 ms stop of the two involved, push in the direction of the blow, spark or dust at the contact point, a small camera kick (never above 0.5 degrees often). Then the body reacts from the bone that was hit. Scale everything with the impulse. Make shake adjustable.

## Ragdoll
`PhysicalBoneSimulator3D` on the skeleton. On death: take the speed of the body and of each bone, start the simulation, apply the impulse at the hit bone. Joint limits on every joint, or knees bend backwards. Own layer that hits only the world. At most about 20 at once; freeze after 3 s of rest. Partial ragdoll for hits: simulate from the spine up with influence 0.5 fading to 0 in 0.4 s.
Getting up: match the lying pose to a "get up" clip for front or back and blend 0.3 s.

## Breaking, cars, water, cloth
- Breaking: swap to pieces that were cut beforehand, hand over the speed, remove small ones after some seconds. Cap the number.
- Cars: `VehicleBody3D` is enough for arcade; low centre of mass, more grip than real, less when the handbrake is on.
- Floating: 4 points, each pushed up by its depth, plus damping in water.
- Cloth: `SpringBoneSimulator3D` for hair, coats and straps with collision capsules on legs and torso; `SoftBody3D` only for a hero object.

## Prove it
Write a bot that runs into every wall at full speed, jumps on every edge and stands on every pile; fail on "below the world", "inside a collider" and "speed over X". Drop a ray every 20 cm to find holes in a floor. `test/mover_test.gd` shows the pattern.
