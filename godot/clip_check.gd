class_name ClipCheck
extends Node
## Proves that nothing in a cutscene goes through anything else.
## Fits a box to every bone from the real skin, then checks every physics tick:
## people against people, people against everything VISIBLE (collider or not), own hands
## against own body, feet (sliding, floating), teleports, and the camera (inside a wall,
## inside a person, subject hidden).
##
##   var c := ClipCheck.new(); add_child(c)
##   c.actor("Mia", $Mia); c.actor("Wes", $Wes); c.subject = "Mia"
##   c.allow("Mia/hand", "Wes", 0.05)      # planned touch: hands of Mia may sink 5 cm into Wes
##   await c.start(); ...play the scene...; var ok := c.finish("user://clip.json")
##
## shortcut: boxes, not triangles: hair, capes and loose cloth thinner than the tolerance are
## not seen, and MultiMesh/GridMap/terrain are only checked through their own colliders
## (extra_mask). Look at the contact sheet as well.

const LAYER := 1 << 30              ## private physics layer for the visible world
var tolerance := 0.03               ## metres one thing may sink into another
var foot_tolerance := 0.06
var self_tolerance := 0.06          ## on top of the overlap the body has in its rest pose
var max_speed := 12.0               ## m/s; faster without a camera cut is a teleport
var skate_speed := 0.5              ## m/s of the standing foot, for longer than 0.15 s
var float_height := 0.10
var extra_mask := 0                 ## layers of terrain, GridMap... to check as well
var subject := ""                   ## actor that has to stay visible
var camera: Camera3D                ## default: the current one
var shots_dir := ""                 ## with a window: saves a picture of every new fault

var actors := {}                    # name -> {node, parts, last, feet...}
var events: Array[Dictionary] = []
var not_checked: PackedStringArray = []
var seconds := 0.0
var _open := {}
var _allow: Array = []
var _solids: Array[Node] = []
var _watched: Array[Skeleton3D] = []
var _on := false
var _cam_last := Transform3D()
var _hidden := 0.0
var _cut_ticks := 0
var _shots := 0


func actor(id: String, node: Node3D) -> void:
	actors[id] = {"id": id, "node": node, "parts": [], "last": node.global_position, "air": 0.0}


## Planned contact. a and b are "Actor" or "Actor/part of a bone name"; b can be "world".
func allow(a: String, b: String, depth: float) -> void:
	_allow.append([a.to_lower(), b.to_lower(), depth])


## Call when characters are moved on purpose in a way that is not hidden by a camera cut.
func forgive_jump(id: String) -> void:
	actors[id].last = actors[id].node.global_position


func start() -> void:
	if camera == null: camera = get_viewport().get_camera_3d()
	var mine := {}
	for a in actors.values():
		_measure(a)
		mine[a.node] = true
		if a.parts.is_empty(): not_checked.append("%s has no mesh" % a.id)
	_build_world(get_tree().root, mine)
	process_physics_priority = 1000          # after everybody has moved
	await get_tree().physics_frame           # colliders reach the physics server
	await get_tree().physics_frame
	for a in actors.values():
		a.last = a.node.global_position
	if camera: _cam_last = camera.global_transform
	_on = true


func finish(json_path := "") -> bool:
	_on = false
	for e in _open.values(): events.append(e)
	_open.clear()
	for s in _solids: if is_instance_valid(s): s.queue_free()
	_solids.clear()
	for sk in _watched:
		if is_instance_valid(sk): sk.skeleton_updated.disconnect(_final); sk.remove_meta("clip_final")
	_watched.clear()
	events.sort_custom(func(x, y): return x.worst > y.worst)
	if json_path != "":
		var f := FileAccess.open(json_path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"ok": events.is_empty() and seconds > 0.0, "seconds": seconds, "faults": events, "not_checked": not_checked}, "  "))
	var measured := seconds > 0.0 and not actors.is_empty() and actors.values().all(func(a): return not a.parts.is_empty())
	print("CLIP CHECK %s: %d faults in %.1f s" % ["FAILED" if events.size() > 0 else "OK" if measured else "MEASURED NOTHING", events.size(), seconds])
	for e in events:
		print("  %5.2f-%5.2f s  %-9s %s  worst %s at %.2f s" % [e.from, e.to, e.kind, e.what, e.text, e.at])
	for n in not_checked: print("  not checked: ", n)
	return events.is_empty() and measured


# ---------- measuring ----------

func _measure(a: Dictionary) -> void:
	a.parts = []
	for m: MeshInstance3D in a.node.find_children("*", "MeshInstance3D", true, false):
		if not m.is_visible_in_tree() or m.mesh == null or m.is_in_group("clip_ignore"): continue
		var sk := m.get_node_or_null(m.skeleton) as Skeleton3D
		if sk and m.skin: _measure_skin(a, m, sk)
		else: _add_part(a, m.name, m, null, -1, m.mesh.get_faces())
	# one box per bone, even when body, clothes and boots are separate meshes
	var by_bone := {}
	for p in a.parts:
		var k = "%s:%d" % [p.frame.get_instance_id(), p.bone]
		if by_bone.has(k): by_bone[k].pts.append_array(p.pts)
		else: by_bone[k] = p
	a.parts = []
	for p in by_bone.values():
		if p.pts.size() < 8: continue
		var lo := Vector3(); var hi := Vector3()
		for i in 3:                           # cut 4% on each side: a buckle is not a limb
			var v: Array[float] = []
			for q in p.pts: v.append(q[i])
			v.sort()
			lo[i] = v[int(v.size() * 0.04)]; hi[i] = v[int((v.size() - 1) * 0.96)]
		p.mid = (hi + lo) * 0.5
		var big: Vector3 = p.frame.global_basis.get_scale()      # models imported at 100x or 0.01x
		if p.sk: big *= p.sk.get_bone_global_rest(p.bone).basis.get_scale()
		p.half = (hi - lo) * 0.5 * big
		p.radius = p.half.length()
		p.erase("pts")
		if p.radius < 0.025: continue         # single finger bones
		if p.sk and not p.sk.has_meta("clip_final"):
			_final(p.sk)
			p.sk.skeleton_updated.connect(_final.bind(p.sk))
			_watched.append(p.sk)
		var n: String = p.name.to_lower()
		p.foot = n.contains("foot") or n.contains("toe") or n.contains("ball") or n.contains("boot") or n.contains("shoe")
		p.shin = n.contains("lowerleg") or n.contains("calf") or n.contains("shin")
		p.arm = n.contains("hand") or n.contains("wrist") or n.contains("lowerarm") or n.contains("forearm")
		p.core = n.contains("spine") or n.contains("chest") or n.contains("torso") or n.contains("head") or n.contains("hips") or n.contains("pelvis")
		p.shape = BoxShape3D.new()
		p.shape.size = (p.half * 2.0).max(Vector3.ONE * 0.01)
		a.parts.append(p)
	a.rest = {}
	for x in a.parts:
		for y in a.parts:
			if x.arm and y.core:
				a.rest[x.name + y.name] = _overlap(_rest_box(x), x.half, _rest_box(y), y.half)


func _measure_skin(a: Dictionary, m: MeshInstance3D, sk: Skeleton3D) -> void:
	var pts := {}
	for s in m.mesh.get_surface_count():
		var arr := m.mesh.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bones = arr[Mesh.ARRAY_BONES]
		var weights = arr[Mesh.ARRAY_WEIGHTS]
		if bones == null or vs.is_empty(): continue
		var per: int = bones.size() / vs.size()
		var step := maxi(1, vs.size() / 6000)
		for i in range(0, vs.size(), step):
			var best := 0
			for k in per: if weights[i * per + k] > weights[i * per + best]: best = k
			var b: int = bones[i * per + best]
			if not pts.has(b): pts[b] = PackedVector3Array()
			pts[b].append(m.skin.get_bind_pose(b) * vs[i])
	for b in pts:
		var bone: int = m.skin.get_bind_bone(b)
		var bn := m.skin.get_bind_name(b)
		if bn != &"": bone = sk.find_bone(bn)
		if bone >= 0: _add_part(a, sk.get_bone_name(bone), sk, sk, bone, pts[b])


func _add_part(a: Dictionary, n: String, frame: Node3D, sk: Skeleton3D, bone: int, pts: PackedVector3Array) -> void:
	a.parts.append({"name": n, "frame": frame, "sk": sk, "bone": bone, "pts": pts, "last": Vector3.INF, "foot": false, "arm": false, "core": false})


## IK, look-at and ragdolls only exist while the skeleton updates: Godot puts the plain
## animation back afterwards, so the pose people see has to be noted at that moment.
func _final(sk: Skeleton3D) -> void:
	var out: Array[Transform3D] = []
	for b in sk.get_bone_count(): out.append(sk.global_transform * sk.get_bone_global_pose(b))
	sk.set_meta("clip_final", out)


func _box(p: Dictionary) -> Transform3D:
	var t: Transform3D = p.sk.get_meta("clip_final")[p.bone] if p.sk else p.frame.global_transform
	return Transform3D(t.basis.orthonormalized(), t * p.mid)


func _rest_box(p: Dictionary) -> Transform3D:
	var t: Transform3D = p.frame.global_transform
	if p.sk: t = t * p.sk.get_bone_global_rest(p.bone)
	return Transform3D(t.basis.orthonormalized(), t * p.mid)


## Everything the audience can see becomes solid on a private layer.
func _build_world(n: Node, mine: Dictionary) -> void:
	if mine.has(n) or n.is_in_group("clip_ignore"): return
	if n is MeshInstance3D and n.is_visible_in_tree() and n.mesh:
		if n.skin: not_checked.append("%s is a skinned mesh that was not added with actor()" % n.name)
		else: _solid(n, n.mesh.create_trimesh_shape())
	elif n is CSGShape3D and n.is_root_shape() and n.is_visible_in_tree():
		_solid(n, n.bake_collision_shape())
	elif (n is MultiMeshInstance3D or n is GridMap) and n.is_visible_in_tree() and extra_mask == 0:
		not_checked.append("%s (%s): set extra_mask to its collision layer" % [n.name, n.get_class()])
	for c in n.get_children(): _build_world(c, mine)


func _solid(n: Node3D, shape: Shape3D) -> void:
	if shape == null: return
	if shape is ConcavePolygonShape3D: shape.backface_collision = true
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = LAYER; b.collision_mask = 0
	b.set_meta("clip_name", String(n.name))
	var c := CollisionShape3D.new()
	c.shape = shape
	b.add_child(c); n.add_child(b)
	_solids.append(b)


# ---------- checking ----------

func _physics_process(dt: float) -> void:
	if not _on: return
	seconds += dt
	for k in _open.keys():
		if seconds - _open[k].to > 0.25: events.append(_open[k]); _open.erase(k)
	var cam := get_viewport().get_camera_3d() if camera == null or not camera.current else camera
	var cut := false
	if cam:
		cut = cam.global_position.distance_to(_cam_last.origin) > 1.0 or cam.global_basis.z.angle_to(_cam_last.basis.z) > 0.35
		_cam_last = cam.global_transform
	_cut_ticks = 4 if cut else maxi(0, _cut_ticks - 1)       # poses arrive a moment after the cut
	cut = _cut_ticks > 0
	var list := actors.values()
	for a in list:
		a.boxes = []
		for p in a.parts: a.boxes.append(_box(p))
	for i in list.size():
		if not list[i].node.is_visible_in_tree(): continue
		_check_self(list[i])
		_check_world(list[i])
		_check_moves(list[i], dt, cut, cam)
		for j in range(i + 1, list.size()):
			if list[j].node.is_visible_in_tree(): _check_pair(list[i], list[j])
	if cam: _check_camera(cam, dt)


func _check_pair(a: Dictionary, b: Dictionary) -> void:
	for i in a.parts.size():
		var p = a.parts[i]; var bp: Transform3D = a.boxes[i]
		for j in b.parts.size():
			var q = b.parts[j]; var bq: Transform3D = b.boxes[j]
			var r: float = p.radius + q.radius
			if bp.origin.distance_squared_to(bq.origin) > r * r: continue
			var d := _overlap(bp, p.half, bq, q.half)
			if d > maxf(tolerance, _allowed(a.id, p.name, b.id, q.name)):
				_fault("through", "%s/%s in %s/%s" % [a.id, p.name, b.id, q.name], d, a.id + b.id, bp.origin)


func _check_self(a: Dictionary) -> void:
	for i in a.parts.size():
		if not a.parts[i].arm: continue
		for j in a.parts.size():
			if not a.parts[j].core: continue
			var p = a.parts[i]; var q = a.parts[j]
			var d: float = _overlap(a.boxes[i], p.half, a.boxes[j], q.half) - maxf(0.0, a.rest[p.name + q.name])
			if d > maxf(self_tolerance, _allowed(a.id, p.name, a.id, q.name)):
				_fault("own body", "%s/%s in own %s" % [a.id, p.name, q.name], d, "self" + a.id + p.name, a.boxes[i].origin)


func _check_world(a: Dictionary) -> void:
	var space: PhysicsDirectSpaceState3D = a.node.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = LAYER | extra_mask
	for i in a.parts.size():
		var p = a.parts[i]
		q.shape = p.shape
		q.transform = a.boxes[i]
		q.exclude = []
		for hit in space.intersect_shape(q, 8):
			var other: Node = hit.collider
			if a.node == other or a.node.is_ancestor_of(other): continue
			q.exclude = _all_but(space, q, hit.rid)
			var pts := space.collide_shape(q, 16)
			var d := 0.0; var up := false
			for k in range(0, pts.size() - 1, 2):
				var v := pts[k + 1] - pts[k]
				if v.length() > d: d = v.length(); up = absf(v.y) > 0.8 * d
			var n: String = other.get_meta("clip_name", String(other.name))
			var tol := foot_tolerance if p.foot or (p.shin and up) else tolerance      # the shin box ends in the heel
			if d > maxf(tol, _allowed(a.id, p.name, "world", n)):
				_fault("through", "%s/%s in %s" % [a.id, p.name, n], d, a.id + n, a.boxes[i].origin)


func _all_but(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, keep: RID) -> Array[RID]:
	var out: Array[RID] = []
	for h in space.intersect_shape(q, 32): if h.rid != keep: out.append(h.rid)
	return out


func _check_moves(a: Dictionary, dt: float, cut: bool, cam: Camera3D) -> void:
	var pos: Vector3 = a.node.global_position
	var step := pos.distance_to(a.last)
	if step > max_speed * dt and not cut and (cam == null or cam.is_position_in_frustum(pos) or cam.is_position_in_frustum(a.last)):
		_fault("teleport", a.id + " jumps", step, "tp" + a.id, pos)
	# The standing foot is the one that moves least of those near the ground.
	var low := INF; var ground := -INF; var slip := INF; var who := ""
	for i in a.parts.size():
		var p = a.parts[i]
		var foot: Vector3 = a.boxes[i].origin
		if p.foot:
			var y := _low(a.boxes[i], p.half)
			low = minf(low, y)
			var ray := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.5, foot + Vector3.DOWN * 3.0, LAYER | extra_mask)
			var hit: Dictionary = a.node.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit: ground = maxf(ground, hit.position.y)
			if hit and y - hit.position.y < 0.05 and p.last != Vector3.INF and not cut:
				var v := Vector2(foot.x - p.last.x, foot.z - p.last.z).length() / dt
				if v < slip: slip = v; who = p.name
		p.last = foot
	if low != INF and step <= max_speed * dt:
		a.air = a.air + dt if low - ground > float_height else 0.0
		if a.air > 0.5: _fault("floating", a.id + " above the ground", low - ground, "air" + a.id, pos)
		a.slip = slip if slip != INF else 0.0
		a.slid = a.get("slid", 0.0) + dt if a.slip > skate_speed else maxf(0.0, a.get("slid", 0.0) - 2.0 * dt)
		if a.slid > 0.15 and a.slip > skate_speed: _fault("skating", "%s/%s slides on the floor" % [a.id, who], a.slip, "sk" + a.id, pos)
	a.last = pos


func _check_camera(cam: Camera3D, dt: float) -> void:
	var at := cam.global_position
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = maxf(0.08, cam.near * 1.5)
	q.shape = s; q.transform.origin = at; q.collision_mask = LAYER | extra_mask
	var space := cam.get_world_3d().direct_space_state
	for h in space.intersect_shape(q, 1):
		_fault("camera", "camera inside %s" % h.collider.get_meta("clip_name", h.collider.name), s.radius, "cam", at)
	var head := Vector3.INF
	for a in actors.values():
		if not a.node.is_visible_in_tree(): continue
		for i in a.parts.size():
			var l: Vector3 = (a.boxes[i].affine_inverse() * at).abs() - a.parts[i].half
			if maxf(l.x, maxf(l.y, l.z)) < 0.04:
				_fault("camera", "camera inside %s/%s" % [a.id, a.parts[i].name], 0.04, "cam" + a.id, at)
			if a.id == subject and (head == Vector3.INF or a.parts[i].name.to_lower().contains("head")): head = a.boxes[i].origin
	if head == Vector3.INF: return
	var blocked := not space.intersect_ray(PhysicsRayQueryParameters3D.create(at, head, LAYER | extra_mask)).is_empty()
	for a in actors.values():
		if blocked or a.id == subject or not a.node.is_visible_in_tree(): continue
		for i in a.parts.size():
			var inv: Transform3D = a.boxes[i].affine_inverse()
			if AABB(-a.parts[i].half, a.parts[i].half * 2.0).intersects_segment(inv * at, inv * head): blocked = true; break
	_hidden = _hidden + dt if blocked else 0.0
	if _hidden > 0.5: _fault("camera", "%s is hidden" % subject, _hidden, "hid", at)


# ---------- helpers ----------

func _allowed(a: String, ap: String, b: String, bp: String) -> float:
	var x := (a + "/" + ap).to_lower(); var y := (b + "/" + bp).to_lower()
	for r in _allow:
		if (_is(x, r[0]) and _is(y, r[1])) or (_is(x, r[1]) and _is(y, r[0])): return r[2]
	return 0.0


func _is(full: String, rule: String) -> bool:
	var f := full.split("/", true, 1); var r := rule.split("/", true, 1)
	return f[0] == r[0] and (r.size() == 1 or f[1].contains(r[1]))


func _fault(kind: String, what: String, worst: float, key: String, at: Vector3) -> void:
	key = kind + key
	var unit := " m/s" if kind == "skating" else " s" if what.ends_with("hidden") else " cm"
	var text := "%.1f%s" % [worst * 100.0 if unit == " cm" else worst, unit]
	if not _open.has(key):
		_open[key] = {"kind": kind, "what": what, "from": seconds, "to": seconds, "at": seconds, "worst": worst, "text": text, "pos": [at.x, at.y, at.z]}
		_shoot()
	var e: Dictionary = _open[key]
	e.to = seconds
	if worst > e.worst: e.worst = worst; e.at = seconds; e.what = what; e.text = text; e.pos = [at.x, at.y, at.z]


func _shoot() -> void:
	if shots_dir == "" or _shots >= 30 or DisplayServer.get_name() == "headless": return
	_shots += 1
	var path := "%s/fault_%02d_%.2fs.png" % [shots_dir, _shots, seconds]
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)


func _low(t: Transform3D, h: Vector3) -> float:
	return t.origin.y - absf(t.basis.x.y) * h.x - absf(t.basis.y.y) * h.y - absf(t.basis.z.y) * h.z


## Depth in metres by which two boxes overlap (separating axis test); 0 or less = apart.
static func _overlap(ta: Transform3D, ha: Vector3, tb: Transform3D, hb: Vector3) -> float:
	var a := [ta.basis.x, ta.basis.y, ta.basis.z]; var b := [tb.basis.x, tb.basis.y, tb.basis.z]
	var d := tb.origin - ta.origin
	var axes: Array[Vector3] = []
	axes.assign(a + b)
	for x in a: for y in b: axes.append(x.cross(y))
	var best := INF
	for ax in axes:
		if ax.length_squared() < 1e-8: continue
		ax = ax.normalized()
		var ra := absf(a[0].dot(ax)) * ha.x + absf(a[1].dot(ax)) * ha.y + absf(a[2].dot(ax)) * ha.z
		var rb := absf(b[0].dot(ax)) * hb.x + absf(b[1].dot(ax)) * hb.y + absf(b[2].dot(ax)) * hb.z
		best = minf(best, ra + rb - absf(d.dot(ax)))
		if best <= 0.0: return best
	return best
