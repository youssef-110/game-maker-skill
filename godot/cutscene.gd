class_name Cutscene
extends Node
## Runs a cutscene as code in which nobody can walk through anything: every cast member is a
## CharacterBody3D that really walks (path + collisions + going round people), the camera is
## pulled in front of walls, and skipping runs the same code to its end at once, so a skipped
## scene always leaves the world exactly like a watched one.
##
##   var cs := Cutscene.new(); add_child(cs)
##   cs.cast("Mia", $Mia, $Mia/AnimationPlayer, {"idle": "Idle", "walk": "Walk", "talk": "Talk"})
##   await cs.play(func():
##       cs.shot(Vector3(2, 1.6, 4), "Mia", 40)
##       await cs.walk("Mia", $MarkDoor.global_position)
##       await cs.say("Mia", "You kept the light on.", preload("res://vo/mia_01.ogg")))
## Move people only with put() (at a cut) and walk(). Never tween a character's position.

signal line(who: String, text: String)     ## connect the subtitle box; empty text = hide it
signal finished

const HEAD := 1.55                          ## look-at height when the actor has no "head" meta
var camera: Camera3D
var people := {}
var subject := ""                           ## who the current shot is about, read by ClipCheck
var skipping := false
var problems: PackedStringArray = []        ## walkers that got stuck, marks without room


func cast(id: String, body: CharacterBody3D, anim: AnimationPlayer = null, clips := {}, clip_speed := 0.0, plant := true) -> void:
	# the importer drops tracks equal to the rest pose; without this the feet stay in the last
	# walking stride while the idle clip plays
	if anim: anim.deterministic = true
	var w := measure_walk(anim, clips.get("walk", ""))
	if clip_speed <= 0.0: clip_speed = w.x
	people[id] = {"id": id, "body": body, "anim": anim, "clips": clips, "clip_speed": clip_speed, "walk_from": w.y, "moving": false, "feet": FootPlant.add_to(body) if plant and anim else null, "path": PackedVector3Array(), "speed": 0.0, "face": null}
	for o in people.values():               # nobody uses somebody else as a floor
		if o.body != body: o.body.floor_max_angle = deg_to_rad(46)
	_clip(people[id], "idle")


func play(scene: Callable) -> void:
	skipping = false
	if camera == null:
		camera = Camera3D.new(); camera.near = 0.05; add_child(camera)
	var before := get_viewport().get_camera_3d()
	if before and before != camera: camera.global_transform = before.global_transform; camera.fov = before.fov
	camera.make_current()
	set_physics_process(true)
	var map := camera.get_world_3d().navigation_map        # empty for the first frames after loading
	for i in 60:
		if NavigationServer3D.map_get_regions(map).is_empty(): break
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point_owner(map, Vector3.ZERO).is_valid(): break
		await get_tree().physics_frame
	await scene.call()
	line.emit("", "")
	if skipping:                            # everybody is on the last mark; now make room where needed
		skipping = false
		set_physics_process(false)          # or move_and_slide pushes them off their marks first
		for i in 2: await get_tree().physics_frame      # until the physics server knows the new places
		for id in people: put(id, people[id].body.global_position)
	for p in people.values(): p.path = PackedVector3Array(); _clip(p, "idle")
	if is_instance_valid(before) and before != camera: before.make_current()
	set_physics_process(false)
	for s in problems: push_warning("cutscene: " + s)
	finished.emit()


func skip() -> void:
	skipping = true


func wait(secs: float) -> void:
	var t := 0.0
	while t < secs and not skipping:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


## Place somebody, only at a camera cut. Looks for the nearest free spot if the mark is taken.
func put(id: String, at: Vector3, look = null) -> void:
	var p = people[id]
	var b: CharacterBody3D = p.body
	p.path = PackedVector3Array(); b.velocity = Vector3.ZERO
	var spot := at
	for i in 25:
		b.global_position = spot + Vector3.UP * 0.02
		b.force_update_transform()
		if skipping or not b.test_move(b.global_transform, Vector3.ZERO, null, 0.001, true): break      # skipping: play() sorts it out at the end
		spot = at + Vector3(0.25 * (1 + i / 8), 0, 0).rotated(Vector3.UP, i * TAU / 8.0)
		if i == 24: problems.append("%s: no free spot near %s" % [id, at])
	if look != null: _face(p, _point(look), 1.0)
	p.face = null
	b.reset_physics_interpolation()
	if p.feet: p.feet.reset()
	_clip(p, "idle")


## Walk there for real. Returns true on arrival, false if stuck (noted in problems).
func walk(id: String, to: Vector3, speed := 1.4, look = null) -> bool:
	var p = people[id]
	var b: CharacterBody3D = p.body
	if skipping: put(id, to, look if look != null else to + (to - b.global_position)); return true
	var map := b.get_world_3d().navigation_map
	var path := PackedVector3Array()
	if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_closest_point_owner(map, to).is_valid():
		path = NavigationServer3D.map_get_path(map, b.global_position, to, true)
	if path.is_empty(): path = PackedVector3Array([to])
	p.path = path; p.speed = speed; p.face = null
	var far := b.global_position.distance_to(to)
	for i in path.size() - 1: far += path[i].distance_to(path[i + 1])
	var left := far / speed * 2.0 + 2.0
	while not p.path.is_empty() and left > 0.0 and not skipping:
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	if skipping: put(id, to, look if look != null else to + (to - b.global_position)); return true
	var ok: bool = p.path.is_empty()
	p.path = PackedVector3Array()
	_clip(p, "idle")
	if look != null: await turn(id, look)
	if not ok: problems.append("%s never reached %s, stopped at %s" % [id, to, b.global_position])
	return ok


func turn(id: String, look) -> void:
	var p = people[id]
	if skipping: _face(p, _point(look), 1.0); return
	p.face = look
	for i in 90:
		var d := _point(look) - (p.body as Node3D).global_position
		if skipping or absf(angle_difference(p.body.rotation.y, atan2(d.x, d.z))) < 0.05: break
		await get_tree().physics_frame


## Line with voice; without a voice the time follows the reading speed.
func say(id: String, text: String, voice: AudioStream = null, pause := 0.25) -> void:
	if skipping: return
	var p = people.get(id)
	line.emit(id, text)
	if p: _clip(p, "talk")
	var secs := maxf(1.3, text.length() / 15.0)
	var player: AudioStreamPlayer3D
	if voice:
		secs = voice.get_length()
		player = AudioStreamPlayer3D.new(); player.stream = voice
		(p.body if p else self).add_child(player)
		player.position.y = HEAD; player.play()
	await wait(secs)
	if player: player.queue_free()
	if p and p.path.is_empty(): _clip(p, "idle")
	line.emit("", "")
	await wait(pause)


## Cut to a camera position. look = actor name, node or point.
func shot(from: Vector3, look, fov := 45.0) -> void:
	camera.fov = fov
	subject = look if look is String else ""
	_aim(from, _point(look), look)
	camera.reset_physics_interpolation()


## Cut to a view over the listener's shoulder at the speaker. All shots of one conversation stay
## on the same side of the line between the two, so nobody seems to swap places.
func over_shoulder(speaker: String, listener: String, fov := 32.0) -> void:
	var a: Vector3 = people[listener].body.global_position; var b: Vector3 = people[speaker].body.global_position
	var dir := (b - a); dir.y = 0.0; dir = dir.normalized()
	var key := [speaker, listener]; key.sort()
	var side := dir.cross(Vector3.UP)
	if _line.get("key") == key and _line.side.dot(side) < 0.0: side = -side
	_line = {"key": key, "side": side}
	shot(a - dir * 0.95 + side * 0.62 + Vector3.UP * (HEAD + 0.12), speaker, fov)


## Move the camera from where it is, eased, still looking at the subject.
func dolly(to: Vector3, look, secs: float, fov := -1.0) -> void:
	var from := camera.global_position; var f0 := camera.fov
	var t := 0.0
	while t < secs and not skipping:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var k := smoothstep(0.0, 1.0, t / secs)
		if fov > 0.0: camera.fov = lerpf(f0, fov, k)
		_aim(from.lerp(to, k), _point(look), look)
	if fov > 0.0: camera.fov = fov
	_aim(to, _point(look), look)


## x = how fast a walk or run clip really walks (m/s): the speed of the foot that stands on
## the ground; playing it at body speed / x is what stops feet from sliding.
## y = the second at which the feet pass each other: start there, not in a wide stride.
static func measure_walk(anim: AnimationPlayer, clip: String) -> Vector2:
	if anim == null or not anim.has_animation(clip): return Vector2(1.4, 0.0)
	var sk: Skeleton3D
	for s in anim.get_node(anim.root_node).find_children("*", "Skeleton3D", true, false): sk = s
	if sk == null or not sk.is_inside_tree(): return Vector2(1.4, 0.0)
	var feet: Array[int] = []
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b).to_lower()
		if n.contains("foot") or n.contains("ankle"): feet.append(b)
	if feet.is_empty(): return Vector2(1.4, 0.0)
	var was := anim.current_animation; var len := anim.get_animation(clip).length
	var speeds: Array[float] = []; var last := {}; var near := INF; var passing := 0.0
	anim.play(clip)
	for i in 61:
		anim.seek(len * i / 60.0, true)
		sk.force_update_all_bone_transforms()
		var low := -1; var at := Vector3.INF          # world space: many models lie on their back at 100x
		for f in feet:
			var w := sk.global_transform * sk.get_bone_global_pose(f).origin
			if w.y < at.y: at = w; low = f
		if feet.size() > 1:
			var gap := (sk.global_transform * sk.get_bone_global_pose(feet[0]).origin).distance_to(sk.global_transform * sk.get_bone_global_pose(feet[1]).origin)
			if gap < near: near = gap; passing = len * i / 60.0
		if last.has(low) and last[low][0] == i - 1:
			var d: Vector3 = at - last[low][1]
			speeds.append(Vector2(d.x, d.z).length() / (len / 60.0))
		last[low] = [i, at]
	if was != "": anim.play(was)
	else: anim.stop()
	speeds.sort()
	return Vector2(maxf(0.2, speeds[speeds.size() / 2]) if not speeds.is_empty() else 1.4, passing)


# ---------- inside ----------

var _line := {}


func _physics_process(dt: float) -> void:
	for p in people.values():
		var b: CharacterBody3D = p.body
		if not is_instance_valid(b) or not b.is_inside_tree(): continue
		var want := Vector3.ZERO
		if not p.path.is_empty():
			var to: Vector3 = p.path[0] - b.global_position
			to.y = 0.0
			while to.length() < (0.12 if p.path.size() == 1 else 0.3):
				p.path.remove_at(0)
				if p.path.is_empty(): break
				to = p.path[0] - b.global_position; to.y = 0.0
			if not p.path.is_empty():
				# slow down for the last half metre, or the stop looks like a wall
				var v: float = p.speed * (clampf(to.length() / 0.5, 0.35, 1.0) if p.path.size() == 1 else 1.0)
				want = _around(p, to.normalized())
				# turn first, then go: walking off sideways is what makes feet slide
				var off := absf(angle_difference(b.rotation.y, atan2(want.x, want.z)))
				b.rotation.y = rotate_toward(b.rotation.y, atan2(want.x, want.z), (2.5 if p.moving else 3.5) * dt)
				want *= v * (clampf(1.4 - off, 0.3, 1.0) if p.moving else float(off < 0.3))
		var flat := Vector3(b.velocity.x, 0, b.velocity.z).move_toward(want, 3.0 * dt)
		b.velocity = Vector3(flat.x, b.velocity.y, flat.z)
		if not b.is_on_floor(): b.velocity += b.get_gravity() * dt
		b.move_and_slide()
		var real := Vector2(b.get_real_velocity().x, b.get_real_velocity().z).length()
		if not p.path.is_empty():
			if not p.moving and flat.length() < 0.05: _clip(p, "turn" if p.clips.has("turn") else "idle")
			else:
				if not p.moving:
					_clip(p, "walk"); p.moving = true
					if p.anim: p.anim.seek(p.walk_from)
				_clip(p, "walk", maxf(real, 0.35) / p.clip_speed)      # feet follow the real speed
		else:
			p.moving = false
			if p.face != null: _face(p, _point(p.face), 1.0, 2.6 * dt)


## Steer round other people in the way, always past the same side for both.
func _around(p: Dictionary, dir: Vector3) -> Vector3:
	for o in people.values():
		if o == p or not o.body.is_visible_in_tree(): continue
		var d: Vector3 = o.body.global_position - p.body.global_position
		d.y = 0.0
		var ahead := d.dot(dir)
		var side := dir.cross(Vector3.UP)
		if ahead > 0.0 and ahead < 1.6 and absf(d.dot(side)) < 0.8:
			return (dir + side * (1.2 - 0.4 * ahead)).normalized()
	return dir


func _face(p: Dictionary, at: Vector3, k: float, most := TAU) -> void:
	var b: Node3D = p.body
	var d := at - b.global_position
	if Vector2(d.x, d.z).length() < 0.01: return
	b.rotation.y = rotate_toward(b.rotation.y, atan2(d.x, d.z), most * k)     # models look along +Z


func _clip(p: Dictionary, key: String, speed := 1.0) -> void:
	if p.anim == null or not p.clips.has(key): return
	if p.anim.current_animation != p.clips[key]: p.anim.play(p.clips[key], 0.25 if key == "walk" else 0.45)
	p.anim.speed_scale = maxf(speed, 0.05)


func _point(look) -> Vector3:
	if look is Vector3: return look
	var n: Node3D = people[look].body if look is String else look
	return n.global_position + Vector3.UP * float(n.get_meta("head", HEAD))


## Camera position that is never behind a wall: sweep a ball from the subject to the camera.
func _aim(from: Vector3, at: Vector3, look) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new(); s.radius = 0.2
	q.shape = s; q.transform.origin = at; q.motion = from - at
	for p in people.values(): q.exclude = q.exclude + [p.body.get_rid()]
	var free := camera.get_world_3d().direct_space_state.cast_motion(q)
	if free[0] > 0.05: from = at + (from - at) * free[0]
	else: problems.append("camera has no room at %s" % from)
	if from.distance_to(at) > 0.05: camera.look_at_from_position(from, at)
