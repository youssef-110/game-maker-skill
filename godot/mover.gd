class_name Mover
extends CharacterBody3D
## Walking body for player, enemies and bots: set `wish` (world direction, length 0..1) and call
## jump() / release_jump(). It has the small things players feel: quick start, quicker stop, late
## and early jumps still count, short and long jumps, stairs, crates that get pushed with a limit.
## Give it a CapsuleShape3D whose bottom is at the body's origin.

signal landed(speed: float)            ## m/s downwards: scale camera dip, dust and sound with it
signal jumped

@export var speed := 5.0
@export var accel := 45.0              ## m/s2 while there is a wish: top speed in about 0.1 s
@export var brake := 55.0
@export var air_accel := 16.0
@export var jump_height := 1.25        ## metres; gravity and speed are worked out from height and time
@export var jump_time := 0.36          ## seconds to the top
@export var fall_boost := 1.6          ## falls faster than it rises: less floaty
@export var max_fall := 30.0
@export var coyote := 0.1              ## s: jump still counts after leaving an edge
@export var buffer := 0.12             ## s: jump pressed just before landing still counts
@export var step := 0.32               ## m: highest stair that is walked up without a jump
@export var push := 350.0              ## N: a person shoves a crate, not a car

var wish := Vector3.ZERO
var _air := 0.0
var _press := INF
var _rising := false


func jump() -> void: _press = 0.0


func release_jump() -> void:
	if _rising and velocity.y > 0.0: velocity.y *= 0.45
	_rising = false


func _physics_process(dt: float) -> void:
	var on := is_on_floor()
	_air = 0.0 if on else _air + dt
	_press += dt
	var g := 2.0 * jump_height / (jump_time * jump_time)
	if velocity.y <= 0.0: _rising = false
	if not on: velocity.y = maxf(velocity.y - g * (1.0 if velocity.y > 0.0 else fall_boost) * dt, -max_fall)
	if _press <= buffer and _air <= coyote:
		velocity.y = g * jump_time
		_press = INF; _air = INF; _rising = true; on = false
		jumped.emit()
	var flat := Vector3(velocity.x, 0, velocity.z)
	var want := Vector3(wish.x, 0, wish.z).limit_length(1.0) * speed
	flat = flat.move_toward(want, (air_accel if not on else accel if want.length() > flat.length() * 0.9 else brake) * dt)
	velocity = Vector3(flat.x, velocity.y, flat.z)
	var drop := -velocity.y
	if on and flat.length() > 0.1: _climb(flat * dt)
	move_and_slide()
	if not on and is_on_floor() and drop > 1.0: landed.emit(drop)
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var b := c.get_collider() as RigidBody3D
		if b == null or c.get_normal().y > 0.7: continue
		var dir := -c.get_normal(); dir.y = 0.0; dir = dir.normalized()
		var gap := want.dot(dir) - b.linear_velocity.dot(dir)       # never faster than the pusher
		if gap <= 0.0: continue
		var hit := minf(push * dt, gap * b.mass)
		b.apply_impulse(dir * hit, c.get_position() - b.global_position)
		# keep walking with it: a stopped walker loses touch and the crate stutters
		velocity += dir * maxf(0.0, b.linear_velocity.dot(dir) + hit / b.mass - velocity.dot(dir))


## Up, forward, down: if there is floor at the end, stand there. The view should follow with
## a short smoothing (about 0.1 s), or stairs feel like bumps.
func _climb(move: Vector3) -> void:
	if not test_move(global_transform, move): return
	var ahead := move.normalized() * maxf(move.length(), 0.15)      # far enough on the step for its flat top to count
	var t := global_transform.translated(Vector3.UP * step)
	if test_move(global_transform, Vector3.UP * step) or test_move(t, ahead): return
	var hit := KinematicCollision3D.new()
	if not test_move(t.translated(ahead), Vector3.DOWN * step, hit): return
	if hit.get_normal().angle_to(Vector3.UP) > floor_max_angle or hit.get_collider() is RigidBody3D: return
	global_position.y += step + hit.get_travel().y + 0.005
