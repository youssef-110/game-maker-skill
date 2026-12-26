extends Node3D
## Test stage: a room with a table, a wall with a door, a crate and two people.
signal finished
var man: CharacterBody3D
var woman: CharacterBody3D
var cam: Camera3D

func _init() -> void:
	name = "Stage"

func box(n: String, size: Vector3, at: Vector3, color: Color, solid := true) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.name = n
	m.mesh = BoxMesh.new(); m.mesh.size = size
	var mat := StandardMaterial3D.new(); mat.albedo_color = color; mat.roughness = 0.9
	m.material_override = mat; m.position = at; add_child(m)
	if solid:
		var b := StaticBody3D.new(); var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new(); c.shape.size = size
		b.add_child(c); m.add_child(b)
	return m

func person(n: String, file: String, at: Vector3) -> CharacterBody3D:
	var b := CharacterBody3D.new(); b.name = n; b.add_to_group("actor")
	var c := CollisionShape3D.new(); c.shape = CapsuleShape3D.new()
	c.shape.radius = 0.32; c.shape.height = 1.75; c.position.y = 0.875
	b.add_child(c)
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_file(ProjectSettings.globalize_path(get_script().resource_path.get_base_dir() + "/" + file), st)
	var model := doc.generate_scene(st); model.name = "Model"
	b.add_child(model); b.position = at; add_child(b)
	for a in anim(b).get_animation_list():
		if a.contains("Walk") or a.contains("Idle") or a.contains("Run"): anim(b).get_animation(a).loop_mode = Animation.LOOP_LINEAR
	return b

func anim(b: Node) -> AnimationPlayer:
	return b.find_children("*", "AnimationPlayer", true, false)[0]

func clip(b: Node, s: String) -> String:
	for a in anim(b).get_animation_list(): if a.ends_with("|" + s) or a == s: return a
	return ""

func build() -> void:
	box("Floor", Vector3(14, 0.2, 10), Vector3(0, -0.1, 0), Color(0.45, 0.42, 0.4))
	box("WallLeft", Vector3(3, 3, 0.15), Vector3(-2.6, 1.5, -1.5), Color(0.6, 0.55, 0.5))
	box("WallRight", Vector3(3, 3, 0.15), Vector3(1.6, 1.5, -1.5), Color(0.6, 0.55, 0.5))
	box("Table", Vector3(1.4, 0.08, 0.8), Vector3(0.2, 0.78, 0.9), Color(0.4, 0.25, 0.15))
	box("Crate", Vector3(0.7, 0.7, 0.7), Vector3(-2.2, 0.35, 1.6), Color(0.5, 0.35, 0.2), false)
	man = person("Man", "man.glb", Vector3(-3.5, 0, 1.0))
	woman = person("Woman", "woman.glb", Vector3(3.0, 0, 1.0))
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); sun.shadow_enabled = true; add_child(sun)
	var e := WorldEnvironment.new(); e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0.7, 0.75, 0.8)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.7, 0.75, 0.8)
	add_child(e)
	cam = Camera3D.new(); cam.position = Vector3(0, 2.6, 6.0); add_child(cam); cam.look_at(Vector3(0, 0.9, 0)); cam.make_current()
