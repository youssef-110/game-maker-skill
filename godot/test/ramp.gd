extends "stage.gd"
## Up a slope of 15 degrees and down again: feet on the ground, nobody floats or slides.
var cs: Cutscene
var lift := false
func _ready() -> void:
	build()
	for n in ["Table", "Crate", "WallLeft", "WallRight"]: get_node(n).free()
	woman.position = Vector3(3, 0, -3)
	var ramp := StaticBody3D.new(); ramp.name = "Ramp"
	var m := MeshInstance3D.new(); m.mesh = PrismMesh.new(); m.mesh.size = Vector3(9, 1.2, 3); m.name = "RampMesh"
	var c := CollisionShape3D.new(); c.shape = m.mesh.create_convex_shape()
	ramp.add_child(m); ramp.add_child(c); ramp.position = Vector3(1.5, 0.6, 1.0); add_child(ramp)
	man.position = Vector3(-4.0, 0, 1.0)
	await get_tree().physics_frame; await get_tree().physics_frame
	cs = Cutscene.new(); add_child(cs)
	for p in [man, woman]: cs.cast(p.name, p, anim(p), {"idle": clip(p, "Idle"), "walk": clip(p, "Walk")})
	await cs.play(_scene)
	finished.emit()
func _scene() -> void:
	cs.shot(Vector3(1.0, 1.6, 8.0), Vector3(1.0, 1.0, 1.0), 55)
	if lift:                                    # on purpose: hangs in the air
		woman.get_child(woman.get_child_count() - 1).position.y += 0.5
		await cs.wait(1.5); return
	await cs.walk("Man", Vector3(1.0, 1.1, 1.0))
	await cs.wait(0.5)
	await cs.walk("Man", Vector3(5.6, 0.1, 1.0))
