extends SceneTree
## godot_console --headless --path . -s res://addons/game_maker/look/look_test.gd
## The mirror picture must show a thing exactly where its mirror image stands in the main picture, left and right swapped.
func _initialize() -> void: _run.call_deferred()


func _run() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var bad := 0
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.fov = 61
	var mirror: Node = load("res://addons/game_maker/look/mirror.gd").new(); mirror.material = ShaderMaterial.new(); mirror.plane_y = 1.5; mirror.quality = 1.0; root.add_child(mirror)
	for i in 200:
		cam.global_transform = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.9, .2), rng.randf_range(-3, 3), rng.randf_range(-.4, .4))), Vector3(rng.randf_range(-9, 9), rng.randf_range(2, 9), rng.randf_range(-9, 9)))
		mirror._process(0.0)
		var thing := cam.global_transform * Vector3(rng.randf_range(-3, 3), rng.randf_range(-2, 2), -rng.randf_range(4, 30)); var image := thing      # `image` is seen by the main camera, `thing` is what it mirrors
		thing.y = 2.0 * mirror.plane_y - image.y
		var a := cam.unproject_position(image) / Vector2(root.get_visible_rect().size); var b: Vector2 = mirror.eye.unproject_position(thing) / Vector2(mirror.view.size)
		if a.distance_to(Vector2(1.0 - b.x, b.y)) > 0.003: bad += 1; if bad < 4: print("FAIL mirror ", a, " ", b)
		if mirror.eye.global_basis.determinant() < 0.99: bad += 1; print("FAIL not a real camera")
	print("200 views, %d wrong" % bad)
	# every step can be chosen in any order, and going back undoes it
	var street: Node = load("res://addons/game_maker/look/street.tscn").instantiate(); root.add_child(street)
	for n in [6, 0, 3, 5, 1, 4, 2]:
		street.set_stage(n)
		for i in 3: await process_frame
		var ok: bool = street.env.volumetric_fog_enabled == (n >= 5) and street.env.glow_enabled == (n >= 4) and street.mirror.on == (n >= 3) and street.lens.visible == (n >= 6) and street.toys[0].visible == (n == 0) and street.mats.brick.get_shader_parameter("textured") == (1.0 if n >= 2 else 0.0)
		if not ok: bad += 1; print("FAIL step ", n)
	if street.copies < 5000: bad += 1; print("FAIL copies ", street.copies)
	# nobody drives through anybody, straight on and when the player steers into the traffic
	street.autopilot = false; var close := 99.0
	for i in 2400:
		if i % 300 == 0: Input.action_release("ui_left"); Input.action_release("ui_right"); Input.action_press("ui_left" if i % 600 else "ui_right")
		if i % 200 == 0: street.speed = 50.0
		street._process(1.0 / 60.0); var all: Array = street.traffic.map(func(t): return t[0].position); all.append(street.car.position)
		for a in all.size(): for b in a: if absf(all[a].x - all[b].x) < 2.0 and absf(all[a].z - all[b].z) < 4.9: close = 0.0
	if close == 0.0: bad += 1; print("FAIL cars go through each other")
	print("ALL PASS" if bad == 0 else "FAILED"); quit(0 if bad == 0 else 1)
