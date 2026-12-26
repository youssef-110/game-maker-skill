extends "stage.gd"
## The same meeting with Cutscene: they walk round the table and each other.
var cs: Cutscene
var skip_at := -1.0
func _ready() -> void:
	build()
	var nav := NavigationRegion3D.new(); nav.navigation_mesh = NavigationMesh.new()
	nav.navigation_mesh.cell_size = 0.1; nav.navigation_mesh.agent_radius = 0.5; nav.navigation_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_MESH_INSTANCES
	nav.navigation_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	nav.navigation_mesh.geometry_source_group_name = "nav"
	for n in ["Floor", "WallLeft", "WallRight", "Table", "Crate"]: get_node(n).add_to_group("nav")
	add_child(nav); nav.bake_navigation_mesh(false)
	await get_tree().physics_frame; await get_tree().physics_frame
	cs = Cutscene.new(); add_child(cs)
	for p in [man, woman]:
		cs.cast(p.name, p, anim(p), {"idle": clip(p, "Idle"), "walk": clip(p, "Walk"), "talk": clip(p, "Idle_Neutral")})
		print(p.name, " walk clip speed ", snappedf(cs.people[p.name].clip_speed, 0.01))
	if skip_at >= 0.0: get_tree().create_timer(skip_at).timeout.connect(cs.skip)
	await cs.play(_scene)
	for p in cs.problems: print("PROBLEM ", p)
	finished.emit()

func _scene() -> void:
	cs.shot(Vector3(0, 2.6, 6.0), Vector3(0, 0.9, 0), 55)
	cs.walk("Man", Vector3(3.0, 0, 1.0))                 # not awaited: both walk at once
	await cs.walk("Woman", Vector3(-3.3, 0, 0.2))
	await cs.wait(0.6)
	cs.shot(Vector3(4.6, 1.7, 3.4), "Man", 45)
	cs.put("Woman", Vector3(1.0, 0, 2.2), Vector3(3, 0, 1)) # at the cut
	await cs.walk("Woman", Vector3(2.0, 0, 1.6), 1.2, "Man")
	await cs.turn("Man", "Woman")
	cs.over_shoulder("Man", "Woman")
	await cs.dolly(cs.camera.global_position + Vector3(0, 0, -0.1), "Man", 1.0, 28)
	await cs.say("Man", "You walked round the table.")
	cs.over_shoulder("Woman", "Man")
	await cs.say("Woman", "People do.")
	cs.shot(Vector3(2.2, 1.6, -4.0), "Woman", 40)         # wall in between: camera comes forward
	await cs.wait(0.6)
