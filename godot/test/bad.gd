extends "stage.gd"
## The usual wrong way: positions are animated, so people pass through each other and the table.
func _ready() -> void:
	build()
	for p in [man, woman]: anim(p).play(clip(p, "Walk"))
	man.rotation.y = PI / 2; woman.rotation.y = -PI / 2
	await get_tree().create_timer(0.3).timeout
	var t := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	t.tween_property(man, "position:x", 3.0, 4.0)
	t.tween_property(woman, "position:x", -3.5, 4.0)
	t.tween_property(cam, "position", Vector3(-1.5, 1.5, -1.5), 3.0).set_delay(1.0)     # into the wall
	await t.finished
	man.position = Vector3(-1.5, 0, -4.0)                                              # pops away in view
	await get_tree().create_timer(0.3).timeout
	finished.emit()
