class_name FootPlant
extends SkeletonModifier3D
## Feet that stay where they stand: a foot on the ground is pinned until the body has moved
## too far, then it takes a small step. Also puts feet on slopes and stairs and lowers the hips.
## Add as the last child of the Skeleton3D (before a ragdoll simulator), or FootPlant.add_to(person).
## Works with any two-legged skeleton whose leg bones can be named; switch `active` off in the air.

@export var legs: Array[PackedStringArray] = []   ## [upper leg, lower leg, foot] per leg; empty = guess
@export var hips := ""
@export_flags_3d_physics var ground_mask := 1
@export var slack := 0.16        ## metres the body may drift before a pinned foot steps
@export var step_time := 0.16
@export var step_height := 0.05
@export var reach := 0.45        ## how far up and down the ground may be

var _feet: Array[Dictionary] = []
var _drop := 0.0
var _body_was := Vector3.ZERO
var _body: Node3D


static func add_to(person: Node3D) -> FootPlant:
	var sk: Skeleton3D = person.find_children("*", "Skeleton3D", true, false)[0]
	var f := FootPlant.new()
	f._body = person
	sk.add_child(f)
	return f


## Forget the pinned places, after a teleport or a camera cut.
func reset() -> void:
	for f in _feet: f.pin = Vector3.INF; f.was = Vector3.INF; f.t = 1.0


func _ready() -> void:
	var sk := get_skeleton()
	if _body == null: _body = sk
	if legs.is_empty(): _guess(sk)
	for l in legs:
		var ids := [sk.find_bone(l[0]), sk.find_bone(l[1]), sk.find_bone(l[2])]
		if ids.has(-1): push_error("FootPlant: bone missing in %s" % l); continue
		_feet.append({"up": ids[0], "low": ids[1], "foot": ids[2], "joined": sk.get_bone_parent(ids[2]) == ids[1],
			"pin": Vector3.INF, "from": Vector3.ZERO, "t": 1.0, "yaw": 0.0, "high": 0.0, "was": Vector3.INF, "y": 0.0, "ground": 0.0, "up_by": 0.0, "rest": _rest_height(sk, ids[2])})


func _guess(sk: Skeleton3D) -> void:
	for side in [["left", "_l", ".l", "l_"], ["right", "_r", ".r", "r_"]]:
		var got := PackedStringArray(["", "", ""])
		for b in sk.get_bone_count():
			var n := sk.get_bone_name(b).to_lower()
			if hips == "" and (n.contains("hips") or n.contains("pelvis")): hips = sk.get_bone_name(b)
			if not side.any(func(s): return n.contains(s) if s.length() > 2 else (n.ends_with(s) or n.begins_with(s))): continue
			var k := -1
			if n.contains("upperleg") or n.contains("upleg") or n.contains("thigh"): k = 0
			elif n.contains("lowerleg") or n.contains("calf") or n.contains("shin") or n.contains("leg"): k = 1
			elif n.contains("foot") or n.contains("ankle"): k = 2
			if k >= 0 and got[k] == "": got[k] = sk.get_bone_name(b)
		if not got.has(""): legs.append(got)
	if legs.size() != 2: push_error("FootPlant: could not find both legs, set `legs` by hand")


func _rest_height(sk: Skeleton3D, foot: int) -> float:
	return (sk.global_transform * sk.get_bone_global_rest(foot).origin).y - _body.global_position.y


func _process_modification_with_delta(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null or _feet.is_empty() or not sk.is_inside_tree(): return
	var world := sk.global_transform; var back := world.affine_inverse()
	var space := sk.get_world_3d().direct_space_state
	var lowest := 0.0
	var yaw := _body.global_basis.get_euler().y
	var pace_body := (_body.global_position - _body_was).length() / maxf(dt, 0.001)
	_body_was = _body.global_position
	var lowest_foot := _feet[0]
	for f in _feet:
		f.y = (world * sk.get_bone_global_pose(f.foot).origin).y - f.ground - (0.05 if f.pin != Vector3.INF else 0.0)
		if f.y < lowest_foot.y: lowest_foot = f
	for f in _feet:
		var anim: Vector3 = world * sk.get_bone_global_pose(f.foot).origin
		f.basis = (world * sk.get_bone_global_pose(f.foot)).basis
		f.tilt = Quaternion.IDENTITY
		var lift := anim.y - _body.global_position.y            # height of the foot in the clip
		var ray := PhysicsRayQueryParameters3D.create(Vector3(anim.x, _body.global_position.y + reach, anim.z), Vector3(anim.x, _body.global_position.y - reach, anim.z), ground_mask)
		if _body is CollisionObject3D: ray.exclude = [_body.get_rid()]
		var hit := space.intersect_ray(ray)
		var goal := anim
		if hit and hit.normal.y > 0.6:
			goal.y = hit.position.y + lift
			f.ground = hit.position.y - _body.global_position.y      # on a slope the lower foot is not the standing one
			lowest = minf(lowest, hit.position.y - _body.global_position.y)
			f.tilt = Quaternion(Vector3.UP, hit.normal)
		# pinned until the clip really lifts it, pinned again only when it is really down
		var near_ground := 0.06 if f.pin != Vector3.INF else 0.012
		# coming to a stop: somebody has to stand while the other foot closes up, or both slide
		if pace_body < 0.7 and is_same(f, lowest_foot): near_ground = 0.09
		var down: bool = hit and lift - f.rest < near_ground
		# Only place and direction are pinned; the height always follows clip and ground, so heel
		# and toe go on rolling.
		var turned := angle_difference(yaw, f.yaw) if f.pin != Vector3.INF or f.t < 1.0 else 0.0
		if f.t < 1.0:                                           # on the way to the new place
			f.t = minf(1.0, f.t + dt / step_time)
			var k := smoothstep(0.0, 1.0, f.t)
			turned *= 1.0 - k
			goal = Vector3(lerpf(f.from.x, goal.x, k), goal.y + sin(k * PI) * step_height * f.high, lerpf(f.from.z, goal.z, k))
			if f.t >= 1.0: f.pin = goal if down else Vector3.INF; f.yaw = yaw
		elif down:
			if f.pin == Vector3.INF: f.pin = goal; f.yaw = yaw; turned = 0.0
			var gone := Vector2(goal.x - f.pin.x, goal.z - f.pin.z).length()
			if gone > slack or absf(turned) > 0.6:
				# only while the other foot stands, unless this one is far behind
				if gone > slack * 3.0 or not _feet.any(func(o): return not is_same(o, f) and (o.t < 1.0 or o.pin == Vector3.INF)):
					f.from = f.pin; f.t = 0.0; f.high = 1.0
			goal = Vector3(f.pin.x, goal.y, f.pin.z)
		elif f.pin != Vector3.INF:                              # the clip lifts the foot itself
			f.high = clampf(Vector2(goal.x - f.pin.x, goal.z - f.pin.z).length() / slack, 0.0, 1.5)   # far behind: lift it, do not drag it
			f.from = f.pin; f.t = 0.0; f.pin = Vector3.INF
			goal = Vector3(f.from.x, goal.y, f.from.z)
		# a foot that travels is off the ground, also while one clip blends into the next
		var pace := Vector2(goal.x - f.was.x, goal.z - f.was.z).length() / maxf(dt, 0.001) if f.was != Vector3.INF else 0.0
		f.was = goal
		f.up_by = move_toward(f.up_by, clampf((pace - 0.4) * 0.1, 0.0, 0.08) if f.pin == Vector3.INF else 0.0, 0.8 * dt)
		if hit: goal.y = maxf(goal.y, hit.position.y + f.rest + f.up_by)
		f.basis = Basis(Vector3.UP, turned) * f.basis
		f.goal = goal
	_drop = lerpf(_drop, clampf(lowest, -reach, 0.0), 1.0 - exp(-12.0 * dt))
	var hip := sk.find_bone(hips)
	if hip >= 0 and _drop < -0.002:
		var t := sk.get_bone_global_pose(hip)
		t.origin = back * (world * t.origin + Vector3.UP * _drop)
		sk.set_bone_global_pose(hip, t)
	for f in _feet: _solve(sk, world, back, f)


## Two-bone leg: put the foot on f.goal, bend the knee in the plane the clip bends it.
func _solve(sk: Skeleton3D, world: Transform3D, back: Transform3D, f: Dictionary) -> void:
	var up: Transform3D = world * sk.get_bone_global_pose(f.up)
	var low: Transform3D = world * sk.get_bone_global_pose(f.low)
	var ankle: Vector3 = world * sk.get_bone_global_pose(f.foot).origin
	var h := up.origin; var knee := low.origin; var goal: Vector3 = f.goal
	var a := h.distance_to(knee); var b := knee.distance_to(ankle)
	var d := clampf(h.distance_to(goal), absf(a - b) + 0.01, (a + b) * 0.999)
	var dir := (goal - h).normalized()
	var bend := knee - h; bend -= dir * bend.dot(dir)
	if bend.length() < 0.005: bend = _body.global_basis.z - dir * _body.global_basis.z.dot(dir)
	var along := (a * a + d * d - b * b) / (2.0 * d)
	var new_knee := h + dir * along + bend.normalized() * sqrt(maxf(0.0, a * a - along * along))
	var new_foot := h + dir * d
	up.basis = Basis(Quaternion((knee - h).normalized(), (new_knee - h).normalized())) * up.basis
	low.basis = Basis(Quaternion((ankle - knee).normalized(), (new_foot - new_knee).normalized())) * low.basis
	low.origin = new_knee
	sk.set_bone_global_pose(f.up, back * up)
	sk.set_bone_global_pose(f.low, back * low)
	sk.set_bone_global_pose(f.foot, back * Transform3D(Basis(f.tilt) * f.basis, new_foot))
