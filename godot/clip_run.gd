extends SceneTree
## Checks finished cutscenes from the command line, also ones made with AnimationPlayer:
##   godot_console --headless --path . --fixed-fps 60 -s res://addons/game_maker/clip_run.gd -- res://scenes/intro.tscn [more scenes]
## In the scene: people are in the group "actor", things to leave out in "clip_ignore".
## The scene ends with a signal "finished" on its root (or on a Cutscene in it), or after 180 s.
## Optional on the root: func clip_setup(check: ClipCheck) for allow(), subject, extra_mask.
## Exit code: 0 clean, 1 faults, 2 the scene did not start, did not end, or has no actors.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var code := 0
	for path in OS.get_cmdline_user_args():
		print("== ", path)
		var packed := load(path) as PackedScene
		if packed == null: code = 2; printerr("cannot load ", path); continue
		var scene := packed.instantiate()
		var over := [false]
		for n in [scene] + scene.find_children("*", "Cutscene", true, false):
			if n.has_signal("finished"): n.connect("finished", func(): over[0] = true, CONNECT_ONE_SHOT)
		var check := ClipCheck.new()
		root.add_child(scene); root.add_child(check)
		current_scene = scene
		for a in get_nodes_in_group("actor"): check.actor(a.name, a)
		if check.actors.is_empty():
			code = 2; printerr("nobody is in the group 'actor'")
			check.queue_free(); scene.queue_free(); continue
		if scene.has_method("clip_setup"): scene.call("clip_setup", check)
		await check.start()
		while not over[0] and check.seconds < 180.0:
			for n in scene.find_children("*", "Cutscene", true, false): check.subject = n.subject
			await physics_frame
		if not over[0]: code = 2; printerr("no 'finished' signal within 180 s")
		if not check.finish("user://clip_%s.json" % path.get_file().get_basename()): code = maxi(code, 1)
		check.queue_free(); scene.queue_free()
		await process_frame
	quit(code)
